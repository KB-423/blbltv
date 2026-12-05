---
name: rail-center-focus-slot-lock
description: 修复首页推荐与热门视频栏换焦时焦点先移动、视频流后追赶的问题，改为首帧先锁定目标槽位再提交焦点。
---

# PLAN_20261205_RAIL_CENTER_FOCUS_SLOT_LOCK

## 修改原因

推荐导轨中相邻卡片已挂载时，旧逻辑直接调用 `requestFocus()`，随后在焦点回调里启动
`animateTo` 居中。这样第一帧中获焦环已经移动到相邻卡片，列表才用 250ms 动画追赶，
表现为“焦点先动、视频流后动”。

从顶栏再次进入导轨时也存在同样顺序：目标节点已挂载时直接恢复焦点，没有先把滚动锚点
恢复到该卡片的固定槽位。

## 修改内容

1. 为 `TvLazyColumn` 增加 `TvLazyFocusAlignment.center` 基础能力。
2. LazyColumn 监听当前主焦 Target，通过运行时暴露的 `focusOrder` 与
   `estimatedItemExtent` 自动计算并同步锁定居中 offset。
3. 推荐/热门页删除常规换焦中的重复 offset 计算，只声明 LazyColumn 居中策略。
4. 已挂载卡片保持先提交 `requestFocus` 以保护 Sliver Element；LazyColumn 在焦点变化后、
   下一帧绘制前完成同步 `jumpTo`。
5. 顶栏重新进入导轨、纯享退出和当前播放卡恢复仍通过焦点提交触发同一 LazyColumn 能力。
6. `RailVideoBinding.syncScrollAndFocus` 保留目标未挂载时的预滚动与逐帧焦点重试职责。
7. 强化 Widget 测试：换焦后第一次 `pump()` 即断言新卡片中心位置不变。
8. 新增顶栏返回导轨测试：人为偏移滚动位置后按向下键，首帧必须回到原视觉槽位。
9. 将 build number 提升到 `5`，用于在已连接电视上覆盖安装并做真实遥控器验收。
10. 新增独立 `TvLazyColumn` 基础测试，不依赖推荐/热门业务验证居中槽位行为。

## 验证

1. `home_feed_test.dart` 首帧焦点槽位用例通过。
2. `topbar_rail_handoff_test.dart` 顶栏再次进入导轨用例通过。
3. 连续向下导航、队列截断、纯享恢复和顶栏交接回归通过。
4. `dart format` 与相关 Widget 测试通过。
