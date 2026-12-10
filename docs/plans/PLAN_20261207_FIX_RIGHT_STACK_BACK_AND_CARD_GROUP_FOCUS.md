---
name: 修复右侧选项栈返回键无响应与底部卡片组焦点记忆/失焦问题
description: 修复 TvBackDispatcher 未将子级 modal TvFocusScope 内的返回处理器归属到根 TvBackRoot 导致的返回键失效；同时将底部卡片组改为常驻纵向布局并补全按组焦点记忆与防失焦恢复。
---

# 修复右侧选项栈返回键无响应与底部卡片组焦点记忆/失焦问题

## 1. 修改了什么

- **[`tv_back_handler.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/core/tv_focus/tv_back_handler.dart)**：在 `TvBackDispatcher` 中新增 `_matchesOwnerScope`，使 `TvBackRoot` 在调用 `hasEnabledHandlerFor`、`handleTopBack`、`predictBack` 时能够正确识别并派发其活动子 `TvFocusScope`（例如 `TvUgcRightOptionStack` 的 `ugc.right.stack.*`、`TvUgcControlOverlay`、`TvUgcShareQrDialog`）内注册的 `TvBackHandler`。
- **[`tv_ugc_control_overlay.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/player/presentation/ugc/tv_ugc_control_overlay.dart)**：
  - 将底部 2~3 个分段区块由会回收子项的 `ListView.builder` 调整为常驻的 `SingleChildScrollView + Column`，避免在“相关推荐”与“UP主更多作品”之间切层时卸载节点导致失焦；
  - 为每个卡片组绑定稳定卡片 `FocusNode`（`_cardNodes`）并记录 `_groupLastFocusedKey` / `_groupLastFocusedIndex`，切出再切回时优先恢复上次聚焦卡片；
  - 将 `TvLazyRow` 的 `verticalEdge` 设为 `TvEdgeBehavior.stop`，确保上下切换完全由 `_UgcRecommendCard.onDirection -> _scrollToSection` 稳定接管，杜绝向右切卡后再按 Up 焦点飞走失焦。
- **[`tv_ugc_right_option_stack.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/player/presentation/ugc/tv_ugc_right_option_stack.dart)**：右侧选项栈改为**仅当前获焦项为纯白色**，已生效但未获焦的选项保持灰黑底色并以右侧勾选图标区分，避免出现多个白色选项混淆焦点位置。
- **[`tv_ugc_player_test.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/test/tv_ugc_player_test.dart)** 与 **[`spec_001_interaction_test.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/test/spec_001_interaction_test.dart)**：新增回归测试覆盖根 `TvBackRoot` 派发右侧栈二级→一级→关闭，以及 `related` 与 `up_works` 右移切卡后上下往返的焦点记忆。

## 2. 为什么修改

- 原先 `TvBackDispatcher` 对 `ownerScopeKey` 做严格相等过滤，导致挂载在子级 modal `TvFocusScope` 内的 `TvUgcRightOptionStack` 在真机按下 `KEYCODE_BACK` 时被根 `TvBackRoot` 忽略。
- 原先 `_scrollToSection` 硬编码聚焦每行第 0 项且 `ListView.builder` 会回收分组，向右滚动并切层后再按 Up 时既无记忆又容易因目标节点未挂载而彻底失焦。

## 3. 验证结果与遗留事项

- 焦点与播放器测试套件（含新增回归测试）全部通过，`flutter build apk --release` 编译通过。
