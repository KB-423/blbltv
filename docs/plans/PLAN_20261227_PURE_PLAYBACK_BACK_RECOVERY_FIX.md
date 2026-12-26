---
name: PURE_PLAYBACK_BACK_RECOVERY_FIX
description: 修复推荐/热门纯享播放打开并关闭控制浮层后，因旧闭包捕获 showControls 与淡出期模态 Scope 残留导致返回键无反应、无法恢复左侧视频栏的问题
---

# PLAN_20261227_PURE_PLAYBACK_BACK_RECOVERY_FIX

## 1. 根因分析

1. **主根因（旧闭包捕获导致 `showControls` 永久卡死在 `true`）**：
   - `TvUgcPlayer.initState()` 与 `TvLivePlayer.initState()` 将首帧的 `widget.onOverlayVisibilityChanged` 闭包直接交给 `TvPlayerOverlayController`。
   - 推荐/热门进入纯享播放首帧时，该闭包捕获了局部变量 `showControls = false`。
   - 呼出控制浮层时 `visible && !false` 成立，调用 `notifier.openControls()` 将 `showControls` 置为 `true`（同时禁用了宿主 `TvBackHandler(enabled: isPurePlayback && !showControls)`）。
   - 收起控制浮层（按返回/进度条按 OK/菜单/5 秒自动隐藏）时再次调用同一旧闭包，`!visible && false` 恒为 `false`，`notifier.closeControls()` 永不执行。
   - 导致 `showControls` 永久停留在 `true`，宿主返回处理器永久处于禁用态，按返回键无法退出纯享恢复左侧视频栏。
2. **次根因（淡出动画期模态 `TvFocusScope` / `TvBackHandler` 仍活跃）**：
   - `TvAnimatedOverlaySwitcher` 在 160ms 退场动画期间保留旧控制浮层节点，其中的 `TvFocusScope(active: true, modal: true)` 与 `TvBackHandler(enabled: true)` 仍未失活，会在第 0 帧拦截画布返焦并吞掉快速连续的返回键。

## 2. 修改了什么

1. **修复回调转发与退场第 0 帧失活**：
   - [tv_ugc_player.dart](../../lib/features/player/presentation/ugc/tv_ugc_player.dart)：
     - `onAnyOverlayVisibilityChanged` 改为 `(visible) => widget.onOverlayVisibilityChanged?.call(visible)`，始终调用最新回调；
     - 新增 `_controlsActiveNotifier` 同步驱动 `TvUgcControlOverlay` 的 `activeListenable`，关闭控制浮层瞬间即刻失活焦点域与返回处理器。
   - [tv_ugc_control_overlay.dart](../../lib/features/player/presentation/ugc/tv_ugc_control_overlay.dart)：新增可选 `activeListenable`，驱动 `TvFocusScope(active: isActive, ...)` 与 `TvBackHandler(enabled: isActive, ...)`。
   - [tv_live_player.dart](../../lib/features/player/presentation/live/tv_live_player.dart)：同步修复回调转发并新增 `_controlsActiveNotifier` 驱动 `live.control.overlay`。
2. **消除宿主闭包陈旧状态读取并补充壳层纵深防御**：
   - [tv_home_screen.dart](../../lib/features/home/presentation/screens/tv_home_screen.dart)、[tv_popular_screen.dart](../../lib/features/popular/presentation/screens/tv_popular_screen.dart)、[tv_player_screen.dart](../../lib/features/player/presentation/screens/tv_player_screen.dart)、[tv_bangumi_player_screen.dart](../../lib/features/bangumi/presentation/screens/tv_bangumi_player_screen.dart)：在 `onOverlayVisibilityChanged` 内通过 `ref.read(...)` 读取最新 `showControls`。
   - [tv_main_shell.dart](../../lib/features/main/presentation/screens/tv_main_shell.dart)：`_handleShellUnhandledBack` 补充纵深防御，若首页/热门仍处于纯享态且无活跃浮层消费返回键，直接调用 `exitPurePlayback()` 恢复左侧视频栏。
3. **新增回归测试**：
   - [home_pure_playback_back_regression_test.dart](../../test/home_pure_playback_back_regression_test.dart)：覆盖返回键关闭（含淡出期内连按两次返回）、进度条 OK 关闭、5 秒自动隐藏、以及右侧画质栈逐级返回 4 种场景。
4. **切台 HUD 指针透传修复**：
   - [tv_home_screen.dart](../../lib/features/home/presentation/screens/tv_home_screen.dart) 与 [tv_popular_screen.dart](../../lib/features/popular/presentation/screens/tv_popular_screen.dart)：`_buildChannelHUD` 的 `AnimatedOpacity` 外层包裹 `IgnorePointer`，确保纯展示切台提示（包括 `opacity: 0` 隐藏态）不会拦截底层播放控制浮层的点击事件。

## 3. 验证结果与遗留事项

- `flutter analyze`：0 issues（`No issues found!`）。
- `flutter test`：269 / 269 全部通过（含新增 [home_pure_playback_back_regression_test.dart](../../test/home_pure_playback_back_regression_test.dart) 4 项回归测试：返回关闭与连按、进度条 OK 关闭、5 秒自动隐藏、画质栈逐级返回）。
- `flutter build apk --debug`：构建通过（`build/app/outputs/flutter-apk/app-debug.apk`，240M）。
- `flutter build apk --release`：构建通过（`build/app/outputs/flutter-apk/app-release.apk`，59.5MB）。
- 真机安装：`adb devices` 当前无连接设备，待连接设备后安装 Release APK。
