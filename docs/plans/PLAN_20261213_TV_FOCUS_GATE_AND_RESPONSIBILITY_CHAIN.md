---
name: TV 专属焦点强门禁、资格审查责任链与终态原地驻留锁
description: 在 TvFocusRuntime 与 TvFocusTraversalPolicy 中落地非 TV 节点强门禁、可挂载资格审查责任链（TvFocusEligibilityInterceptor）、无目标终态原地驻留锁及多候选声明式 Label 路由（TvFocusRedirect.toAny），从根源杜绝莫名失焦。
---

# TV 专属焦点强门禁、资格审查责任链与终态原地驻留锁

## 1. 修改了什么

- **[`tv_focus_types.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/core/tv_focus/tv_focus_types.dart)**：
  - 新增 `TvFocusEligibilityContext` 与 `TvFocusEligibilityInterceptor`，支持向责任链挂载自定义候选资格审查拦截器；
  - 新增 `TvFocusRedirect.toAny(List<String>)`，支持按优先级声明多个候选目标 Label 作为补充路由手段。
- **[`tv_focus_runtime.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/core/tv_focus/tv_focus_runtime.dart)**：
  - **统一资格审查责任链**：在 `_candidatesForGroup`、`_candidatesForScope`、`_resolveAndRequestTarget` 中统一经 `_isTargetEligible` / `_isGroupEligible` 校验候选是否属于已注册 TV 组件、已启用、位于当前活动 Scope 且通过全部已挂载拦截器；
  - **非 TV 节点强门禁**：在 `_onPrimaryFocusChanged` 中拦截任何未注册的原生 `FocusNode` 获焦（仅白名单放行正在编辑中的 `EditableText`），在 Debug 下打印 `[TvFocusGate]` 告警并在下一帧自动拉回上一个合法 TV 节点；
  - **终态原地驻留锁**：`TvFocusTraversalPolicy.inDirection` 在 `TvFocusRuntime` 接管下始终返回 `true` 消费方向事件；无合格目标时焦点原地不动，彻底阻断退回 Flutter 默认 `ReadingOrderTraversalPolicy` 导致的焦点逃逸；
  - **修复声明式 Label 跨 Scope 误拒**：`_resolveAndRequestTarget` 兼容源节点所在 Scope 与当前活动 Scope，解决全屏播放控制浮层进度条上下跳焦偶发失效问题。
- **[`tv_focus_gate_and_chain_test.dart`](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/test/tv_focus_gate_and_chain_test.dart)**：新增回归测试覆盖非 TV 节点强门禁拉回、无目标原地驻留锁、资格审查拦截器过滤与 `TvFocusRedirect.toAny` 路由。

## 2. 验证结果

- 全量 `flutter test` 全部通过（含新增门禁与责任链测试）；若检测到已连接 TV 设备将同步安装 Release APK 验证。
