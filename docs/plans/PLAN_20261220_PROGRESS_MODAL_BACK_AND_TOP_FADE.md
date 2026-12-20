---
name: PROGRESS_MODAL_BACK_AND_TOP_FADE
description: 修复进度条向左长按到 00:00 焦点逃逸、打开控制浮层首帧粉转白闪烁、右侧设置浮层遥控器返回穿透关闭底层控制浮层、沉浸态顶栏严格绑定及番剧/影视/导轨顶部硬切与卡片裁切问题
---

# PLAN_20261220_PROGRESS_MODAL_BACK_AND_TOP_FADE

## 1. 修改了什么

1. **进度条左右锁定与消除首帧粉转白闪烁**（[tv_ugc_control_overlay.dart](../../lib/features/player/presentation/ugc/tv_ugc_control_overlay.dart)）：
   - 为 `ugc.progress.bar` 添加 `TraversalDirection.left/right: TvFocusRedirect.cancel()`，彻底杜绝长按左键到 `00:00` 或右键到片尾时焦点逃逸至其他控件。
   - 新增 `expectInitialFocus` + `_awaitingInitialFocus` 首帧状态，使控制浮层打开且默认落焦进度条时，第 0 帧即以获焦白色态渲染，彻底消除「先粉后白」一帧闪烁。
2. **修复右侧设置浮层按遥控器返回键穿透关闭底层控制浮层**（[tv_back_handler.dart](../../lib/core/tv_focus/tv_back_handler.dart)、[tv_modal_overlay_route.dart](../../lib/core/tv_focus/tv_modal_overlay_route.dart)）：
   - 根因：Android TV `KEYCODE_BACK` 的 `KeyDownEvent` 已被 `TvModalOverlayRoute` 消费并弹栈，紧随其后的 `ACTION_UP` 又触发系统级 `onBackPressed` / `PopScope`，落到底层 `TvUgcControlOverlay` 导致双层关闭。
   - 在共享基础组件 `TvBackDispatcher` 与 `TvModalOverlayRoute` 中增加 `suppressTrailingSystemBack()` / `consumeSuppressedSystemBack()`，一次性修复全站所有复用 `TvModalOverlayRoute` 的右侧设置/画质/详情/扫码浮层。
3. **顶栏显隐严格按「是否处于沉浸态」主导**（[tv_main_shell.dart](../../lib/features/main/presentation/screens/tv_main_shell.dart)）：
   - `TvMainShell` 直接监听推荐/热门的 `isPurePlayback || showControls` 计算 `isImmersive`，沉浸态下强制隐藏顶栏，杜绝任何遗留状态在沉浸场景误显顶栏。
4. **复用顶部羽化渐变遮罩与放大安全区，解决番剧硬切边及卡片顶部裁切**（[tv_lazy.dart](../../lib/core/tv_ui/foundation/tv_lazy.dart)、[tv_bangumi_screen.dart](../../lib/features/bangumi/presentation/screens/tv_bangumi_screen.dart)、[tv_cinema_screen.dart](../../lib/features/bangumi/presentation/screens/tv_cinema_screen.dart)、[tv_recommend_rail.dart](../../lib/features/home/presentation/widgets/tv_recommend_rail.dart)、[tv_popular_rail.dart](../../lib/features/popular/presentation/widgets/tv_popular_rail.dart)、[tv_live_screen.dart](../../lib/features/live/presentation/screens/tv_live_screen.dart)）：
   - 在公共容器 `TvLazyColumn` / `TvLazyVerticalGrid` 内置可复用 `topFadeExtent`（`ShaderMask` 顶部平滑羽化）。
   - 移除番剧页冗余的固定「刷新/顶部」工具行并启用 `topFadeExtent: 20` 与 `contentPadding: fromLTRB(12, 16, 12, 40)`，消除全屏预览底图上的突兀横切边；同步为影视、推荐导轨、热门导轨、直播网格补齐顶部羽化与 `12~16dp` 聚焦缩放安全留白，消除首卡顶部裁切。
5. **回归测试**（[five_issues_regression_test.dart](../../test/five_issues_regression_test.dart)）：
   - 新增 2 项回归用例，覆盖 `00:00` 长按左键焦锁进度条及模态路由返回抑制尾随系统返回。

## 2. 为什么修改

逐项解决用户在 `/grill-me` 对齐的 6 项体验与复用性问题，把修复沉淀在 `TvModalOverlayRoute`、`TvBackDispatcher`、`TvLazyColumn`/`TvLazyVerticalGrid` 与 `TvMainShell` 等公共基础设施层，保证一处修复全站生效。

## 3. 验证结果与遗留事项

- `flutter analyze`：0 issues。
- `flutter test`：242 / 242 全量通过（同步更新了 `test/topbar_rail_handoff_test.dart` 与 `test/spec_001_interaction_test.dart` 读取 `ListView` 实际 `top` padding 替代旧的硬编码 `4.0`）。
- `flutter build apk --release`：验证通过（`build/app/outputs/flutter-apk/app-release.apk`）。
- 真机安装：已安装并拉起至 Android TV (`192.168.5.17:5555`)。
- 遗留事项：无。
