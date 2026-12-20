---
name: RECOMMEND_RAIL_SINGLE_OWNER
description: 消除推荐流/热门流导轨双重滚动抢控、双硬件 Menu 键监听冲突、重复 UGC 伴随状态与悬停切播裸下标错位问题
---

# PLAN_20261220_RECOMMEND_RAIL_SINGLE_OWNER

## 1. 修改了什么

1. **消除导轨双重滚动与异步抢焦冲突**（[tv_recommend_rail.dart](../../lib/features/home/presentation/widgets/tv_recommend_rail.dart)、[tv_popular_rail.dart](../../lib/features/popular/presentation/widgets/tv_popular_rail.dart)）：
   - `TvLazyColumn` 显式配置 `cacheExtent: 640`，保证上下相邻卡片在按键到达前即已挂载，绝大多数方向移动直接同步 `requestFocus()`，居中滚动统一交由 `TvLazyColumn(focusAlignment: TvLazyFocusAlignment.center)` 单点驱动。
   - 移除 `_moveCardFocus` 中与 `TvLazyColumn` 冲突的 `_lockCardSlot` 双重 `jumpTo` 与 6 帧 `attemptFocus` 循环，消除快速下滑急停时旧节点被同步跳出卸载导致的白色选中底色消失。
2. **消除双 `HardwareKeyboard` Menu 键监听冲突**（[tv_home_screen.dart](../../lib/features/home/presentation/screens/tv_home_screen.dart)、[tv_popular_screen.dart](../../lib/features/popular/presentation/screens/tv_popular_screen.dart)）：
   - `TvHomeScreen._handleHardwareKey` 与 `TvPopularScreen._handleHardwareKey` 仅在导轨浏览态（`!isPurePlayback && !showControls`）响应 `contextMenu`/`keyF` 拉起控制层；进入纯享态或控制浮层态后返回 `false`，由 `TvUgcPlayer` 单点接管菜单键。
3. **收口推荐页 UGC 伴随状态为单一真相源**（[tv_home_screen.dart](../../lib/features/home/presentation/screens/tv_home_screen.dart)）：
   - 移除 `TvHomeScreen` 向 `TvUgcPlayer` 重复传入的 `cardGroups`、`ugcSeason` 与互动状态/回调，统一由 `TvUgcPlayer` 内置 `ugcVideoCompanionProvider(bvid)` 单源驱动，消除两份伴随数据与互动状态分裂。
4. **修复 3 秒悬停切播按 `bvid` 绑定**（[recommend_player_provider.dart](../../lib/features/home/presentation/providers/recommend_player_provider.dart)、[popular_player_provider.dart](../../lib/features/popular/presentation/providers/popular_player_provider.dart)）：
   - `scheduleHoverPlay(int index)` 内部捕获目标 `bvid`，3 秒到期时按 `bvid` 解析最新索引再 `playAt`，防止期间队列头部截断（`100 -> 80`）导致错播其他视频。

## 2. 为什么修改

从根源消除多监听、多滚动驱动与多状态源互相打架，彻底解决推荐流向下移动停下时白色选中底色偶然消失以及控制态不稳定的问题，无需依赖帧后补焦兜底。

## 3. 验证结果与遗留事项

- `flutter analyze`：0 issues。
- `flutter test`：全量通过。
- `flutter build apk --release`：构建通过。
- 遗留事项：无。
