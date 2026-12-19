---
name: AUDIT_FULL_REMEDIATION
description: 全量修复功能审计中发现的 P0/P1/P2 缺陷、直播播放器模态路由与画质切换、安全日志脱敏、静态分析告警及死代码清理
---

# PLAN_20261220_AUDIT_FULL_REMEDIATION

## 1. 修改内容

### P0 级缺陷修复
1. **焦点分组记忆清空失效（[tv_focus_runtime.dart](../../lib/core/tv_focus/tv_focus_runtime.dart)）**：
   - `clearGroupMemory` 支持同时匹配完整 `scopeKey/groupKey` 与裸 `groupKey` 后缀，避免所有调用方传裸键时静默失效。
   - `disposeRuntime()` 与 `unregister()` 补齐 `_memoryIndexByGroup` 清理。
2. **前后台切换破坏自动续播（[tv_player_screen.dart](../../lib/features/player/presentation/screens/tv_player_screen.dart)、[tv_bangumi_player_screen.dart](../../lib/features/bangumi/presentation/screens/tv_bangumi_player_screen.dart)、[tv_live_player_screen.dart](../../lib/features/live/presentation/screens/tv_live_player_screen.dart)）**：
   - 移除 `didChangeAppLifecycleState` 在 `inactive/paused/hidden` 阶段提前调用 `pause()` 的行为，将暂停与 `wasPlayingBeforeBackground` 状态记录统一交由原生 `MainActivity.onStop/onStart -> TvMedia3PlayerManager` 管理；Dart 侧在 `paused/hidden` 时仅刷新进度落盘与心跳上报。
3. **PGC 菜单键拦截与入参修复（[tv_bangumi_player_screen.dart](../../lib/features/bangumi/presentation/screens/tv_bangumi_player_screen.dart)、[bangumi_player_provider.dart](../../lib/features/bangumi/presentation/providers/bangumi_player_provider.dart)）**：
   - 移除 `TvBangumiPlayerScreen._handleHardwareKey` 对 `contextMenu`/`keyF` 的提前截断，交由 `TvUgcPlayer` 统一接管菜单键。
   - 将路由传入的 `widget.epId` 通过 `setInitialEpisodeId` 透传至 `BangumiPlayerNotifier`，优先定位指定剧集并在同集时恢复进度。

### P1 级体验与核心链路修复
4. **播完暂停模式（`TvUgcPlayMode.pauseAtEnd`）完整闭环**：
   - [tv_playback_queue.dart](../../lib/features/player/presentation/ugc/tv_playback_queue.dart) 优先判断 `TvUgcPlayMode.pauseAtEnd` 返回 `TvPlaybackNextNone()`。
   - 同步更新 `TvPlayMode`、[recommend_player_provider.dart](../../lib/features/home/presentation/providers/recommend_player_provider.dart)、[popular_player_provider.dart](../../lib/features/popular/presentation/providers/popular_player_provider.dart)、[bangumi_player_provider.dart](../../lib/features/bangumi/presentation/providers/bangumi_player_provider.dart)、[tv_home_screen.dart](../../lib/features/home/presentation/screens/tv_home_screen.dart)、[tv_popular_screen.dart](../../lib/features/popular/presentation/screens/tv_popular_screen.dart)。
5. **弹幕最后一帧残留卡屏修复（[tv_danmaku_overlay.dart](../../lib/core/danmaku/tv_danmaku_overlay.dart)）**：
   - `_onTick` 记录本帧移除数量 `removedThisFrame`，当最后一条弹幕过期/离屏时仍触发 `_paintTick.value++` 清空画布。
6. **心跳上报与画质切换完善**：
   - [player_repository.dart](../../lib/features/player/data/repositories/player_repository.dart) `reportHeartbeat` 支持 `type`、`subType`、`epid`、`sid`；PGC 传 `type: 4, epid, sid`。
   - 推荐/番剧补齐起播立即上报；热门流播放器 [popular_player_provider.dart](../../lib/features/popular/presentation/providers/popular_player_provider.dart) 补齐起播、15 秒周期与退出心跳上报。
   - `RecommendPlayerNotifier.changeQuality` 透传 `videoFallbackUrls`/`audioFallbackUrls` 并持久化 `preferredQuality`；`BangumiPlayerNotifier.changeQuality` 持久化 `preferredQuality`。
7. **PGC 空操作按钮隐藏（[tv_ugc_control_overlay.dart](../../lib/features/player/presentation/ugc/tv_ugc_control_overlay.dart)）**：
   - 仅在对应回调非 `null` 时渲染追更、点赞、点踩、投币、收藏按钮。
8. **直播播放器模态路由与真实清晰度切换**：
   - [live_repository.dart](../../lib/features/live/data/repositories/live_repository.dart) 新增 `LivePlayInfo` / `LiveQualityOption` 与 `fetchLivePlayInfo`，解析 `g_qn_desc` 与 `accept_qn`。
   - [live_player_provider.dart](../../lib/features/live/presentation/providers/live_player_provider.dart) 新增 `changeQuality(int)`。
   - [tv_live_player.dart](../../lib/features/player/presentation/live/tv_live_player.dart) 将详情、转发扫码、清晰度面板全部迁移至 `TvModalOverlayRoute`，移除裸 `if` 叠层与硬编码 `'LIVE · 原画'`。

### P2 级导航交接、安全、静态分析与文档清理
9. **页面焦点交接与资源释放**：
   - [tv_bangumi_screen.dart](../../lib/features/bangumi/presentation/screens/tv_bangumi_screen.dart) 解除“顶部”按钮向左跳顶栏拦截并释放 `_gridListState`；[tv_channel_screen.dart](../../lib/features/channel/presentation/screens/tv_channel_screen.dart) 释放 3 个 `TvLazyListState`。
   - [tv_search_screen.dart](../../lib/features/search/presentation/screens/tv_search_screen.dart) 无影视横排时，首行按上优先回到搜索输入框而非直接跳过。
   - [tv_settings_screen.dart](../../lib/features/settings/presentation/screens/tv_settings_screen.dart) 与 [tv_user_screen.dart](../../lib/features/user/presentation/screens/tv_user_screen.dart) 补齐内容焦点恢复回调与 `TvFocusMemoryBoundary`；消除 `TvUserScreen._buildBody` 的裸 `dynamic`。
10. **安全脱敏与文案合规**：
    - [api_client.dart](../../lib/core/network/api_client.dart) 新增 `ApiClient.sanitizeUriForLog` 对 `csrf`/`bili_jct`/`SESSDATA`/`access_key`/`token`/`cookie` 参数脱敏。
    - [tv_settings_screen.dart](../../lib/features/settings/presentation/screens/tv_settings_screen.dart) 修正 `"关于 bilibili TV"` 拼写，并将输入法诊断入口限制在 `kDebugMode` 且净化文案。
11. **静态分析清零、死代码删除与文档同步**：
    - 清零 `flutter analyze` 全部 25 个 warning/info。
    - 删除 0 引用的旧文件：`tv_nav_rail.dart`、`tv_page_header.dart`、`tv_user_header.dart`。
    - 同步修正 [README.md](../../README.md) 签名配置路径，并在过时的两份旧搜索 IME Spec 顶部标注已被内联原生代理方案取代。

## 2. 为什么修改

依据全仓功能与文档审计结论，消除焦点记忆清空失效、前后台恢复失效、PGC 菜单键失灵、播完暂停不生效、弹幕最后一帧卡屏、心跳缺失、直播播放器未接入模态路由与画质切换、日志凭据泄露风险及静态分析告警。

## 3. 验证结果与遗留事项

- `flutter analyze`：**0 issues**。
- `flutter test`：**229 / 229 全部通过**（含新增 [audit_remediation_test.dart](../../test/audit_remediation_test.dart) 5 项回归测试）。
- `flutter build apk --release`：验证 Release 正式签名构建结果。
- 遗留事项：`AGENTS.md` 当前仍为原生 Kotlin/Compose-for-TV 迁移目标文档，与现行 Flutter 代码库并存；`docs/api_backlog.md` 中未排期的新增业务接口（如外挂字幕、评论区、稍后再看、排行榜）保持 Backlog 状态待后续需求立项。
