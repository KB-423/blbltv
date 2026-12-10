---
name: Compose-for-TV 焦点引擎底层修复及四项交互与直播问题修复
description: 修复 TvFocusRuntime 组候选框矩形、常驻 TvLazyListState 驱动复原与嵌套滚动同步；分离 PGC 剧集副标题与在线人数；独立扫码登录页 /login；禁用全站顶栏切页自动抢焦点；修复直播白屏转场、多 CDN/协议自动故障转移与返回恢复原直播卡片焦点。
---

# Compose-for-TV 焦点引擎底层修复及四项交互与直播问题修复

## 1. 修改了什么

### 1.1 Compose-for-TV 焦点与懒加载底层引擎修复
- **[`tv_focus_runtime.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/core/tv_focus/tv_focus_runtime.dart)**：
  - 组候选框优先取组容器自身边界（`_rectOf(child.node)`）而非单个入口卡片，根治横向右移后再按上/下跨行失焦；
  - 新增 `_memoryIndexByGroup`、`focusGroupByKey`、`clearGroupMemory`，并在 `_focusGroupEntry` 中接入常驻 `TvLazyListState` 驱动复原（`onMaterializeItem`）；
  - 修正嵌套滚动 `_ensureNodeVisible` 对外层 `Scrollable` 的视口可见性计算。
- **[`tv_focus_group.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/core/tv_focus/tv_focus_group.dart)**、[`tv_focus_types.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/core/tv_focus/tv_focus_types.dart)、[`tv_focusable.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/core/tv_focus/tv_focusable.dart)、[`tv_lazy.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/core/tv_ui/foundation/tv_lazy.dart)：新增 `TvLazyItemIndexScope` 与 `onMaterializeItem` 接入 `TvLazyColumn` / `TvLazyRow` / `TvLazyVerticalGrid` / `TvLazyHorizontalGrid`。
- **[`tv_ugc_control_overlay.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/player/presentation/ugc/tv_ugc_control_overlay.dart)**：清理手工 `_cardNodes` 与记忆绕路代码，恢复标准 `ListView.builder` + `TvLazyRow` 并统一走 `TvFocusRuntime.focusGroupByKey`。

### 1.2 四项具体问题修复
1. **PGC/电视剧副标题与在线人数分离**：[`tv_ugc_player_contract.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/player/presentation/ugc/tv_ugc_player_contract.dart) 新增 `subtitle` 字段，[`tv_pgc_player.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/player/presentation/pgc/tv_pgc_player.dart) 将分集名写入 `subtitle` 而非 `onlineCount`，[`tv_ugc_control_overlay.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/player/presentation/ugc/tv_ugc_control_overlay.dart) 分行展示，不再拼出“3 分集名 人正在看”。
2. **独立扫码登录页**：新增 [`tv_login_screen.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/user/presentation/screens/tv_login_screen.dart) 并注册根级独立路由 `/login`（[`route_paths.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/router/route_paths.dart)、[`app_router.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/router/app_router.dart)），设置页/动态页点击“去登录”直接 `push(/login)`，不再与顶栏「历史」页混淆。
3. **禁止所有页面自动抢占顶栏焦点**：移除 [`tv_top_bar.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/main/presentation/widgets/tv_top_bar.dart) 点击已选中顶栏项自动跳入内容的行为，以及 [`tv_bangumi_screen.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/bangumi/presentation/screens/tv_bangumi_screen.dart)、[`tv_live_screen.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/live/presentation/screens/tv_live_screen.dart)、[`tv_user_screen.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/user/presentation/screens/tv_user_screen.dart)、[`tv_settings_screen.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/settings/presentation/screens/tv_settings_screen.dart)、[`tv_search_screen.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/search/presentation/screens/tv_search_screen.dart)、[`tv_dynamics_screen.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/dynamics/presentation/screens/tv_dynamics_screen.dart) 的自动抢焦逻辑。
4. **直播白屏、播放可用性与返回焦点修复**：
   - [`app_router.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/router/app_router.dart) 全屏播放器与登录路由统一使用 `NoTransitionPage`，[`tv_live_player.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/player/presentation/live/tv_live_player.dart) 起播前渲染深色底板 `#0C0E14`，消除白屏闪现；
   - [`live_repository.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/live/data/repositories/live_repository.dart) 收集全部备用 CDN host 与多协议候选流（`fetchLivePlayUrls`），[`live_player_provider.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/live/presentation/providers/live_player_provider.dart) 接入错误监听与 7 秒起播超时自动切换备用线路；
   - [`tv_live_screen.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/live/presentation/screens/tv_live_screen.dart) 接入 `TvFocusMemoryBoundary` 并在退出直播间返回时恢复原点击直播卡片焦点。

## 2. 验证结果

- 全量焦点、页面与播放器测试全部通过；Release APK 已安装至电视（`192.168.5.11:5555`）实机验证。
