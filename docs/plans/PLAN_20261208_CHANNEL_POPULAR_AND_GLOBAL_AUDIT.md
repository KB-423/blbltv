---
name: 频道页焦点/视口偏移/卡片裁切修复、热门页统一控制与全站播放防卡顿审视
description: 修复 TvFocusRuntime 任意落焦均同步视口 offset；移除频道页硬编码滚动与自动抢焦，恢复左分类↔右网格记忆与完整卡片标题；热门页完整接入 TvUgcPlayer 悬浮控制；为热门/推荐/番剧补齐 CDN 故障转移防播放卡死。
---

# 频道页焦点/视口偏移/卡片裁切修复、热门页统一控制与全站播放防卡顿审视

## 1. 修改了什么

- **全局焦点视口同步（[`tv_focus_runtime.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/core/tv_focus/tv_focus_runtime.dart)）**：在 `_onPrimaryFocusChanged` 中对所有 `TvFocusScrollPolicy.ensureVisible` 节点补充视口可见性同步（去重避免同帧重复滚动），根治任意路径落焦后滚动 offset 不跟随焦点的问题。
- **频道页焦点、滚动与卡片裁切（[`tv_channel_screen.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/channel/presentation/screens/tv_channel_screen.dart)）**：
  - 为 `_gridListState` 配置真实行高 `estimatedItemExtent: 274.0`，移除 `TvVideoCard` 的 `ensureVisibleOnFocus: false` 与硬编码 `itemExtent: 220.0` 滚动绕路；
  - 仅在真正切换主/子频道时清理网格焦点记忆，从子频道按右/确定键时交由 `TvFocusRuntime.focusGroupByKey('channel.video.grid')` 按组恢复记忆卡片；
  - 卡片宽高比由 `16 / 15.0` 调整为 `0.92`，避免两行标题与 UP 主文字被裁切。
- **全站清除残留顶栏自动抢焦**：清除 [`tv_channel_screen.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/channel/presentation/screens/tv_channel_screen.dart)、[`tv_dynamics_screen.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/dynamics/presentation/screens/tv_dynamics_screen.dart)、[`tv_bangumi_screen.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/bangumi/presentation/screens/tv_bangumi_screen.dart)、[`tv_history_tab.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/user/presentation/widgets/tv_history_tab.dart)、[`tv_favorites_tab.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/user/presentation/widgets/tv_favorites_tab.dart)、[`tv_bangumi_tab.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/user/presentation/widgets/tv_bangumi_tab.dart)、[`tv_login_panel.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/user/presentation/widgets/tv_login_panel.dart) 的自动 `autofocus`。
- **热门页统一控制与全站 CDN 故障转移**：
  - [`popular_player_provider.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/popular/presentation/providers/popular_player_provider.dart) 修复 `openControls()`（不再误调 `exitPurePlayback()`，改为进入纯享+显示控制并遵循已隐藏不回弹原则），补全 `changeQuality` / `changeSpeed` / `setPlayMode` / `seekForward` / `seekBackward`；
  - [`tv_popular_screen.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/popular/presentation/screens/tv_popular_screen.dart) 移除全页 4Hz `globalPlayerManagerProvider` 重建，完整接入 `TvUgcPlayer` 悬浮控制；
  - 为 [`popular_player_provider.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/popular/presentation/providers/popular_player_provider.dart)、[`recommend_player_provider.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/home/presentation/providers/recommend_player_provider.dart)、[`bangumi_player_provider.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/bangumi/presentation/providers/bangumi_player_provider.dart) 全部补齐 `videoFallbackUrls` / `audioFallbackUrls` CDN 故障转移，根治主 CDN `Connection reset` 导致的播放中途卡死。

## 2. 验证结果

- `flutter test` 全部 210 项通过；Release APK 已安装至电视（`192.168.5.11:5555`）实机验证。
