---
name: AUDIT_REMEDIATION_ROUND2
description: 修复二轮全仓审计发现的 UGC 伴随互动真实性/回滚、直播画质面板重复 autofocus 与弹层焦点恢复、推荐/热门列表末尾续翻页、硬编码颜色与静默异常捕获，并同步重写 AGENTS.md 为 Flutter TV 基线
---

# PLAN_20261220_AUDIT_REMEDIATION_ROUND2

## 1. 修改了什么

### P1 功能与交互缺陷修复
1. **UGC 伴随互动真实 API 接入与失败回滚**（[player_repository.dart](../../lib/features/player/data/repositories/player_repository.dart)、[ugc_video_companion_provider.dart](../../lib/features/player/presentation/ugc/ugc_video_companion_provider.dart)）：
   - `PlayerRepository` 新增 `fetchHasCoin`、`fetchHasFav` 与 `toggleFavorite`（接入 `/x/web-interface/archive/coins`、`/x/v2/fav/video/favoured`、`/x/v3/fav/folder/created/list-all`、`/x/v3/fav/resource/deal`）。
   - `UgcVideoCompanionState` 补齐 `aid` 字段；初始化并行拉取点赞/投币/收藏态。
   - `toggleFavorite()` 接入真实收藏 API 并在失败时回滚；`toggleLike()` 失败时同步回滚 `hasDislike`；`doTriple()` 校验接口返回值并在失败时完整回滚 `hasLike`/`hasDislike`/`hasCoin`/`hasFav`。
2. **直播画质面板重复 `autofocus` 与弹层焦点恢复**（[tv_live_player.dart](../../lib/features/player/presentation/live/tv_live_player.dart)）：
   - `_openQualitySheet()` 仅对当前生效清晰度设置 `autofocus: true`（无匹配项时才回退第 0 项），避免第 0 项抢焦。
   - 记录 `_activeModalRoute`（在 `dispose()` 时主动卸载）与 `_overlayReturnFocusKey`（关闭模态路由后通过 `TvFocusRuntime.current?.focusTargetByKey` 优先恢复到触发按钮）。
3. **推荐/热门列表末尾续翻页**（[tv_playback_queue.dart](../../lib/features/player/presentation/ugc/tv_playback_queue.dart)、[recommend_player_provider.dart](../../lib/features/home/presentation/providers/recommend_player_provider.dart)、[popular_player_provider.dart](../../lib/features/popular/presentation/providers/popular_player_provider.dart)、[player_provider.dart](../../lib/features/player/presentation/providers/player_provider.dart)）：
   - `TvPlaybackQueueResolver` 新增 `TvPlaybackNextLoadMoreFeed` 动作与 `hasMoreFeed` 入参；`feedList` 播至本页最后一条且仍有下一页时触发 `playNext()` 加载下一页，仅在无更多页时回退相关推荐。
   - `PopularPlayerNotifier.playNext()` 补齐列表末尾自动调用 `popularFeedProvider.notifier.loadMore()`。

### P2 规范对齐、Token 统一与异常日志化
4. **重写 [AGENTS.md](../../AGENTS.md) 与更新 [README.md](../../README.md)**：
   - 将过时的 Kotlin / Compose-for-TV 规范全面更新为现行 Flutter 3 + Riverpod 3 + GoRouter + `material_ui` + Android 原生 Media3 基线。
   - 在 `README.md` 补充说明 Debug 与 Release 构建均依赖本地固定签名配置。
5. **消除 `lib/features/` 全部硬编码十六进制颜色**：
   - 将 [tv_live_player.dart](../../lib/features/player/presentation/live/tv_live_player.dart)、[tv_ugc_control_overlay.dart](../../lib/features/player/presentation/ugc/tv_ugc_control_overlay.dart)、[tv_ugc_right_option_stack.dart](../../lib/features/player/presentation/ugc/tv_ugc_right_option_stack.dart)、[tv_ugc_player.dart](../../lib/features/player/presentation/ugc/tv_ugc_player.dart)、[tv_top_bar.dart](../../lib/features/main/presentation/widgets/tv_top_bar.dart)、[tv_login_panel.dart](../../lib/features/user/presentation/widgets/tv_login_panel.dart) 中所有 `Color(0x...)` 迁移至 `TvDesignSystem.of(context)` 语义化 Token。
6. **消除 `lib/` 全部静默空 `catch (_) {}`**：
   - 清理全仓 26 处静默空 catch，统一改为明确异常类型（如 `on FormatException` / `on StateError`）与 `debugPrint` 日志。

### 回归测试
7. 在 [audit_remediation_test.dart](../../test/audit_remediation_test.dart) 与 [tv_playback_queue_test.dart](../../test/tv_playback_queue_test.dart) 新增回归用例，覆盖：
   - 直播画质面板非首项 `currentQn` 唯一落焦与关闭后焦点回原触发项；
   - `UgcVideoCompanionNotifier` 的 `toggleFavorite` / `doTriple` 失败回滚；
   - `TvPlaybackQueueResolver` 在 `feedList` 末尾 `hasMoreFeed: true/false` 两种分支决策。

## 2. 为什么修改

完成二轮全仓项目审计中识别的剩余 P1/P2 问题，确保互动状态真实可靠、大屏模态焦点符合契约、列表连播不中断、视觉 Token 统一、异常可观测且项目规范文档与现行 Flutter 技术栈完全一致。

## 3. 验证结果与遗留事项

- `flutter analyze`：0 issues。
- `flutter test`：全量通过。
- `flutter build apk --release` 并安装至已连接小米电视真机（`192.168.5.17:5555`）。
- 遗留事项：无。
