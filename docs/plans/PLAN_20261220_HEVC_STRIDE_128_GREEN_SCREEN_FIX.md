---
name: hevc-stride-128-green-screen-fix
description: 解决非 128 像素水平对齐分辨率（如 BV16GCkzjE1T 1440x1080）在联发科电视 HEVC 硬解直通层绿屏的问题
---

# PLAN_20261220_HEVC_STRIDE_128_GREEN_SCREEN_FIX

## 1. 修改了什么

1. 更新 [player_repository.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/player/data/repositories/player_repository.dart) 中的 `_selectBestCodecTrack` 编解码评分策略：
   - 将原先仅检测 `w % 4 != 0 || h % 4 != 0` 的对齐风险判断升级为 `hasHevcStrideRisk = (w > 0 && w % 128 != 0) || (h > 0 && h % 4 != 0)`。
   - 当存在 HEVC 步长风险且非杜比视界（`!isDolbyVision`）时：
     - 常规清晰度（`qn < 116`，含 1080P+ / 1080P / 720P / 480P / 360P）优先选择 **AVC (400)** > **AV1 (350)** > **HEVC (150)**；
     - 4K / 高帧率（`qn >= 116`）优先选择 **AV1 (400)** > **AVC (350)** > **HEVC (150)**；
   - 标准 128 像素水平对齐分辨率（`3840x2160`、`2560x1440`、`1920x1080`、`1280x720`、`640x480`）完全不受影响，继续保持 HEVC (300) 优先。
2. 在 [popular_repository_test.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/test/popular_repository_test.dart) 新增 3 组单元测试，覆盖 `1440x1080`（`BV16GCkzjE1T`）避开 HEVC 切 AVC、无 AVC 时回退 AV1、以及标准 `1920x1080` / `3840x2160` 保持 HEVC 优先。

## 2. 为什么修改

在小米电视（`MiTV-MFFU0`，MediaTek MT9655 / `mt5877`，Android 14）真机复现 `BV16GCkzjE1T`（《这样跳可以吗》，`1440×1080` `1080P+`）并通过 `logcat` 对比标准 `1920×1080` HEVC 稿件后确认：

- 联发科 `c2.mtk.hevc.decoder`（`MSTAR_VDEC` + `MFDEC` 硬件帧压缩）以 **128 像素**作为 HEVC 水平步长对齐基准：
  - 标准 `1920×1080` HEVC：`1920 % 128 == 0`，解码输出 `W/H [1920/1152] CROP = [0 0 0 72]`（`crop_right = 0`），`MI_DISP` 直通显示正常；
  - `BV16GCkzjE1T` 的 `1440×1080` HEVC：`1440 % 128 == 32 != 0`，解码输出被补齐至 `W/H [1536/1152] CROP = [0 96 0 72]`（`crop_right = 96`），`MI_DISP_Flip [0][1536x1152]` 与 `MI_DISP_SetInputRect {0, 0, 1440, 1080}` 在硬件视频直通层（`Device(MM)` / `vsyncbridge`）发生步长/裁剪错配，导致物理电视屏幕输出绿屏（而 `adb screencap` 走 GPU `mali-detiling` 回读，因此截屏不可见）。
- 切换至 `c2.mtk.avc.decoder`（AVC）后，硬件直通解码正常，不再绿屏。

## 3. 验证结果与遗留事项

- 单元测试：`flutter test` 全量 **224/224** 通过（含新增的 3 组 `1440x1080` / `AV1` / `1920x1080` / `3840x2160` 编解码轨优选单测）。
- 静态分析：`flutter analyze` 修改文件 0 warning / 0 error。
- Release 构建：`flutter build apk --release` 成功生成 `build/app/outputs/flutter-apk/app-release.apk`（58.8MB）并安装至小米电视（`192.168.5.17:5555`）。
- 真机 `logcat` 实测 `BV16GCkzjE1T`（`1440×1080`，`高清 1080P+`）：
  - 解码器已自动切换为 `c2.mtk.avc.decoder`（`video/avc`）；
  - `MSTAR_VDEC_API_C2MIX` 输出 `W/H [1440/1088] CROP = [0 0 0 8]`（`crop_right = 0`）；
  - `vsyncbridge` 呈现 `MI_DISP_Flip [0][1440x1088]` 与 `MI_DISP_SetInputRect {0, 0, 1440, 1080}` 水平步长完全一致，画面清晰无绿屏。
- 遗留事项：无。
