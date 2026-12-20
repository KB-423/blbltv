---
name: SHELL_IMMERSIVE_AND_ROW_START_SCROLL
description: 彻底移除 64px 透明占位 compact 栏消除不可见遮挡、右上角头像与时钟独立为 Stack Positioned 悬浮层并与播放浮层同生命周期、统一全站沉浸态规则、新增 TvLazyFocusAlignment.start 整行顶对齐滚离模式
---

# PLAN_20261220_SHELL_IMMERSIVE_AND_ROW_START_SCROLL

## 1. 修改了什么

1. **移除透明占位 `compact` 栏，右上角状态区改为 `Stack` `Positioned` 悬浮层**（[tv_main_shell.dart](../../lib/features/main/presentation/screens/tv_main_shell.dart)、[tv_top_bar.dart](../../lib/features/main/presentation/widgets/tv_top_bar.dart)）：
   - `TvMainShell` 仅对全屏视频背景页（推荐、热门）允许收起顶栏（`height = 0`），非沉浸页（追番、影视、直播、频道、动态、我的、搜索、设置）顶栏恒显，彻底消除此前 `compact` 模式下 64px 透明占位遮挡下方内容的问题。
   - 新增 `TvShellStatusOverlay` 作为 `TvMainShell` `Stack` 的 `Positioned(top: 0, right: 0, height: 64)` 独立悬浮层：
     - 非沉浸态完整显示、可获焦（与顶栏「历史」左右连通）；
     - 沉浸态且有 UI 浮层（推荐/热门导轨 `index >= 1` 或播放控制浮层展开）时缩小至 `0.88x` 停驻右上角且不占布局高度；
     - 纯享播放且无控制浮层时与播放浮层同步淡出隐藏（同生命周期）。
2. **统一全站沉浸态规则**（[tv_recommend_rail.dart](../../lib/features/home/presentation/widgets/tv_recommend_rail.dart)、[recommend_player_provider.dart](../../lib/features/home/presentation/providers/recommend_player_provider.dart)、[tv_popular_rail.dart](../../lib/features/popular/presentation/widgets/tv_popular_rail.dart)、[popular_player_provider.dart](../../lib/features/popular/presentation/providers/popular_player_provider.dart)）：
   - 推荐与热门页严格区分：`index == 0` 非沉浸（顶栏 `full`），`index >= 1` 及纯享/控制浮层进入沉浸（顶栏完全收起 `height = 0`）。
   - 追番、影视、直播、频道页移除所有 `showCompact()` 调用，保持非沉浸恒显顶栏；同步移除直播页冗余的固定「刷新/顶部」工具行。
3. **公共焦点与懒加载层新增「整行顶对齐滚离」模式**（[tv_lazy.dart](../../lib/core/tv_ui/foundation/tv_lazy.dart)、[tv_focus_types.dart](../../lib/core/tv_focus/tv_focus_types.dart)、[tv_focus_group.dart](../../lib/core/tv_focus/tv_focus_group.dart)、[tv_focus_runtime.dart](../../lib/core/tv_focus/tv_focus_runtime.dart)）：
   - 在 `TvLazyFocusAlignment` 中将「焦点居中（`center`）」与「整行/整层顶对齐滚离（`start`）」解耦为两套独立能力。
   - `start` 模式启用 `Clip.hardEdge` + `pivotAlignment: 0.0` + `pivotLeadingPadding`，由单一滚动所有者 `TvFocusRuntime` 驱动，使获焦行对齐视窗顶部安全区，上一行（含标题）完整滚出视窗。
   - 应用于 [tv_bangumi_screen.dart](../../lib/features/bangumi/presentation/screens/tv_bangumi_screen.dart)、[tv_cinema_screen.dart](../../lib/features/bangumi/presentation/screens/tv_cinema_screen.dart)、[tv_live_screen.dart](../../lib/features/live/presentation/screens/tv_live_screen.dart) 与 [tv_channel_screen.dart](../../lib/features/channel/presentation/screens/tv_channel_screen.dart)。
4. **同步回归测试**（[main_shell_layout_test.dart](../../test/main_shell_layout_test.dart)、[topbar_rail_handoff_test.dart](../../test/topbar_rail_handoff_test.dart)）：
   - 更新顶栏沉浸收起与 `TvShellStatusOverlay` 验证，以及推荐第 0 项非沉浸（`full`）断言。
5. **真机二次打磨修复**：
   - [tv_focus_runtime.dart](../../lib/core/tv_focus/tv_focus_runtime.dart)：新增 `_resolveDirectSliverItemBox`，顶对齐滚动时直接解析 `RenderSliverMultiBoxAdaptor` 的直接子项（如影视页包含「当前热播」标题的完整 `_CinemaShelfRow`），彻底解决影视页板块标题在切行及返回后被裁切的问题。
   - [tv_bangumi_screen.dart](../../lib/features/bangumi/presentation/screens/tv_bangumi_screen.dart)、[tv_live_screen.dart](../../lib/features/live/presentation/screens/tv_live_screen.dart)：修正 `cardWidth` 扣除左右 padding 并将 `mainAxisSpacing` 放大至大于 `contentPadding.top`（`22 vs 12` / `20 vs 12`），消除多行标题在上一行滚走后残留于顶边的问题。
   - [tv_history_tab.dart](../../lib/features/user/presentation/widgets/tv_history_tab.dart)、[tv_favorites_tab.dart](../../lib/features/user/presentation/widgets/tv_favorites_tab.dart)、[tv_bangumi_tab.dart](../../lib/features/user/presentation/widgets/tv_bangumi_tab.dart)、[user_repository.dart](../../lib/features/user/data/repositories/user_repository.dart)：个人中心各 Tab 全部启用 `TvLazyFocusAlignment.start`（`Clip.hardEdge` 防止卡片盖住顶部 Tab），修复历史记录多条 PGC 项 `bvid` 为空导致的 `stableKey` 冲突卡死问题，并新增 `fetchHistoryPage` 支持游标自动翻页加载更多历史。

## 2. 为什么修改

解决真机反馈的三大核心体验问题：
1. `compact` 模式下左侧透明却保留 64px 实体高度导致的不可见遮挡；
2. 追番页滚到第二行后上一行卡片虽移出但底部标题仍残留于顶边；
3. 全站非沉浸列表页（追番/影视/直播/频道）与全屏视频页（推荐/热门 `index == 0` vs `index >= 1`）沉浸规则不统一。

## 3. 验证结果与遗留事项

- `flutter analyze`：0 issues。
- `flutter test`：244 / 244 全部通过（含新增 [row_start_scroll_regression_test.dart](../../test/row_start_scroll_regression_test.dart) 验证追番多行标题完整滚离与影视板块标题切行/返回零遮挡）。
- `flutter build apk --release`：构建通过（`build/app/outputs/flutter-apk/app-release.apk`，59.2 MB）。
- 真机部署：已安装并拉起至 Android TV（`192.168.5.17:5555`）。
- 遗留事项：无。
