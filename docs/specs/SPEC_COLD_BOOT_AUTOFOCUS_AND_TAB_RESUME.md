# SPEC-003: 冷启动首焦落卡片0、切页底图多租户隔离与断点自愈续播契约

> **文档标识**：`SPEC-003-COLD-BOOT-AUTOFOCUS-AND-TAB-RESUME`  
> **生效模块**：`TvCategoryBar`, `TvRecommendRail`, `TvPopularRail`, `TvHomeScreen`, `TvPopularScreen`, `GlobalTvVideoSurface`, `TvMainShell`, `ShellBackgroundNotifier`, `RecommendPlayerNotifier`, `PopularPlayerNotifier`, `GlobalPlayerManager`  
> **遵循规范**：`AGENTS.md` 第 6 节（需求工程、交互契约与作用域边界规范）

---

## 1. 痛点定位与根本原因分析

### 痛点 1：首次冷启动打开时，未由推荐页视频流第 1 个视频（卡片 0）获取焦点
* **根因**：
  1. `TvCategoryBar` 的“推荐” Tab 错误地配置了 `autofocus: widget.currentPath == RoutePaths.home || widget.currentPath == RoutePaths.initial`，导致 Flutter 焦点树构建时优先将焦点交给了顶部导航栏的“推荐”文字按钮；
  2. `TvRecommendRail` 的 `_RecommendRailCard` 默认 `autofocus: false`，未能声明首卡获得焦点的意图；
  3. 当冷启动时数据从网络或仓储异步返回、列表卡片首次挂载时，系统焦点已提前锚定在顶部栏，不再回落到视频流。
* **契约与应对**：
  1. **移除顶栏抢焦点**：`TvCategoryBar` 的所有 Tab 一律不设置静态抢占式 `autofocus: true`；
  2. **首卡声明 autofocus**：`TvRecommendRail` 中卡片 `index == 0` 时显式设置 `autofocus: true`；
  3. **数据挂载焦点自愈守卫**：在 `TvRecommendRail` 数据从空变更为非空的一刻，若当前页面尚未聚焦在卡片列表上，在下一帧自动通过 `_getCardFocusNode(0).requestFocus()` 锚定至首张卡片。

---

### 痛点 2：从推荐切换到热门再切换回推荐后，背景底图永久残留热门封面，且推荐视频未能正确恢复起播
* **根因**：
  1. **背景模式默认值错误导致所有 Tab 全量挂载播放器**：
     `ShellBackgroundNotifier` 默认状态为 `ShellBackgroundType.player`，导致直播、频道、番剧、个人中心、搜索等所有非视频流页面均全屏挂载了 `GlobalTvVideoSurface`；
  2. **视窗多租户隔离失效（跨租户泄露封面）**：
     `GlobalTvVideoSurface` 的 `_buildSnapshotOrCover` 无条件读取 `kernelState.activeSession`。当离开热门页时，热门会话虽被 pause，但其 `coverUrl` 依然驻留在 `activeSession` 中。切回推荐或其他 Tab 时，视窗未能比对 `expectedOwnerId`，将热门的封面图直接作为通用底图渲染到了所有页面；
  3. **常驻 Notifier 缺乏页面切回恢复钩子**：
     `recommendPlayerProvider` 是非 `autoDispose` 的常驻单例，其 `build()` 仅在冷启动运行一次。当离开推荐页时调用了 `releasePlayer('recommend')` 暂停并释放了播放器；当从热门切回推荐页时，`TvHomeScreen` 重新挂载，但未主动通知 `RecommendPlayerNotifier` 索回播放器，导致播放内核停滞在暂停态，背景底图也无法推进到新首帧。
* **契约与应对**：
  1. **背景模式精准受控**：
     - `ShellBackgroundNotifier` 默认初始化为 `ShellBackgroundType.defaultDark`；
     - `tv_main_shell` 仅在 `isVideoStreamTab`（推荐与热门）或显式 `ShellBackgroundType.player` 时挂载视频播放视窗，其他非视频流 Tab 统一展示深色质感底图；
     - `tv_main_shell` 挂载 `GlobalTvVideoSurface` 时显式传入 `expectedOwnerId`（推荐页传 `'recommend'`，热门页传 `'popular'`）；
  2. **视窗多租户硬隔离（Multi-Tenant Surface Isolation）**：
     - `GlobalTvVideoSurface` 在 `isLiveVideoReady` 判定中，若提供了 `expectedOwnerId`，必须严格满足 `kernelState.activeOwnerId == expectedOwnerId`；
     - 在过渡层展示封面或快照时，若当前活跃会话不属于 `expectedOwnerId`，严格回退查询 `getCachedSession(expectedOwnerId)`。绝不跨租户显示其他组件的封面图；
  3. **断点自愈续播（Auto-Resume & Session Restoration）**：
     - `RecommendPlayerNotifier` 与 `PopularPlayerNotifier` 暴露标准的 `resumePlayback()` 方法；
     - 优先从 `GlobalPlayerManager.getCachedSession` 取出暂存的 `lastPosition` 与流地址，重新调用 `claimPlayer` 恢复起播并重新接管事件流；
     - `TvHomeScreen.initState` 与 `TvPopularScreen.initState` 在组件挂载完成后，立即调用 `resumePlayback()` 自愈起播。

---

## 2. 状态机与租约交接时序流

```mermaid
sequenceDiagram
    participant User as 用户
    participant Bar as TvCategoryBar
    participant RecView as TvHomeScreen / RecRail
    participant PopView as TvPopularScreen / PopRail
    participant Manager as GlobalPlayerManager
    participant Surface as GlobalTvVideoSurface

    Note over RecView: 冷启动：RecommendRailCard_0 获得 autofocus: true
    RecView->>Manager: claimPlayer('recommend', sessionA)
    Manager-->>Surface: activeOwnerId='recommend', 播放视频 A

    User->>Bar: 按上方向键移入顶栏，切换至「热门」
    RecView->>Manager: pauseAndStopAudio() -> releasePlayer('recommend')
    Note over Manager: 保存 sessionA (含 lastPosition) 至 cachedSessions['recommend']
    
    Bar->>PopView: 路由切入 /popular
    PopView->>Manager: resumePlayback() / playAt(0) -> claimPlayer('popular', sessionB)
    Manager-->>Surface: expectedOwner='popular', activeOwnerId='popular', 播放视频 B

    User->>Bar: 遥控器切回「推荐」Tab
    PopView->>Manager: pauseAndStopAudio() -> releasePlayer('popular')
    Note over Manager: 保存 sessionB 至 cachedSessions['popular']
    
    Bar->>RecView: 路由切入 / (TvHomeScreen initState)
    Note over Surface: expectedOwner='recommend' -> 仅展示 cachedSession['recommend'] 封面，绝不展示热门封面！
    RecView->>Manager: resumePlayback() -> claimPlayer('recommend', cachedSessionA)
    Note over Manager: 从 sessionA.lastPosition 携带原点起播！
    Manager-->>Surface: 首帧渲染完毕 (activeOwnerId='recommend') -> 平滑淡出封面，无缝恢复播放！
```

---

## 3. 验收标准与测试用例

- [ ] **用例 1 (冷启动首焦自动锁定卡片 0)**：
  进入应用推荐首页，在首屏构建完毕后，**主焦点（primaryFocus）必须 100% 落在 `RecommendRailCard_0` 上**，顶部分类栏“推荐”Tab 无焦点。
- [ ] **用例 2 (跨 Tab 背景多租户隔离)**：
  在热门页播放视频后，遥控器切换到“直播”或“频道”Tab，**背景底图必须为深色质感背景，严禁残留任何热门视频的封面或画面**。
- [ ] **用例 3 (推荐与热门来回切换原点断点自愈续播)**：
  推荐页播放至进度 00:15 -> 切换到热门页起播视频 -> 再次切回推荐页 -> **底图瞬间显示推荐视频封面（非热门封面）-> 并在 280ms 内无缝恢复推荐视频播放，播放进度保留在 00:15 原点续播**。
