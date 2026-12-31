---
name: nonstandard-resolution-textureview-fix
description: 修复 BV1PQ2MzYE5r（2816x2160）等非标准分辨率在联发科电视 SurfaceView 硬件直通层（Device(MM)/MI_DISP）错位与多重重影的问题
---

# PLAN_20261231_NONSTANDARD_RESOLUTION_TEXTUREVIEW_FIX

## 1. 修改了什么

1. **透传 `useHdr` 标记至原生播放后端**
   - [tv_player_backend.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/core/player/tv_player_backend.dart)：在 `TvPlayerBackend.mountMedia`、`MethodChannelTvPlayerBackend.mountMedia` 与 `NoopTvPlayerBackend.mountMedia` 新增可选命名参数 `bool useHdr = false`，并通过 MethodChannel 下发 `'useHdr': useHdr`。
   - [global_player_manager.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/core/player/global_player_manager.dart)：在 `mountMedia` 中直接透传 `useHdr`；在 `claimPlayer` 中依据 `session.quality == 125 || session.quality == 126` 计算并透传 `useHdr`。
2. **原生 `TvMedia3PlayerManager` 增加自适应 `TextureView`（GPU 合成）回退与偶数/SAR 布局**
   - [TvMedia3PlayerManager.kt](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/android/app/src/main/kotlin/cloud/kitasaitamablues/bili_tv/TvMedia3PlayerManager.kt)：
     - 在 `containerLayout` 中与 `SurfaceView` 并列挂载 `TextureView`（`isOpaque = true`，默认 `View.GONE`），新增 `isStandardSurfaceViewResolution` 与 `shouldUseTextureView(width, height, useHdr)` 判断。
     - **标准 TV 分辨率**（`3840×2160`、`2560×1440`、`1920×1080`、`1280×720`、`640×480`、`640×360`）以及 **HDR / 杜比视界**（`useHdr == true`）继续使用 `SurfaceView` 零拷贝直通（`Device(MM)` / `MI_DISP`）。
     - **非标准 SDR 分辨率**（如 `BV1PQ2MzYE5r` 的 `2816×2160` / `1408×1080` / `938×720` / `626×480` / `468×360`，以及同合集 `2880×2160` 等）自动切换至 `TextureView`，保留 **100% 硬件 MediaCodec 解码**，由 Mali GPU（`SurfaceTexture`）完成去块与裁剪后合成进 `MainActivity` `RGBA_8888` 图层，彻底绕过 `Device(MM)` / `vsyncbridge` / `MI_DISP` 直通层的步长与裁剪 bug。
     - 模式切换（`SurfaceView <-> TextureView`）时完整释放并重建 `ExoPlayer`，避免联发科 `C2MtkVdec` 跨消费者类型执行 `setOutputSurface()` 异常。
     - 在 `onVideoSizeChanged` 中补充无尺寸提示流（`hintWidth == 0`）的动态兜底回退，并将 `SurfaceHolder.Callback`、`onAppForeground`、`updateKeepScreenOn` 对齐至当前活跃视图。
     - 升级 `updateSurfaceLayout()`：结合 `pixelWidthHeightRatio`（SAR）计算显示尺寸并将宽高对齐为偶数像素，消除 `MI_DISP_SetOutputRect` 中如 `1407×1080`、`{255, 0, 1409, 1080}` 的奇数矩形错配。
3. **新增单元测试**
   - [spec_013_grid_scroll_and_media3_kernel_test.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/test/spec_013_grid_scroll_and_media3_kernel_test.dart)：更新 `_FakeMedia3Backend.mountMedia` 记录 `useHdr`，并新增用例校验 `mountMedia` 与 `claimPlayer`（`qn=125/126` vs `120`）正确透传 `useHdr`。

## 2. 为什么修改

在小米电视真机（`MiTV-MFFU0`，`mt5877`，Android 14，`192.168.1.123:5555`）实测并抓包 `BV1PQ2MzYE5r`（《4K臻享“忍耐一定要忍耐！”》，原始 `2816×2160`，`sar=2816:2817` / `352:351`，所属《三国》合集第 20–32 集均为 `2816×2160`）：

- **源流与解码器本身正常**：`ffmpeg` 解帧清晰；电视端 `adb screencap`（走 GPU 回读）无错位无重影。
- **根因位于 `SurfaceView` 硬件直通层（`HWComposerMMVideo` / `Device(MM)` / `vsyncbridge` / `MI_DISP`）**：
  - `4K (2816×2160)`、`1080P+ / 1080P (1408×1080)`：走 `c2.mtk.hevc.decoder`（`disable mfcodec: 0`），经 `MI_DISP_Flip [0][2816x2176]` / `[1408x1152]` 直通输出时触发非标准宽直通错位/重影；
  - `720P (938×720)`、`480P (626×480)`、`360P (468×360)`：走 `c2.mtk.avc.decoder`，解码器按 16 像素宏块补齐产生 `crop_right > 0`（`W/H [960/736] CROP=[0 22 0 16]`、`W/H [640/480] CROP=[0 14 0 0]`），导致 `MI_DISP_Flip` 步长与 `MI_DISP_SetInputRect` 宽度不一致，同时输出矩形出现奇数像素（`1407`、`x=255, w=1409`）。
- 由于项目 `FlutterActivity` 已采用 `TransparencyMode.transparent`，在底层 `containerLayout` 内为非标准 SDR 分辨率启用 `TextureView` 可零成本绕过 `MI_DISP` 直通缺陷，同时不影响标准 TV 分辨率与 HDR/杜比视界零拷贝性能。

## 3. 验证结果与遗留事项

- **静态分析**：`flutter analyze` → `No issues found! (ran in 1.8s)`
- **单元测试 / Widget 测试**：`flutter test` → `262/262 All tests passed!`（含新增 `useHdr` 透传测试）
- **构建**：
  - `flutter build apk --debug` → 成功
  - `flutter build apk --release` → 成功（`59.5MB`）
- **真机 Release 实测（`MiTV-MFFU0`, `192.168.1.123:5555`）**：
  - 覆盖安装 `app-release.apk` 并拉起 `BV1PQ2MzYE5r`：
    - 4K（`2816×2160`）：`c2.mtk.hevc.decoder` 硬解正常，`HWComposer Layer Count[2]`，**无 `Device(MM)` 图层、无 `MI_DISP_Flip`**，截图画面清晰居中（`Damage Region: [256, 0, 1664, 1080]`），弹幕与控制层正常叠加；
    - 1080P+（`1408×1080`）：`c2.mtk.hevc.decoder` 硬解正常，`HWComposer Layer Count[2]`，无 `Device(MM)`，画面正常；
    - 同进程往返切换 `BV1PQ2MzYE5r`（`TextureView`）→ `BV1s52gziE71`（标准 `1920×1080`）：`BV1s52gziE71` 恢复 `HWComposer Layer Count[3]`、`Device(MM)`、`HWComposerMMVideo::present` 与 `MI_DISP_Flip [0][1920x1152]`（约 `33ms`/帧），画面清晰无黑屏；
    - 首页顶栏焦点交接（Up → 顶栏 `推荐`，Down → 首张视频卡）正常；
    - `logcat` 无 `AndroidRuntime:E`、`flutter:E`、`video-codec-error`、`ERROR_CODE_DECOD*` 或 `dropped-frames`。
- **遗留事项**：
  - 本次验证因 `adb screencap` 本身无法反映物理电视直通层画面，已通过 HWC 层结构（无 `Device(MM)`）与 `vsyncbridge`（无 `MI_DISP_Flip`）确认绕过了缺陷路径；请用户在电视肉眼确认 `BV1PQ2MzYE5r` 各清晰度已无错位和重影。
  - 注意：`adb` 实测中低清晰度（720P/480P/360P）与 4K/1080P+ 均走同一 `shouldUseTextureView` 规则（非标准分辨率全部走 `TextureView`），后续如有需要可补充真机 480P/360P 肉眼抽检。
