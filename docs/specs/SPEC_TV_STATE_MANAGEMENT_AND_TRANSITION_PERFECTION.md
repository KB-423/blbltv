# SPEC: TV 状态管理体系化重构与播放衔接平滑化规范 (State Management Re-Architecture & Seamless Transition)

> **编号**：SPEC-006  
> **状态**：设计中与执行中 (In Progress)  
> **涉及模块**：
> - `TvMainShell`、`TvTopBar`、`TvCategoryBar`、`NavRailFocusService`
> - `TvHomeScreen`、`TvRecommendRail`、`recommend_player_provider`
> - `TvPopularScreen`、`TvPopularRail`、`popular_player_provider`
> - `TvBangumiScreen`、`shell_background_provider`
> - `GlobalPlayerManager`、`GlobalTvVideoSurface`

---

## 1. 业务目标与核心问题现象

1. **导轨隐藏唤醒脱离真实视频项**：
   在推荐/热门视频流中，当导轨因 5 秒静止自动隐藏或上下键切台隐藏后，按返回键唤醒导轨，焦点错误地重置到第 0 项卡片（顶部第一条），与当前正在播放的真实视频严重脱节。
2. **顶栏折叠后无法走焦回顶栏**：
   当用户在列表中向下浏览（`index > 0`）导致顶部分类栏折叠坍缩时，按返回键顶栏虽然展开，但由于 `TvCategoryBar` 被系统卸载重建产生 FocusNode 竞态与空指针，遥控器焦点无法移动到顶部分类 Tab 上。
3. **Shell 背景状态泄漏污染其他页面**：
   进入番剧页面后，番剧将当前海报大图注入了全局背景状态；当离开番剧进入分区、个人中心、搜索等无背景页面时，番剧的大图背景残留未被清除，严重破坏多页面状态隔离原则。
4. **`autofocus` 重复激活与切页/回退丢失播放焦点**：
   - `autofocus` 未做冷启动单次约束，每次页面重建或取消 `ExcludeFocus` 均重复强制落焦第 0 项；
   - 从顶栏按向下键进入视频流导轨时，未恢复到原选中的卡片或当前播放卡片，而是粗暴落焦第 0 项。
5. **切台换流过渡卡顿、黑屏或露底旧画面**：
   切台拉取新视频详情与播放流需要 200~800ms，期间播放器视窗要么卡在旧视频残帧，要么在流重装时出现黑屏闪烁，没有做到“切台第 0 毫秒立即严密覆盖目标视频高清预览图，直至新视频第一帧解码完毕才平滑显露”。

---

## 2. 严格作用域边界与状态契约 (Scope & State Contracts)

### 2.1 契约一：冷启动单次 autofocus 与当前项焦点记忆
1. **冷启动单次标志 (`hasCompletedInitialColdBootFocus`)**：
   在应用初次启动进入首页、首屏数据加载完成的第一瞬间，允许对第 0 项卡片触发一次 `autofocus`；一旦触发过，该标志全局置为 `true`，后续页面重建、导轨显隐、路由往返均严禁再将卡片 0 标记为 `autofocus`。
2. **纯享唤醒与切页返回精准锚定 `currentIndex`**：
   - 当导轨从隐藏恢复显示时，**必须精准落焦在 `_getCardFocusNode(currentIndex)`**，绝不允许落到第 0 项；
   - 当从顶栏分类栏按向下键（`direction == TraversalDirection.down`）进入导轨时，导轨必须将焦点精准交接给 `_getCardFocusNode(currentIndex)`，维持大屏空间与思维连续性。

### 2.2 契约二：顶部分类栏生命周期持久化与即时落焦 (No-Dispose CategoryBar)
1. **根因**：原先使用 `isCompactOrHidden ? SizedBox.shrink() : TvCategoryBar()` 动态卸载，导致其内部 `FocusNode` 被 Flutter 树强制 Dispose；当 `showFull()` 被调用并在当前帧请求焦点时，新 Node 尚未完成挂载，导致走焦失败。
2. **重构契约**：
   - `TvCategoryBar` 的生命周期与 `TvMainShell` 完全对齐，在折叠时不销毁组件，采用 `AnimatedSize` 配合 `Offstage(offstage: isCompactOrHidden)` 保留 State；
   - `NavRailFocusService` 维持稳定不灭活的 Tab FocusNodes；
   - 当列表按返回键触发 `showFull()` 时，在同一帧内 `navService.focusSelected()` 能够 100% 成功接管焦点，丝滑落焦在当前选中的分类 Tab（如「推荐」或「热门」）。

### 2.3 契约三：路由严格驱动的 Shell 背景隔离 (Route-Isolated Backgrounds)
1. **根因**：全局 `shellBackgroundProvider` 为跨路由共享的全局单例，番剧页写入后缺乏生命周期严谨守卫，导致离开番剧进入其他路由仍残留显示番剧封面。
2. **重构契约**：
   - 彻底废除跨路由污染逻辑：在 `TvMainShell._buildBackground(currentPath)` 中，背景的渲染必须由当前匹配的**路由路径（`currentPath`）严格主导**：
     - 若 `currentPath == RoutePaths.home || currentPath == RoutePaths.initial`：仅渲染推荐租户视频视窗 `GlobalTvVideoSurface(expectedOwnerId: 'recommend')`；
     - 若 `currentPath == RoutePaths.popular`：仅渲染热门租户视频视窗 `GlobalTvVideoSurface(expectedOwnerId: 'popular')`；
     - 若 `currentPath == RoutePaths.bangumi`：仅在番剧路由下渲染番剧海报大图；
     - 其余路由（`/channel`, `/user`, `/search`, `/live` 等）：**绝对严格渲染默认 TV 暗色渐变质感背景 `_DefaultDarkBackground()`**，从架构根源斩断任何背景泄漏。

### 2.4 契约四：切台第 0 毫秒预览图接管与无缝过渡 (Zero-Black Transition)
1. **换台第 0 毫秒即时展示新预览图**：
   在用户按上下键切台、卡片获焦悬停或点击卡片的第 0 毫秒：
   - 立即调用 `globalPlayerManager.setPendingCover(newVideo.pic, newVideo.bvid)`；
   - `GlobalTvVideoSurface` 在第 0 毫秒立即将顶层预览图切换为新视频高清封面，并将透明度锁定为 1.0；
   - 同步暂停并静音旧流，避免旧画面继续播放造成时空割裂；
2. **无缝揭开视频画面**：
   - 后台异步拉流与硬解码并行推进；
   - 监听底层视频 `isFirstFrameRendered`（第一帧真正送入渲染管线）；
   - 待第一帧渲染完毕后，在 280ms 内通过 `AnimatedOpacity(opacity: 0.0)` 平滑淡出封面，露出新视频动态画面；
   - 全程 0ms 黑屏，0ms 停顿卡跳，实现工业级开播转场体验。
