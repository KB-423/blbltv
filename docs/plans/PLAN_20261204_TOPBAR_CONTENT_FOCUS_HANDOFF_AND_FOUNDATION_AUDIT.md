---
name: PLAN_20261204_TOPBAR_CONTENT_FOCUS_HANDOFF_AND_FOUNDATION_AUDIT
description: 修复顶栏向下恢复错误内容焦点与闪焦竞态，并审计、收敛 TV 焦点运行时和基础组件的职责边界。
---

# 顶栏—内容焦点交接与基础构型审计

## 复现与根因

逐帧 WidgetTester 复现路径为：当前播放卡 5 → 连续向上到卡 0 → 向上到顶栏 → 向下。
实际落点为当前播放卡 5，而不是最后聚焦卡 0；旧实现还允许视频卡获焦时修改顶栏 `compact/full`
模式，导致顶栏在同一次焦点交接中重建，存在“先落视频、再弹回顶栏”的闪焦窗口。

## 修改内容

1. 将“恢复最后内容焦点”与“恢复当前播放项”拆成两条语义。
   - 顶栏向下调用 `restoreLastFocusedCard()`。
   - 纯享退出、控制层关闭仍调用 `focusCurrentCard()`。
2. 删除推荐与热门导轨在卡片获焦时对 `topBarDisplayModeProvider` 的写入；内容区不再控制顶栏模式。
3. 为内容焦点回调增加注册令牌，旧页面只能注销自己的回调，不能覆盖或清空新页面回调。
4. 将搜索、历史、账号 FocusNode 提升到 `NavRailFocusService` 持久托管，并让路径优先的
   `focusSelected()` 覆盖所有顶栏入口。
5. 新增 `TvFocusScrollPolicy`，把焦点请求时的自动滚动策略放进基础焦点组件：
   普通组件默认 `ensureVisible`，居中锁定视频栏使用 `none`，消除两套滚动策略竞争。
6. 移除 `TvMaterialInteractiveSurface` 内部的第二次 `Scrollable.ensureVisible`，避免与运行时重复。
7. 新增逐帧焦点轨迹测试，要求顶栏向下后只出现最后聚焦卡 0，且顶栏模式保持 `full`。

## 构型审计结论

`TvFocusRuntime + TvFocusGroup/Target + TvFocusCoordinator` 的主体方向是正确的：
稳定命名节点、区域隔离、返回根和方向解析可以继续使用，不需要推倒重写。问题集中在边界职责：

- 运行时和业务组件都掌握自动滚动；
- 内容页面直接拥有顶栏模式写权限；
- 单例焦点服务只保存裸回调，没有所有权；
- 顶栏工具入口仍依赖组件内部临时节点。

这四点已按“运行时负责策略、页面负责内容记忆、服务负责节点所有权”的边界收敛。
