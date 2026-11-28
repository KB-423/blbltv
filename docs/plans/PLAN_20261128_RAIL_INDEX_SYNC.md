---
name: rail-index-video-binding
description: 抽离高内聚 RailVideoBinding 抽象，以 currentVideo.bvid 为唯一真相统一处理推荐/热门视频栏的索引重算、播放高亮、计数展示与居中滚动焦点对齐，彻底解决索引与实际播放视频不同步的问题。
---

# PLAN_20261128_RAIL_INDEX_SYNC

## 为什么修改
1. **列表刷新后索引未校准**：推荐/热门列表刷新或变更后，`currentIndex` 未以 `currentVideo.bvid` 重算，导致高亮错位卡片。
2. **UI 高亮仅依赖下标**：`tv_recommend_rail.dart` 与 `tv_popular_rail.dart` 此前仅用 `index == currentIndex` 判定播放中，播放合集/相关推荐等列表外视频时仍残留旧高亮并导致 OK 键误判。
3. **逻辑在推荐与热门重复实现**：两套导轨各自实现滚动聚焦、索引查找与计数格式化，内聚度低。

## 修改了什么
1. **新增 [`rail_video_binding.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/core/player/rail_video_binding.dart)**：
   - 统一提供 `resolveIndex`、`isCardPlaying`、`formatCounter`、`previousIndex`、`nextIndex` 与 `syncScrollAndFocus`。
2. **接入状态机与导轨 UI**：
   - 更新 [`recommend_player_provider.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/home/presentation/providers/recommend_player_provider.dart) 与 [`popular_player_provider.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/popular/presentation/providers/popular_player_provider.dart)，监听列表变化自动校准 `currentIndex`，并在 `playVideo` / `playAt` / `playPrevious` / `playNext` 中统一绑定 `RailVideoBinding`。
   - 更新 [`tv_recommend_rail.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/home/presentation/widgets/tv_recommend_rail.dart) 与 [`tv_popular_rail.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/popular/presentation/widgets/tv_popular_rail.dart)，以 `bvid` 强校验卡片高亮并同步滚动焦点。
3. **新增单元测试** ([`test/rail_video_binding_test.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/test/rail_video_binding_test.dart))。
