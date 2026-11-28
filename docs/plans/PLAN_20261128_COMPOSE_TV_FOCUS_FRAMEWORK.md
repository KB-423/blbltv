---
name: compose-tv-focus-framework
description: 移除第三方 dpad 依赖，构建借鉴 Jetpack Compose for TV 的自研焦点与返回调度框架（core/tv_focus），实现命名焦点转移、焦点记忆体隔离与声明式返回栈。
---

# PLAN_20261128_COMPOSE_TV_FOCUS_FRAMEWORK

## 为什么修改
1. **第三方 `dpad` 依赖体验不佳**：`DpadRegion`/`DpadFocusable` 封装黑盒较多，跨区域焦点切换仍依赖各页面分散传递 `FocusNode` 与手写回调，维护成本高。
2. **多处嵌套 `PopScope(canPop: false)` 导致返回键死锁**：Shell 与子页面各自拦截返回键并叠加 `BackNavigationDebounce`，在边界条件下导致无法正常双击退出或出栈。
3. **需要统一的命名焦点转移能力**：借鉴 Android TV Jetpack Compose for TV 的 `FocusRequester`、`focusGroup()`、`focusRestorer()` 与 `BackHandler` 思路，实现可预测的命名寻焦与焦点栈回溯。

## 修改了什么
1. **移除 `dpad` 依赖**：从 `pubspec.yaml` 中移除 `dpad: ^3.1.1`，并清理全仓库 `lib/` 与 `test/` 中的 `package:dpad` 引用。
2. **新增 `lib/core/tv_focus/` 框架**：
   - `tv_focus_id.dart`：定义全应用命名焦点与区域枚举 `TvFocusId`（顶栏、分类导航、各业务内容区、播放器及浮层控件）。
   - `tv_focus_coordinator.dart`：提供 `TvFocusCoordinator`，支持 token 校验的节点/区域注册注销、`focusTo(TvFocusId)` 命名转移、`pushOrigin()`/`popOrigin()` 焦点来源栈回溯以及基于 `primaryFocus` 的 `isTopNavFocused` 实时判断。
   - `tv_focus_group.dart`：提供 `TvFocusGroup`，实现同组方向寻焦隔离（`stop`/`leave`/`wrap`）、`memoryKey` 跨重建焦点记忆恢复、`isEntry` 默认入口以及 `onExit` 命名出口。
   - `tv_focusable.dart`：提供 `TvFocusable`，统一处理 `select`/`enter`/`gameButtonA` 确定键、长按、方向键拦截与焦点缩放/描边动效。
   - `tv_focus_root.dart`：提供 `TvFocusRoot`，替代 `Dpad.wrap()`，负责根级快捷键映射（在 `EditableText` 获焦时让出编辑键）。
   - `tv_back_handler.dart`：提供 `TvBackRoot` + 声明式 `TvBackHandler(enabled, onBack)`，以 LIFO 栈统一调度返回事件；无启用处理器时自动将 `PopScope.canPop` 设为 `true`，彻底消除返回死锁。
3. **全量业务页面与测试迁移**：
   - 迁移首页、热门、频道、直播、番剧、搜索、个人中心、设置、播放器及所有浮层组件至 `core/tv_focus`。
   - 迁移全部既有 widget 测试，并新增 `test/tv_focus_framework_test.dart` 验证区域隔离、记忆恢复、命名焦点转移、来源栈与 `TvBackHandler` LIFO / `canPop` 释放行为。
   - 同步更新 `AGENTS.md` 中的 TV 交互架构规范与自检清单。
