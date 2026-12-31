---
name: home-player-fixes-and-manual-switch
description: 修复推荐/热门页合集与分P点击无反应、相关推荐切换占位封面错显原视频、返回推荐页无法恢复播放，并取消视频栏焦点悬停自动切播改为手动按 OK 切换
---

# PLAN_20261231_HOME_PLAYER_FIXES_AND_MANUAL_SWITCH

## 1. 修改了什么

1. **修复合集 / 多分 P 点击无反应**：
   - `lib/features/player/data/repositories/player_repository.dart`：解析 `ugc_season` 剧集 `bvid` 增加 `arc['bvid']` 兜底。
   - `lib/features/player/presentation/ugc/tv_ugc_right_option_stack.dart`：合集条目 `stableKey` 增加序号防冲突，并校验 `bvid.isNotEmpty`。
   - `lib/features/player/presentation/ugc/tv_ugc_player.dart`：合并 `ugcVideoCompanionProvider` 分 P 列表时按 `cid` 自动对齐 `currentPartIndex`；在右侧选项栈点击合集/分 P 时抑制路由 pop 重弹控制浮层，并响应外部 `initialShowControls` 收起。
   - `lib/features/home/presentation/providers/recommend_player_provider.dart`、`lib/features/popular/presentation/providers/popular_player_provider.dart`、`lib/features/home/presentation/screens/tv_home_screen.dart`、`lib/features/popular/presentation/screens/tv_popular_screen.dart`：新增 `changePart(int)` 并透传 `onSelectPart`，同时在 `playVideo` 幂等检查中纳入 `cid` 维度以支持同 `bvid` 切分 P。
2. **修复相关推荐切换加载前占位封面显示原视频**：
   - `lib/features/player/presentation/tv_media_dispatcher.dart`、`lib/router/app_router.dart`、`lib/features/player/presentation/screens/tv_player_screen.dart`、`tv_home_screen.dart`、`tv_popular_screen.dart`：`openUgc` 新增 `coverUrl` 透传；`TvPlayerScreen` 在内核未绑定或首帧未就绪时于底层铺设不透明目标视频封面占位层，阻断透明宿主透出下层推荐页原视频封面。
3. **修复播放相关推荐后返回推荐/热门页原视频无法恢复播放**：
   - `recommend_player_provider.dart`、`popular_player_provider.dart`：`pauseAndStopAudio()` 递增 `_currentPlayToken` 并取消订阅/心跳；`resumePlayback()` 校验内核真实活跃宿主与播放态，恢复缓存会话时补齐 `videoFallbackUrls` / `audioFallbackUrls` / `videoWidth` / `videoHeight`，并增加直链报错自动重拉流续播。
   - `tv_home_screen.dart`、`tv_popular_screen.dart`：独立播放页返回后延后一拍再调用 `resumePlayback()`，避免与 `TvPlayerScreen.dispose()` 微任务 `unbindOwner` 竞态。
4. **取消推荐页与热门页视频栏焦点悬停自动切播**：
   - `lib/features/home/presentation/widgets/tv_recommend_rail.dart`、`lib/features/popular/presentation/widgets/tv_popular_rail.dart`、`recommend_player_provider.dart`、`popular_player_provider.dart`：移除焦点变化时的 `scheduleHoverPlay` 自动切播行为，切换视频必须手动按 OK 确认。
5. **推荐页与热门页统一收敛为同一套视频流组件**：
   - 在 `lib/features/player/presentation/feed/` 新增 3 个公共核心组件：
     - `tv_feed_stream_player_notifier.dart`（`TvFeedStreamPlayerNotifier`）：统一封装推荐/热门全屏视频流的起播、断点恢复、合集与分P切换、错误自愈重拉流、纯享与控制浮层、在线人数拉取、播控与心跳逻辑。
     - `tv_feed_video_rail.dart`（`TvFeedVideoRail`）：统一封装左侧悬浮导轨的居中锁定滚动、焦点记忆恢复、队列窗口裁剪补偿、触底预加载与按 OK 手动切播。
     - `tv_feed_stream_screen.dart`（`TvFeedStreamScreen`）：统一封装全屏页面壳、`TvUgcPlayer` 接入、纯享焦点自愈、菜单键与切台 HUD 容器。
   - `RecommendPlayerNotifier` / `PopularPlayerNotifier`、`TvRecommendRail` / `TvPopularRail`、`TvHomeScreen` / `TvPopularScreen` 全部收敛为薄配置封装，仅注入各自数据源与卡片/HUD 样式，彻底消除双写漂移。
6. **测试同步与新增回归用例**：
   - 更新 `test/recommend_player_test.dart` 与 `test/bangumi_player_test.dart`。
   - 新增 `test/home_player_fixes_regression_test.dart` 覆盖上述改动。

## 2. 为什么修改

- 解决推荐页/热门页中多 P 合集无法点选、切相关推荐瞬间闪出原视频封面、返回原推荐视频无法续播三个核心播放体验缺陷，按最新交互需求将导轨换焦改为纯浏览、仅按 OK 切播，并将推荐与热门彻底合并为同一套公共视频流组件，避免后续重复维护与行为漂移。

## 3. 验证结果与遗留事项

- **版本同步**：`pubspec.yaml` 提升至 `1.0.1+7`，对应 Release Tag `v1.0.1`。
- **`flutter analyze`**：`No issues found!`
- **`flutter test`**：`266 / 266 All tests passed!`
- **APK 打包**：
  - `flutter build apk --debug` → 成功（`build/app/outputs/flutter-apk/app-debug.apk`）
  - `flutter build apk --release` → 成功（`build/app/outputs/flutter-apk/app-release.apk`，`59.5MB`）
