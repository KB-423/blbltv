# SPEC-010: 纯享切台退出居中落焦与菜单键呼出控制层焦点穿透规范

> **编号**：SPEC-010  
> **状态**：已审批待落地 (Approved)  
> **关联模块**：`TvFocusGroup`、`TvCenterLockedScrollHelper`、`RailVideoBinding`、`TvRecommendRail`、`TvPopularRail`、`TvRecommendControlOverlay`、`TvHomeScreen`、`TvPopularScreen`、`TvPlayerScreen`、`TvBangumiPlayerScreen`、`TvLivePlayerScreen`

---

## 1. 业务目标与触发按键

1. **纯享切台退出居中落焦**：
   - 在推荐流 / 热门流纯享模式下按 `ArrowUp` / `ArrowDown` 切台后，按 `Back`（`exitPurePlayback`）或在控制层关闭后回到左侧视频栏时，列表必须**立即将当前正在播放的视频卡片居中对齐**，并将主焦点（`primaryFocus`）精准落于该卡片节点。
2. **菜单键呼出控制层及上下切焦**：
   - 在推荐视频 / 全屏播放器播放期间按菜单键（`LogicalKeyboardKey.contextMenu` / 桌面调试 `keyF`）呼出播放控制浮层时，初始焦点锁定在核心控制项（`TvRecommendControlOverlay` 为进度条 `_progressFocusNode`，全屏播放器控制栏为 `_playPauseFocusNode`），且按 `ArrowUp` / `ArrowDown` 必须在各控制行、露头条及顶部返回按钮间自由转移，同时受外层模态围栏保护绝不逃逸到底部页面或顶部导航栏。

---

## 2. 严格作用域边界 (Scope & Boundary)

1. **`TvFocusGroup` 离开冒泡作用域**：
   - `TvEdgeBehavior.leave` 在组内寻焦无果且 `onExit` 未返回命中目标时，必须显式委托父级 `FocusTraversalGroup.maybeOf(state.context).inDirection(currentNode, direction)`；
   - `TvEdgeBehavior.stop` 维持严格阻断，不向上层冒泡；
   - 模态控制面板与弹窗（`TvRecommendControlOverlay`、`TvPlayerControls` 外围、`_QualityDialog`、`_SettingsDialog`）最外层必须使用 `TvEdgeBehavior.stop` 形成隔离围栏。
2. **导轨聚焦对齐作用域**：
   - 仅当视频栏从隐藏恢复可见（`isPurePlayback: true -> false` 或 `showControls: true -> false`）时执行即时 `jumpTo` 居中与限帧重试落焦，并在同步恢复窗口内忽略卡片 0 的瞬态误抢焦事件。
3. **菜单键前后台路由边界**：
   - 仅在 `mounted && (ModalRoute.of(context)?.isCurrent ?? true)` 时消费硬件 `contextMenu` / `keyF` 按键；后台被 `rootNavigator` 压栈遮挡的页面严禁抢占菜单键。

---

## 3. 交互与焦点契约 (Interaction & Focus Contract)

1. 纯享状态下连续切换至任意索引 `N`（含视窗外长列表索引如 `N = 6+`），`TvRecommendRail` / `TvPopularRail` 预对齐滚动并在退出纯享时通过 `jumpFirst: true` 保证第 `N` 项已实例化、处于视窗正中且 `cardNode[N].hasFocus == true`。
2. `TvRecommendControlOverlay` 呼出后：
   - 初始焦点位于进度条行；
   - `ArrowUp` → 点赞 / 点踩 / 投币 / 收藏行（继续 `ArrowUp` 被外层 `stop` 阻断）；
   - `ArrowDown` → 快捷设置行（弹幕 / 画质 / 倍速 / 设置）→ 合集露头条；
   - 露头条按 `ArrowDown` / `OK` 展开抽屉并落焦首个合集卡片；抽屉内按 `ArrowUp` 回到分类 Tab 与收起按钮行。
3. 弹窗（`_QualityDialog` / `_SettingsDialog`）打开时屏蔽底层操控行焦点，关闭时焦点自愈回进度条节点。

---

## 4. 互斥与清理机制 (Cancellation & Teardown)

- `RailVideoBinding.syncScrollAndFocus` 限帧重试回调必须校验 `isMounted()` 与取消令牌/新请求覆写，组件卸载或新一次同步发起时自动失效；
- 页面 `dispose` 时必须从 `HardwareKeyboard.instance` 移除监听器，弹窗与浮层销毁前释放持有的 `FocusNode` 与 `Timer`。
