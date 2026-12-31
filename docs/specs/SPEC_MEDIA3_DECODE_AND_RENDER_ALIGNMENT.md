# SPEC: Media3 硬件解码与渲染对齐契约

## 1. 目标与适用范围

规范 Android TV（重点针对 MediaTek `mt5877` / MT9655 等硬件直通电视芯片）在 Media3 ExoPlayer 链路下的选轨、硬解与渲染视图策略，解决非标准分辨率视频引发的花屏、绿屏、底部绿条、画面错位与多重重影问题，同时保留标准 TV 分辨率与 HDR/杜比视界的零拷贝直通性能。

## 2. 历史问题与根因分层

| 阶段 | 典型样本与分辨率 | 画面表现 | 根因所在层 | 对应机制 |
| --- | --- | --- | --- | --- |
| 第 1 次（2026-12-07） | `BV1jns16XEM1` (`1922×1080`) | 花屏、卡顿 | 解码步长层：非 4 像素对齐 | 升级至 128/8 对齐风控 |
| 第 2 次（2026-12-20） | `BV16GCkzjE1T` (`1440×1080`) | 整屏绿屏 | HEVC 硬解步长层：`c2.mtk.hevc.decoder`（`MFDEC`）以 128px 为水平步长基准，补齐至 `1536×1152`（`crop_right = 96`）与 `MI_DISP_SetInputRect` 失配 | `w % 128 != 0` 避开 HEVC，同清晰度内切 AVC/AV1 |
| 第 3 次（2026-12-20） | `BV1dsHL6oEQN` (`1920×1076`) | 底部绿条/乱码 | HEVC 垂直步长层：垂直不满足 8 像素对齐，底部读入未初始化 YUV 内存 | `h % 8 != 0` 避开 HEVC |
| 第 4 次（2026-12-31） | `BV1PQ2MzYE5r` (`2816×2160` / `1408×1080` / `938×720` / `626×480` / `468×360`、`2880×2160`) | 画面错位、多重重影 | `SurfaceView` 硬件直通层：解码本身正常，但非标准宽、`crop_right > 0`（AVC 16px 宏块补齐）及 SAR 缩放产生的奇数 `MI_DISP_SetOutputRect` 触发 `MI_DISP` 步长与裁剪缺陷 | 非标准 SDR 回退 `TextureView` GPU 合成 + 偶数像素布局对齐 |

## 3. 两道防线设计

### 3.1 第一道防线：Dart 选轨层（`lib/features/player/data/repositories/player_repository.dart`）

* **触发条件**：`hasHevcStrideRisk = (w > 0 && w % 128 != 0) || (h > 0 && h % 8 != 0)`，且非杜比视界（`!isDolbyVision`）。
* **降级规则**：严格先锁定唯一目标清晰度档位，再在该档位内按风险调整编解码权重（常规清晰度 `AVC > AV1 > HEVC`，4K/高帧率 `AV1 > AVC > HEVC`），严禁低清晰度 AVC 分数反超更高清晰度 HEVC。

### 3.2 第二道防线：Kotlin 渲染层（`android/app/src/main/kotlin/cloud/kitasaitamablues/bili_tv/TvMedia3PlayerManager.kt`）

* **默认直通白名单（`SurfaceView` 零拷贝）**：
  * 标准 TV 分辨率：`3840×2160`、`2560×1440`、`1920×1080`、`1280×720`、`640×480`、`640×360`；
  * 所有 HDR / 杜比视界流（`useHdr == true`，`qn == 125 || qn == 126`）。
* **非标准 SDR 自动回退（`TextureView` GPU 合成）**：
  * 白名单之外的 SDR 流自动切换至 `TextureView`。
  * 保持 100% MediaCodec 硬件解码，由 GPU（`SurfaceTexture`）完成去块与裁剪后合成进 `MainActivity` `RGBA_8888` 图层，彻底绕过 `HWComposerMMVideo` / `Device(MM)` / `MI_DISP` 直通缺陷。
* **视图预挂载与切换约束**：
  * `TextureView` 与 `SurfaceView` 在 `containerLayout` 中并列预挂载，非活跃时保持 `View.GONE`（零显存与合成开销，不绑定播放器、不喂数据）。
  * 带有预设尺寸（`hintWidth > 0 && hintHeight > 0`）的 DASH 流在 `mountMedia` 阶段出首帧前即选定渲染视图，起播 0 闪烁。
  * 无预设尺寸流在 `onVideoSizeChanged` 触发动态回退时，必须**完整释放并重建 `ExoPlayer`**，避免联发科 `C2MtkVdec` 跨消费者类型执行 `setOutputSurface()` 异常。
* **偶数像素与 SAR 布局对齐**：
  * `updateSurfaceLayout()` 结合 `pixelWidthHeightRatio`（SAR）计算目标显示尺寸，并将宽高对齐为偶数像素，消除 YUV 4:2:0 在 `MI_DISP_SetOutputRect` 中的奇数矩形错配与重影。

## 4. 已评估但不采用的方案（架构决策记录）

* **GPU 补黑边回写 `SurfaceView`（如 `media3-effect`）**：一旦经过 `SurfaceTexture` + OpenGL ES 采样即已失去零拷贝红利，带宽开销与 `TextureView` 同量级，且引入 EGL 生命周期复杂度与全屏缓冲占用；仅在真机实测非标准 4K + 密集弹幕因同层合成出现明显掉帧时再重新评估。
* **`TextureView` 改用 `View.INVISIBLE` 或 `alpha = 0f` 预热**：中途回退黑闪的主要耗时在 `ExoPlayer` 重建与等待首个 IDR 关键帧（200~500ms），提前创建空纹理收益极小；保持 `View.GONE` 为最优平衡。

## 5. 排障判别与真机验收

1. **`adb screencap` 黄金分界线**：
   * 肉眼花屏/重影，但 `adb screencap` 画面清晰 → 排除源流与解码器，直接锁定 `SurfaceView` / HWC / `MI_DISP` 直通层。
   * 肉眼与 `adb screencap` 同时花屏/绿屏 → 锁定硬解输出（步长/驱动）或源流本身。
2. **真机掉帧验收命令**：
   ```bash
   adb shell dumpsys gfxinfo cloud.kitasaitamablues.bili_tv framestats
   ```
   关注 `Janky frames` 比例与 `95th percentile` 帧耗时（60Hz 电视应稳定在 `16.6ms` 以内）。
