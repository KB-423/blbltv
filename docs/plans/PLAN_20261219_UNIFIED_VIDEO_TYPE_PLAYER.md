---
name: 全站按视频类型统一播放器与 UGC 伴随业务控制器
description: 下沉 UGC 稿件业务数据与互动能力至 ugcVideoCompanionProvider，统一全站 TvMediaDispatcher 按视频类型分发，并补齐 PGC 播放器播放方式/线路/简介能力
---

## 修改了什么

1. **新增统一 UGC 伴随业务控制器** `lib/features/player/presentation/ugc/ugc_video_companion_provider.dart`：
   - 按 `bvid` 自动并行拉取稿件完整详情（真实 UP 主、视频简介、`ugcSeason` 合集、分P）、相关推荐、UP主更多作品与点赞态，并内置完整互动操作（点赞/点踩/投币/收藏/三连）。
2. **`TvUgcPlayer` 自动接入伴随业务层** `lib/features/player/presentation/ugc/tv_ugc_player.dart`：
   - 新增 `autoLoadCompanion`（稿件默认 `true`，PGC 复用壳传 `false`）；任意宿主页面（推荐/热门/搜索/历史/收藏/频道/动态）只要传入 `bvid` 与播放控制回调，即自动具备 100% 一致的悬浮控制栏、完整互动行、视频详情（真实作者/简介）、合集入口与统一底部卡片组（「相关推荐」+「UP主更多作品」）。
3. **补齐独立播放页与热门页能力并消除差异**：
   - `lib/features/player/presentation/providers/player_provider.dart` & `tv_player_screen.dart`：新增 `setPlayMode`（支持单集循环/顺序连播）与 `selectCdnLine`（保进度切换 CDN 线路）。
   - `lib/features/popular/presentation/screens/tv_popular_screen.dart`：移除自定义的「全站热门榜单」卡片组覆写，统一走 `TvUgcPlayer` 的「相关推荐」+「UP主更多作品」，支持点击相关推荐无缝跳转。
4. **新增全站按视频类型统一分发器** `lib/features/player/presentation/tv_media_dispatcher.dart`：
   - 定义 `TvMediaType`（`ugc` / `pgc` / `live`）与 `TvMediaDispatcher.open / openUgc / openPgc / openLive`。
   - 全站入口（搜索、历史、收藏、追番、频道、动态、番剧、影视、直播、热门、独立播放页相关推荐）全部切换至 `TvMediaDispatcher` 统一分发。
5. **补齐 PGC 播放器能力** `lib/features/player/presentation/pgc/tv_pgc_player.dart`、`lib/features/bangumi/presentation/providers/bangumi_player_provider.dart`、`tv_bangumi_player_screen.dart`：
   - 接入 `playMode`（单集循环/自动连播下一集）、多线路 `cdnLines` / `selectCdnLine` 与剧集简介；同时移除 `TvBangumiPlayerScreen` 残留的 `showControlsTemporarily()` 冲突定时器。
6. **新增专项自动化测试** `test/tv_media_dispatcher_and_ugc_unification_test.dart`：
   - 验证 `TvMediaDispatcher` 三类路由分发正确性，以及极简 UGC 宿主自动补齐合集、相关推荐、UP主更多作品与真实视频详情。

## 为什么修改

此前虽然各页面复用了 `TvUgcPlayer` UI，但业务数据组装分散在推荐、热门与独立播放页三套 Notifier 中，导致搜索/历史/频道/动态缺少相关推荐、UP作品、合集、投币/收藏/点踩、视频详情与播放方式。将稿件业务数据与互动能力下沉至按 `bvid` 驱动的伴随控制器，并配合全站 `TvMediaDispatcher` 按类型分发后，所有稿件入口体验彻底 100% 一致。

## 验证结果与遗留事项

- `flutter test`：全量测试全部通过（含新增 `test/tv_media_dispatcher_and_ugc_unification_test.dart`）。
- Release APK 编译通过并已安装验证。
- 遗留事项：无。
