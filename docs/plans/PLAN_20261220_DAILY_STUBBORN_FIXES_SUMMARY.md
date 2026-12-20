---
name: DAILY_STUBBORN_FIXES_SUMMARY
description: 2026-12-20 遗留顽固问题集中根治总览（解码绿屏/预告片降级、导轨单所有权、高清与节日闪屏预加载、进度条焦锁与模态防穿透、全站沉浸与整行顶对齐、播放浮层统一生命周期、4K回退480P与刷新率标签、全站辉光防裁切、Release友好报错）
---

# PLAN_20261220_DAILY_STUBBORN_FIXES_SUMMARY

本日集中根治了 9 类长期遗留的大屏体验与底层架构顽固问题，全量均沉淀在共享基础设施层并补充回归测试：

## 1. 播放与解码底层

1. **非 8 像素垂直对齐 HEVC 底部绿屏/乱码 & PGC 预告片降级**（详见 [PLAN_20261220_HEVC_HEIGHT_ALIGNMENT_AND_PGC_TRAILER.md](./PLAN_20261220_HEVC_HEIGHT_ALIGNMENT_AND_PGC_TRAILER.md)）
   - 在 [player_repository.dart](../../lib/features/player/data/repositories/player_repository.dart) 补齐 `h % 8 != 0` 检测（修复 `BV1dsHL6oEQN` `1920x1076` 底部绿条）。
   - 在 [bangumi_repository.dart](../../lib/features/bangumi/data/repositories/bangumi_repository.dart) 与 [bangumi_player_provider.dart](../../lib/features/bangumi/presentation/providers/bangumi_player_provider.dart) 为仅有预告片的剧场版（如 `season_id=44864`）提供 `fetchSeasonPlayableContent` 兜底与明确状态提示。
2. **清晰度设 4K 变成 480P & 画质列表增加刷新率与状态标签**（详见 [PLAN_20261220_FIX_4K_QUALITY_480P_FALLBACK.md](./PLAN_20261220_FIX_4K_QUALITY_480P_FALLBACK.md)）
   - `_selectBestCodecTrack` 改为先锁定唯一目标清晰度层级，再在该清晰度内做编解码与码率排序，彻底杜绝 `852x480`（非 128 对齐 AVC 400 分）击败 `1920x1080`（HEVC 300 分）。
   - `VideoQualityItem`（[play_url_model.dart](../../lib/models/video/play_url_model.dart)）与画质菜单（[tv_ugc_right_option_stack.dart](../../lib/features/player/presentation/ugc/tv_ugc_right_option_stack.dart)）、底栏按钮（[tv_ugc_control_overlay.dart](../../lib/features/player/presentation/ugc/tv_ugc_control_overlay.dart)）同步展示真实帧率（如 `超清 4K · 120fps`、`高清 1080P · 60fps`）与 `硬件不支持` / `大会员` / `需登录` 提示标签。
3. **全站播放器悬浮控件生命周期统一**（详见 [PLAN_20261220_PLAYER_OVERLAY_UNIFIED_LIFECYCLE.md](./PLAN_20261220_PLAYER_OVERLAY_UNIFIED_LIFECYCLE.md)）
   - `PlayerState` / `BangumiPlayerState` / `LivePlayerState` 的 `showControls` 默认统一为 `false`，所有入口（搜索/历史/频道/动态/收藏/番剧/影视/直播）打开视频默认纯享播放。
   - [tv_ugc_player.dart](../../lib/features/player/presentation/ugc/tv_ugc_player.dart) 与 [tv_live_player.dart](../../lib/features/player/presentation/live/tv_live_player.dart) 在 `isPlaying: false -> true` 时自动补启 5 秒隐藏定时器，并在浮层可见期的任意方向键/按键或焦点移动时即时续期，杜绝中途自动隐藏。

## 2. 遥控器焦点、返回栈与大屏布局

4. **推荐/热门导轨单所有权清理**（详见 [PLAN_20261220_RECOMMEND_RAIL_SINGLE_OWNER.md](./PLAN_20261220_RECOMMEND_RAIL_SINGLE_OWNER.md)）
   - 移除 `TvRecommendRail` / `TvPopularRail` 的双重滚动/聚焦抢控与双菜单监听，绑定 `bvid` 校验 `scheduleHoverPlay`，杜绝快速下移后白色选中底色丢失。
5. **进度条 `00:00` 锁焦、消除首帧粉转白闪烁与模态返回防穿透**（详见 [PLAN_20261220_PROGRESS_MODAL_BACK_AND_TOP_FADE.md](./PLAN_20261220_PROGRESS_MODAL_BACK_AND_TOP_FADE.md)）
   - `ugc.progress.bar` 锁定左右 `TvFocusRedirect.cancel()` 并增加 `expectInitialFocus` 消除第 0 帧粉转白闪烁。
   - [tv_back_handler.dart](../../lib/core/tv_focus/tv_back_handler.dart) 与 [tv_modal_overlay_route.dart](../../lib/core/tv_focus/tv_modal_overlay_route.dart) 抑制 Android `KEYCODE_BACK` `ACTION_UP` 尾随系统返回，修复右侧设置浮层按返回穿透关闭底层控制浮层。
6. **全站沉浸态规则重构 & 整行顶对齐滚离模式**（详见 [PLAN_20261220_SHELL_IMMERSIVE_AND_ROW_START_SCROLL.md](./PLAN_20261220_SHELL_IMMERSIVE_AND_ROW_START_SCROLL.md)）
   - [tv_main_shell.dart](../../lib/features/main/presentation/screens/tv_main_shell.dart) 与 [tv_top_bar.dart](../../lib/features/main/presentation/widgets/tv_top_bar.dart) 彻底移除 64px 透明占位 `compact` 栏；右上角头像与时钟独立为 `Stack` 顶层 `TvShellStatusOverlay`（与播放浮层同生命周期）；非全屏播放器页恒显顶栏，推荐/热门严格按 `index == 0` 非沉浸、`index >= 1` 及纯享/控制浮层沉浸。
   - [tv_focus_runtime.dart](../../lib/core/tv_focus/tv_focus_runtime.dart) 修复 `_groupForScrollable`（通过 `TvFocusGroupInherited` 直接解析）并新增 `_resolveDirectSliverItemBox`；[tv_lazy.dart](../../lib/core/tv_ui/foundation/tv_lazy.dart) 新增 `TvLazyFocusAlignment.start` 与 `center` 解耦，彻底解决追番多行标题残留与卡片底部多余留白、影视板块标题切行/返回被遮挡、个人中心历史/收藏/追番越界盖住 Tab 及历史 PGC 项 `stableKey` 冲突卡死与游标翻页。
7. **全站焦点放大与辉光防裁切**（详见 [PLAN_20261220_TV_LAZY_HORIZONTAL_OVERSCAN_CLIP.md](./PLAN_20261220_TV_LAZY_HORIZONTAL_OVERSCAN_CLIP.md)）
   - 顶栏展开态解除 `ClipRect`、推荐/热门导轨移除 `ShaderMask` 强制边界裁切、`_TvVerticalOnlyClipper` 横向预留 `48px`、底部 `24px`、顶部按 `(spacing - contentPadding.top).clamp(0, 24)` 自动外扩；全宽历史行 `focusScale` 收紧为 `1.015`。

## 3. 品牌闪屏与异常处理

8. **高清 2233 闪屏、4K 粉色 Wordmark 与节日闪屏预加载**（详见 [PLAN_20261220_BRAND_FESTIVAL_SPLASH_PRELOAD.md](./PLAN_20261220_BRAND_FESTIVAL_SPLASH_PRELOAD.md)）
   - 替换高清无锯齿 2233 插画与 4K 矢量栅格化粉色 `bilibili` 字标，接入 `/x/v2/splash/brand/list`（[splash_preload_service.dart](../../lib/core/services/splash_preload_service.dart)）支持节日闪屏预加载。
9. **Release 友好错误提示与 Debug 原始报错分流**（详见 [PLAN_20261220_FRIENDLY_RELEASE_ERROR_DIALOG.md](./PLAN_20261220_FRIENDLY_RELEASE_ERROR_DIALOG.md)）
   - 新增 [tv_error_message_formatter.dart](../../lib/core/utils/tv_error_message_formatter.dart) 并接入 [tv_status_view.dart](../../lib/widgets/tv_status_view.dart)，Release 自动转换为友好中文提示与图标，Debug 保持原样透传。

## 4. 验证结果

- `flutter analyze`：0 issues
- `flutter test`：253 / 253 全部通过
- `flutter build apk --release`：构建通过（59.3 MB）
- 真机部署：已安装并验证于 Android TV（`192.168.5.17:5555`）
