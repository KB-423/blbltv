---
name: tv-focus-runtime-v2-alignment
description: 冻结并实现 Compose for TV 等价焦点运行时 v2：补齐 Scope、复合 Group、Requester 事务、模态捕获、稳定恢复、路由隔离与分层返回。
---

# PLAN_20261204_TV_FOCUS_RUNTIME_V2_ALIGNMENT

## 为什么修改

1. 现有 `core/tv_focus` 已具备命名请求、区域边界、焦点记忆与返回栈外观，但核心仍是 Flutter 原生遍历策略与全局注册表的组合，缺少真正的 Scope、复合 Group 和焦点事务语义。
2. 若直接开始替换业务页面，入场/出场规则、异步请求失败、模态捕获、跨路由隔离和恢复策略会在迁移过程中反复变化，容易产生新的焦点漂移与测试回归。
3. 需要在编码前先冻结“需要哪些功能、每个功能的预期表现、何种结果视为通过”，再以测试驱动方式替换核心运行时。

## 修改了什么

1. 新增 [`SPEC_TV_FOCUS_RUNTIME_V2_ALIGNMENT.md`](../specs/SPEC_TV_FOCUS_RUNTIME_V2_ALIGNMENT.md)，定义 SPEC-015：
   - Compose `FocusRequester`、`focusGroup`、`focusRestorer`、`focusProperties`、`FocusState` 与 `BackHandler` 的功能对齐矩阵。
   - Target、Requester、Transaction、Group、Scope、稳定 Key、模态捕获和失焦自愈的硬约束。
   - 方向解析顺序、Group 入场/出场、显式属性、空间寻焦、滚动寻焦与返回派发的预期表现。
   - 纯 Dart 焦点图、Flutter Widget、路由/模态与性能四组验收用例。
   - Gate 0 至 Gate 5 的实施准入门槛，以及 Phase A 至 Phase D 的交付边界。
2. 本次仅建立设计与验收基线，不修改 `lib/` 中的焦点实现，不迁移业务页面。
3. 后续实现必须以前置测试和本 Spec 为准则；若用户可见焦点行为需要调整，应先修订 Spec 而不是直接改实现。

## 实现结果

1. 新增焦点运行时基础设施：
   - `tv_focus_types.dart`：请求结果、重定向、进入/边缘策略、焦点事件与控制器协议。
   - `tv_focus_requester.dart`：局部 `FocusRequester` 语义与 definite result。
   - `tv_focus_scope.dart`：普通 Scope、模态 Scope、路由跟随 Scope 与重新激活恢复。
   - `tv_focus_runtime.dart`：逻辑 Scope/Group/Target 树、方向解析、请求事务、稳定 Key 记忆、恢复、滚动寻焦与返回所需活动域。
   - `tv_focus_geometry.dart`：无 Widget 依赖的空间寻焦与确定性候选选择。
2. 重写兼容层内部：
   - `TvFocusGroup` 改为复合候选，不再递归扁平收集全部后代。
   - `TvFocusable` 引入稳定节点生命周期、`enabled`、显式方向属性、局部 Requester、KeyUp 提交与长按互斥。
   - `TvFocusCoordinator` 改为活动 Scope 感知的 `TvFocusId` 兼容层。
   - `TvBackDispatcher` 改为按活动 Scope 链、Scope 深度和组件深度派发，移除全局防抖兜底。
3. 路由与页面接入：
   - Shell、点播播放器、番剧播放器、直播播放器改用 `TvRouteFocusScope`。
   - 播放器控制栏、画质面板、选集抽屉、首页控制浮层、推荐画质/设置弹层和用户退出确认框改用模态 Scope。
   - 推荐导轨预对齐滚动增加 generation 守卫，避免旧异步滚动覆盖退出纯享后的最终落焦位置。
4. 测试与验证：
   - 新增 `test/tv_focus_runtime_v2_test.dart`，覆盖 Requester、复合 Group、显式方向、禁用项、KeyUp、长按、模态捕获、Origin 恢复、路由隔离、Back Scope 隔离和等待挂载超时。
   - 完整 `flutter test` 通过，共 134 项。
   - `dart analyze lib test` 无编译错误；仅保留仓库既有弃用提示与旧未使用 import 警告。
   - Dart MCP 在线分析目标文件无错误。DTD 已连接，但当前没有正在运行的 Flutter App，因此本轮无法执行实际 hot reload，改由完整 Widget 测试验证。
5. 本轮明确未纳入：显式焦点顺序 F-17、完整语义焦点 F-18、可视化诊断面板 F-19、预测返回进度 F-20，以及真机遥控器终验。
