---
name: single-player-kernel
description: 收敛全应用播放器为唯一全局内核实例（GlobalPlayerManager），实现界面绑定抢占互斥、原子化音视频双轨挂入（未传即没有）及各播放界面独立状态记录。
---

# PLAN_20261128_SINGLE_PLAYER_KERNEL

## 为什么修改
1. **存在多实例并发播放问题**：此前仅推荐页与热门页共用 `GlobalPlayerManager`，而普通视频全屏（`PlayerNotifier`）、番剧全屏（`BangumiPlayerNotifier`）和直播全屏（`LivePlayerNotifier`）仍各自调用 `TvPlayerEngineHelper.createPlayer()` 新建独立的 `Player` 与 `VideoController`，导致前后台可能同时解码出声。
2. **轨道清理与状态职责耦合**：外部实例与全局实例各自配置底层参数、HDR Surface 切换和音轨，且缺乏统一的「未传即没有」双轨清空契约。

## 修改了什么
1. **全局唯一内核收口**（[`global_player_manager.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/core/player/global_player_manager.dart)、[`tv_player_engine_helper.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/core/utils/tv_player_engine_helper.dart)、[`tv_video_viewport.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/widgets/tv_video_viewport.dart)）：
   - 全仓库仅保留 `GlobalPlayerManager` 内的唯一 1 份 `Player` 与 `VideoController`。
   - 新增独占绑定机制 `bindOwner(ownerId)` / `unbindOwner(ownerId)` / `isOwner(ownerId)` 与 `ownerEpoch` 令牌，新界面绑定瞬间立即停掉旧宿主，彻底阻断旧宿主异步起播或后台偷跑。
   - 新增原子化双轨挂入 `mountMedia(...)`：每次挂入同时重新配置 `vid` 与 `aid`/`audio-files`；未传 `videoUrl` 时强制关闭 `vid=no`，未传 `audioUrl`（且非 `embeddedAudio`）时强制清空 `audio-files` 并设 `aid=no`。
2. **全业务播放器迁移与状态自持**：
   - [`player_provider.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/player/presentation/providers/player_provider.dart)、[`bangumi_player_provider.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/bangumi/presentation/providers/bangumi_player_provider.dart)、[`live_player_provider.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/live/presentation/providers/live_player_provider.dart) 全部移除私有 `Player` 创建与销毁，改为绑定全局内核并各自保存自己的播放状态与进度。
   - [`recommend_player_provider.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/home/presentation/providers/recommend_player_provider.dart) 与 [`popular_player_provider.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/popular/presentation/providers/popular_player_provider.dart) 的流订阅增加 `isOwner` 守卫，防止被全屏页抢占期间误消费前台流事件。
3. **业务层彻底剥离 `media_kit` 耦合与统一遥测接口**：
   - `GlobalPlayerManager` 对外提供宿主隔离的标准化事件流（`positionStreamFor`、`durationStreamFor`、`playingStreamFor`、`bufferingStreamFor`、`completedStreamFor`、`errorStreamFor`）、同步状态查询（`currentPositionFor`、`currentDurationFor`、`isPlayingFor`）、控制接口（`playFor`/`pauseFor`/`togglePlayFor`/`seekToFor`/`setRateFor`/`setVolumeFor`/`stopAudioFor`）以及遥测快照 `getTelemetrySnapshot(qn)`（`TvPlayerTelemetry`）。
   - 全部 5 个播放业务 Provider、3 个全屏播放页与 [`tv_player_debug_overlay.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/player/presentation/widgets/tv_player_debug_overlay.dart) 已实现 **0 `package:media_kit` 导入** 与 **0 裸 `Player` 暴露**。
4. **新增契约测试**：
   - [`test/global_player_kernel_test.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/test/global_player_kernel_test.dart) 验证宿主抢占互斥与原子双轨「未传即没有」契约。
