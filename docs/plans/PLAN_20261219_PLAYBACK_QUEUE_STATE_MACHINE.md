---
name: 统一播放顺序队列状态机与推荐流原位返焦恢复
description: 建立 feedList / collection / singleRelated 三态播放顺序决策器，区分合集选集与相关推荐点击，修复从推荐/热门点进相关推荐后丢失原列表 index 与进度的问题
---

## 修改了什么

1. **新增统一播放顺序队列决策器** `lib/features/player/presentation/ugc/tv_playback_queue.dart`：
   - 定义 `TvPlaybackQueueMode`（`feedList` / `collection` / `singleRelated`）与纯函数 `TvPlaybackQueueResolver.resolveInitialMode / resolveNextOnCompleted`。
   - 新增 `TvPlaybackSessionHistory` 记录最近已播 `bvid`，防止自动连播相关推荐出现循环。
2. **区分「合集选集」与「相关推荐/UP作品」回调**：
   - `lib/features/player/presentation/ugc/tv_ugc_player_contract.dart`、`tv_ugc_player.dart`、`tv_ugc_right_option_stack.dart` 新增 `onSelectCollectionVideo` 回调，使合集点选与相关推荐点选语义解耦。
3. **接入独立播放页队列状态机** `lib/features/player/presentation/providers/player_provider.dart` & `tv_player_screen.dart`：
   - 无外部列表时：含合集/多分P 默认进入 `collection` 顺序播完后自动续播相关推荐首条未播视频；单稿件进入 `singleRelated` 播完自动续播相关推荐首条未播视频；均原地切流（`replace: true`），按一次返回即直达入口页。
4. **接入推荐/热门队列状态机与原位恢复** `lib/features/home/presentation/providers/recommend_player_provider.dart`、`tv_home_screen.dart`、`lib/features/popular/presentation/providers/popular_player_provider.dart`、`tv_popular_screen.dart`：
   - 默认处于 `feedList` 按列表顺序播放；用户主动点击合集选集（`playCollectionEpisode`）后切入 `collection` 状态按合集顺序播，合集播完自动衔接相关推荐。
   - 用户在推荐/热门中点击「相关推荐/UP主更多作品」时，暂停当前流并保留原视频、`index` 与播放进度，推入独立 `/player/:bvid` 路由；按返回后自动调用 `resumePlayback()` 精准恢复原列表 `index` 与断点进度，原列表不被污染。
5. **新增单元测试** `test/tv_playback_queue_test.dart`，覆盖全部队列模式、合集播完兜底、去重防循环与单集循环优先级。

## 为什么修改

此前推荐/热门点击相关推荐会直接覆盖 `currentVideo`，导致原推荐列表 `index` 解析失败（`-1`）且无法返回原视频进度；同时独立播放页播完后不会自动按合集或相关推荐衔接。重构为统一播放顺序状态机后，所有播放顺序逻辑仅与稿件类型和播放器状态相关，各入口行为完全一致且返回精准。

## 验证结果与遗留事项

- `flutter test`：全量 **221/221** 用例全部通过。
- `flutter build apk --release`：构建成功（`app-release.apk`）。
- 遗留事项：无。
