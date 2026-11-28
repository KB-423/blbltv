---
name: hdr-surface-focus-and-rules-plan
description: 记录本次按需启用 Android 原生 HDR SurfaceView、黑底斜向扫光切换动效、开屏音画同步及黑屏根治、D-Pad 焦点移动修复，以及 AGENTS.md 工程规范升级的修改内容与原因。
---

# Plan: HDR SurfaceView 按需直通、播放器黑屏/音画同步、焦点移动及工程规范更新

## 修改原因 (Why)
1. **HDR 硬件直通需求**：原 `media_kit_video` 通过 `SurfaceProducer` 将视频合成到 Flutter 8-bit SDR 纹理，无法在 Android 设备点亮原生 HDR。需仅在开启 HDR 时挂载原生 `SurfaceView` 并直通 `vo=mediacodec_embed`，同时在切换瞬间提供黑底「HDR 切换中」斜向扫描线扫过变彩动效。
2. **平板实测异常修复**：
   - 开屏首个视频出现“声音继续但画面重头开始”及“常发黑屏”，根因为 `GlobalPlayerManager` 起播未等待 `SurfaceProducer` 就绪，且 `_posSub` 仅凭音频推进 `pos > 0` 提前淡出封面；
   - HDR 模式下白屏/黑屏，原因为 `TvHdrVideoSurfaceManager` 挂载早于 `FlutterActivity.setContentView`、`NormalTheme` 浅灰底色透出，以及 `AndroidVideoController` 在首帧 `videoParams` 到达时重新触发 `widListener` 抢回 `vo=gpu`；
   - 焦点移动异常，包括全局 `onBlockedMove` 劫持、导轨回顶栏帧同步竞态、`TvCategoryBar` 向下交接限制与虚拟遥控器额外下跳。
3. **工程规范升级**：明确严格禁止未授权假数据兜底、禁止将提示词或需求原话写入前端文本/日志、要求主动修正存量红线问题，并建立每次修改必生成本地 Plan 的归档机制。

## 修改内容 (What)
- **Android 原生层**：
  - 新增 `android/app/src/main/kotlin/cloud/kitasaitamablues/bili_tv/TvHdrVideoSurfaceManager.kt`：在 `FlutterView` 正下方按需管理原生 `SurfaceView` 显隐、比例适配及 `wid` 指针获取。
  - 修改 `android/app/src/main/kotlin/cloud/kitasaitamablues/bili_tv/MainActivity.kt`、`android/app/src/main/AndroidManifest.xml`、`android/app/src/main/res/values/styles.xml`、`android/app/src/main/res/values-night/styles.xml`：启用透明 `FlutterView`、窗口 HDR 模式、在 `onPostCreate` 挂载容器并统一纯黑窗口背景。
- **播放器内核与 UI 视窗**：
  - 新增 `lib/core/player/tv_native_surface_service.dart`、`lib/widgets/tv_hdr_switching_overlay.dart`、`lib/widgets/tv_video_viewport.dart`。
  - 修改 `lib/core/player/global_player_manager.dart`、`lib/core/utils/tv_player_engine_helper.dart`、`lib/core/storage/storage_service.dart`、`lib/features/player/presentation/providers/player_provider.dart`、`lib/features/bangumi/presentation/providers/bangumi_player_provider.dart` 及各播放器屏幕：实现 HDR 按需切换（SDR 保持原 `VideoController`，HDR 暂停 `widListener` 并直通原生 `SurfaceView`）、起播等待 Surface 就绪及严格首帧判定。
- **焦点导航与文案合规修正**：
  - 修改 `lib/main.dart`、`lib/features/home/presentation/widgets/tv_recommend_rail.dart`、`lib/features/popular/presentation/widgets/tv_popular_rail.dart`、`lib/features/main/presentation/widgets/tv_top_bar.dart`、`lib/widgets/tv_debug_remote_overlay.dart` 修复焦点移动与竞态。
  - 修正 `lib/features/user/presentation/screens/tv_user_screen.dart` 与 `lib/widgets/tv_hdr_switching_overlay.dart` 中不够自然的引导文案，并同步更新 `test/spec_008_clean_kernel_and_page_state_test.dart` 与 `test/hdr_surface_and_overlay_test.dart`。
- **规范文档**：
  - 更新 `AGENTS.md` 新增 `6.6 真实产品化文案、零假数据兜底与本地 Plan 归档红线` 及第 7 节自检清单条目。
