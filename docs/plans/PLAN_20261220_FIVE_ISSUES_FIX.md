---
name: FIVE_ISSUES_FIX
description: 修复播放器进度条浮层接管与长按加速、收藏/追番/历史右侧焦点转移与标题截断、长视频后段卡顿、弹幕偶现卡屏断流及全站卡片文字空间不足五大问题
---

# PLAN_20261220_FIVE_ISSUES_FIX

## 1. 修改了什么

1. **播放器进度条控制权统一与长按加速调节**（[tv_ugc_player.dart](../../lib/features/player/presentation/ugc/tv_ugc_player.dart)、[tv_ugc_control_overlay.dart](../../lib/features/player/presentation/ugc/tv_ugc_control_overlay.dart)）：
   - 移除视频画布在纯享态下对左右方向键的私自 `onSeekBySeconds` 截获；按左/右键统一唤起控制浮层并将焦点落至进度条 `ugc.progress.bar`。
   - `_UgcProgressBar` 接入硬件按键 `KeyDownEvent` / `KeyRepeatEvent` / `KeyUpEvent` 与按住 300ms 自动 120ms 周期加速计时器（兼容不发系统 Repeat 的电视遥控器），支持 `10s -> 15s -> 25s -> 40s` 阶梯加速；拖动预览实时同步浮层时间文字，松手后防抖提交 `onSeekTo`，并每次步进重置浮层自动隐藏计时器。
2. **收藏/追番/历史页面右侧焦点转移与标题显示完整**（[tv_favorites_tab.dart](../../lib/features/user/presentation/widgets/tv_favorites_tab.dart)、[tv_bangumi_tab.dart](../../lib/features/user/presentation/widgets/tv_bangumi_tab.dart)、[tv_history_tab.dart](../../lib/features/user/presentation/widgets/tv_history_tab.dart)、[tv_user_media_card.dart](../../lib/features/user/presentation/widgets/tv_user_media_card.dart)、[tv_material_surface.dart](../../lib/core/tv_ui/material/tv_material_surface.dart)）：
   - `TvSelectableSurface` 补齐 `onDirection` 透传；`TvFavoritesTab` 左侧收藏夹列表与右侧视频网格均开放 `horizontalEdge: TvEdgeBehavior.leave`，左侧按右显式交接焦点至 `user.favorites.content`，右侧首列按左平滑返回左侧收藏夹。
   - `TvFavoritesTab`、`TvBangumiTab` 改用 `LayoutBuilder` 按真实列宽动态计算 `childAspectRatio = cardWidth / (coverHeight + 86.0)`，彻底消除 960×540 TV 逻辑分辨率下的标题竖向裁切。
3. **长视频播放至后段卡顿根因治理**（[TvMedia3PlayerManager.kt](../../android/app/src/main/kotlin/cloud/kitasaitamablues/bili_tv/TvMedia3PlayerManager.kt)、[CdnFailoverDataSource.kt](../../android/app/src/main/kotlin/cloud/kitasaitamablues/bili_tv/CdnFailoverDataSource.kt)）：
   - 优化 `DefaultLoadControl`：`minBufferMs = 20s / maxBufferMs = 35s / targetBufferBytes = 32MB / prioritizeTimeOverSizeThresholds = false / backBuffer = 0`，避免长视频/高码率播放后段堆内存膨胀引发 GC 停顿与解码队列阻塞。
   - Android 12+（API 31+）启用 `DefaultRenderersFactory.forceEnableMediaCodecAsynchronousQueueing()`，防止解复用或 GC 抖动阻塞视频送帧线程。
   - `MergingMediaSource` 启用 `adjustPeriodTimeOffsets = true, clipDurations = true`，消除 B 站 DASH 音视频轨尾部时长微小差异导致的后段时钟卡顿。
   - HTTP 连接/读取超时收紧至 8s，配合 `CdnFailoverDataSource` 超过 512KB 读取后遇长连接尾部断流支持绕回候选池 Range 续传。
4. **弹幕偶现卡屏与后续弹幕消失修复**（[danmaku_repository.dart](../../lib/core/danmaku/danmaku_repository.dart)、[tv_danmaku_overlay.dart](../../lib/core/danmaku/tv_danmaku_overlay.dart)）：
   - `DanmakuRepository` 新增 `fetchSegmentResult`，网络失败时严禁写入空列表缓存；`TvDanmakuOverlay` 在分片拉取失败 5 秒后自动释放分片锁允许重试，消除 6 分钟后续分片永久断流。
   - 缓存单一 `_DanmakuCanvasPainter` 实例，消除每 250ms 重建重复拆装 `repaint` 监听；修复短距离回退/循环重播不重置 `_cursor`；增加 `speedScale` 安全钳位与 `isFinite / 14s` 硬超时自愈清理，杜绝弹幕卡死屏幕。
5. **全站卡片文字空间不足系统性治理**（[tv_search_screen.dart](../../lib/features/search/presentation/screens/tv_search_screen.dart)、[tv_channel_screen.dart](../../lib/features/channel/presentation/screens/tv_channel_screen.dart)、[tv_bangumi_screen.dart](../../lib/features/bangumi/presentation/screens/tv_bangumi_screen.dart)、[tv_live_screen.dart](../../lib/features/live/presentation/screens/tv_live_screen.dart)、[tv_cinema_screen.dart](../../lib/features/bangumi/presentation/screens/tv_cinema_screen.dart)、[tv_recommend_rail.dart](../../lib/features/home/presentation/widgets/tv_recommend_rail.dart)）：
   - 搜索网格、频道网格改用 `LayoutBuilder` 动态保证封面下方 `88dp` 文字空间；番剧/直播网格提高 `textHeight` 至 `82dp`/`86dp`；影视泳道卡片高度提至 `304dp` 并开放两行标题；补齐各卡片 `TextOverflow.ellipsis`。
6. **回归测试**（[five_issues_regression_test.dart](../../test/five_issues_regression_test.dart)）：
   - 新增 3 项回归用例，验证画布左右键唤起进度条浮层与长按加速、收藏页左右跨栏焦点转移、以及弹幕分片网络失败不缓存空结果可自动恢复。

## 2. 为什么修改

逐项根治用户实机反馈的 5 类核心体验缺陷：遥控器左右进度调节交互不统一且不支持长按、收藏/历史/追番跨栏失焦与标题裁切、视频播放至后段卡顿、弹幕偶现卡屏断流以及多页面文字空间不足。

## 3. 验证结果与遗留事项

- `flutter analyze`：0 issues。
- `flutter test`：全量通过。
- `flutter build apk --debug` & `flutter build apk --release`：验证通过。
- 遗留事项：无。
