---
name: PLAYER_OVERLAY_ABSTRACTION_AND_CORNER_STATUS
description: 抽象全站播放器悬浮层状态与生命周期（playerOverlayProvider + TvPlayerOverlayController），并将右上角头像与时间统一收敛为顶栏显隐 × 播放器悬浮层显隐双状态驱动
---

# PLAN_20261226_PLAYER_OVERLAY_ABSTRACTION_AND_CORNER_STATUS

## 1. 修改了什么

1. **新增全局播放器悬浮层抽象状态与双状态解析器**（[player_overlay_state.dart](../../lib/core/player/player_overlay_state.dart)）：
   - 定义 `TvCornerStatusMode`（`full` / `compact` / `hidden`）与纯函数 `resolveTvCornerStatusMode({required bool topBarVisible, required bool playerOverlayVisible})`。
   - 定义 `PlayerOverlayEntry`、`PlayerOverlayState`、`PlayerOverlayNotifier` 与全局 `playerOverlayProvider`（多播放器 token 隔离、幂等去重、区分 `controlsVisible` 与 `modalVisible`）。
   - 提供 `maybeReadPlayerOverlayNotifier(BuildContext)` 兼容未包裹 `ProviderScope` 的独立 Widget 测试。
2. **新增共享播放器悬浮层生命周期控制器**（[tv_player_overlay_controller.dart](../../lib/core/player/tv_player_overlay_controller.dart)）：
   - 统一托管 `controlsVisible` / `modalVisible` 切换、5 秒无操作自动隐藏、暂停态保持、按键与焦点移动续期。
   - 统一向 `playerOverlayProvider` 同步当前活跃且位于顶层路由（`ModalRoute.isCurrent`）的播放器悬浮层状态，并在非 `SchedulerPhase.idle` 时自动延后至 microtask 避免 build/unmount 期写 Provider。
3. **重构全站播放器接入统一抽象**：
   - [tv_ugc_player.dart](../../lib/features/player/presentation/ugc/tv_ugc_player.dart)（覆盖独立 UGC 播放器、首页推荐/热门嵌入态及 `TvPgcPlayer` 番剧/影视播放器）迁移至 `TvPlayerOverlayController`。
   - [tv_live_player.dart](../../lib/features/player/presentation/live/tv_live_player.dart) 迁移至 `TvPlayerOverlayController` 并补充 `onOverlayVisibilityChanged`。
   - [tv_ugc_control_overlay.dart](../../lib/features/player/presentation/ugc/tv_ugc_control_overlay.dart) 与 [tv_live_player.dart](../../lib/features/player/presentation/live/tv_live_player.dart) 左上角标题区右侧安全边距由 `48` 调整为 `176`，防止长标题与右上角头像/时间重叠。
4. **右上角头像与时间统一收敛为双状态控制**：
   - [tv_top_bar.dart](../../lib/features/main/presentation/widgets/tv_top_bar.dart)：`TvShellStatusOverlay` 改为由 `mode: TvCornerStatusMode` + `interactive` 驱动；`interactive: false` 时渲染纯视觉 `_CompactStatusAvatar`，避免独立播放器路由挂载时重复绑定 `navService.avatarFocusNode`；新增 `TvStandalonePlayerStatusOverlay`；`AnimatedOpacity` 对齐 `motionFast` 与播放器浮层同步淡入淡出，缩小态（`compact`）缩放 `0.88x` 并补充文字阴影提升视频上可读性。
   - [tv_main_shell.dart](../../lib/features/main/presentation/screens/tv_main_shell.dart)：改由 `playerOverlayProvider` + 顶栏显隐通过 `resolveTvCornerStatusMode` 严格决定右上角状态区模式（`topBarVisible -> full`，`!topBarVisible && playerOverlayVisible -> compact`，`!topBarVisible && !playerOverlayVisible -> hidden`）。
   - [tv_player_screen.dart](../../lib/features/player/presentation/screens/tv_player_screen.dart)、[tv_bangumi_player_screen.dart](../../lib/features/bangumi/presentation/screens/tv_bangumi_player_screen.dart)、[tv_live_player_screen.dart](../../lib/features/live/presentation/screens/tv_live_player_screen.dart)：挂载 `const TvStandalonePlayerStatusOverlay()`，实现全站播放器右上角头像和时间与悬浮控制层同步显隐。
   - [auth_provider.dart](../../lib/features/user/presentation/providers/auth_provider.dart)：在 `checkLoginStatus` 异步返回前后增加 `ref.mounted` 防护。
5. **嵌套 `ShellRoute` 路由活跃态响应式隔离**（[tv_focus_scope.dart](../../lib/core/tv_focus/tv_focus_scope.dart)）：
   - 在 `TvRouteFocusScope` 中新增 `_TvRouteActiveInherited` 与 `TvRouteFocusScope.isCurrentOf(BuildContext)`，使 `ShellRoute` 内嵌播放器在根 Navigator `push`/`pop` 独立播放器路由时自动收到 `didChangeDependencies` 通知并清理/恢复全局悬浮层上报。
6. **更新与新增测试**：
   - 更新 [main_shell_layout_test.dart](../../test/main_shell_layout_test.dart) 验证顶栏隐藏 × 播放器悬浮层显隐三种模式切换。
   - 新增 [player_overlay_corner_status_test.dart](../../test/player_overlay_corner_status_test.dart) 覆盖 `resolveTvCornerStatusMode` 全真值表、`PlayerOverlayNotifier` 多 token 隔离、独立 UGC / PGC / Live 播放器同步以及路由覆盖隔离与零重复 FocusNode 附着。

## 2. 为什么修改

此前各播放器各自维护独立的 `_showControls` / `_autoHideTimer` / 焦点续期逻辑，且右上角头像与时间仅在 `TvMainShell` 内通过推荐/热门局部状态驱动，未与全站独立播放器（UGC / PGC / Live）悬浮层同步，也未严格按「顶栏显隐 × 播放器悬浮层显隐」双状态解析。本次抽象后，所有播放器共享单一悬浮层状态源与生命周期控制器，右上角状态区行为全站一致。

## 3. 验证结果与遗留事项

- `flutter analyze`：0 issues（`No issues found!`）。
- `flutter test`：256 / 256 全部通过（含新增 [player_overlay_corner_status_test.dart](../../test/player_overlay_corner_status_test.dart) 6 项回归测试与更新后的 [main_shell_layout_test.dart](../../test/main_shell_layout_test.dart)）。
- `flutter build apk --debug`：构建通过（`build/app/outputs/flutter-apk/app-debug.apk`，203M）。
- `flutter build apk --release`：构建通过（`build/app/outputs/flutter-apk/app-release.apk`，59.1MB）。
- 真机安装：`adb devices` 当前无连接设备，待连接设备后安装 Release APK。
