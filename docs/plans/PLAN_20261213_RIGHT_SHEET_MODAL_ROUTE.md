---
name: 播放器右侧内容区与转发弹层独立透明子路由隔离
description: 抽离通用 TvModalOverlayRoute 透明模态路由并重构右侧选项栈（含 L1→L2 嵌套子 Navigator）及转发扫码弹窗，彻底隔离外部输入与焦点抢占
---

## 修改了什么

1. **新增通用透明模态路由组件** `lib/core/tv_focus/tv_modal_overlay_route.dart`（并在 `lib/core/tv_focus/tv_focus.dart` 导出）：
   - 继承 `PageRoute<T>`，设置 `opaque = false`、`maintainState = true`、`barrierDismissible = false`，不断流、不重建底层视频画面。
   - 路由入栈时底层页面 `ModalRoute.of(context)?.isCurrent` 自动变为 `false`，从根源阻断底层 `TvHomeScreen` / `TvPopularScreen` / `TvUgcPlayer` 等外部 `HardwareKeyboard` 监听。
   - 内置 `TvFocusScope(modal: true, capturesFocus: true)` + `TvBackRoot` + 路由级按键隔离屏障：
     - 方向键由当前 modal Scope 内的 `TvFocusTraversalPolicy` 原地锁死处理，绝不越界；
     - 菜单键（`contextMenu` / `keyF`）在路由内部直接消费并关闭弹层，不交给外部；
     - 返回键（`goBack` / `escape` / `browserBack`）由当前路由返回栈逐级处理；
     - 系统音量键透传给系统。
   - 通过 `routeActiveListenable` 在 `didPop` 时立即将路由 `TvFocusScope` 置为 `active: false`，避免退场动画期间阻塞下层返焦。
2. **重构右侧选项栈与扫码弹窗** `lib/features/player/presentation/ugc/tv_ugc_right_option_stack.dart`：
   - 新增 `TvUgcRightOptionStack.buildRoute(...)` 与 `TvUgcShareQrDialog.buildRoute(...)`。
   - 右侧选项栈内嵌独立子 `Navigator`，L1（画质/倍速/合集/详情/设置）与 L2（播放方式/弹幕设置/线路选择）均为真实子路由，各自持有独立 `TvFocusScope`、`TvLazyListState` 与入口 `FocusNode`，L2 覆盖时自动隐藏并失活 L1。
   - 通过 `ValueListenable<TvUgcPlayerData>` 实现路由内状态实时响应。
3. **接入播放器路由调度** `lib/features/player/presentation/ugc/tv_ugc_player.dart`：
   - `_openRightSheet` 与 `_openShareQr` 改为 `Navigator.of(context).push(route)`，移除内联 Stack 渲染；关闭或返回后统一在 `whenComplete` 中恢复控制浮层与触发按钮焦点。
4. **焦点运行时增强** `lib/core/tv_focus/tv_focus_runtime.dart`：
   - 非根 `TvFocusScope` 在 `parentScope == null` 时自动挂接到根 Scope，确保 `TvBackDispatcher` 链路完整。
   - `_focusScopeEntry` 优先恢复组内已记忆焦点，实现 L2 返回 L1 时精准回到原触发项（如「弹幕设置」）。
5. **新增专项自动化测试** `test/tv_modal_overlay_route_test.dart`：
   - 覆盖外部键盘隔离、边界方向键不外泄、L1→L2 入栈与逐级返焦、菜单键路由内关闭不触发外部监听、转发扫码弹窗路由隔离。

## 为什么修改

此前右侧内容区仅内联渲染在播放器 `Stack` 中，并非真正的 `ModalRoute`，导致：
- 底层页面的 `ModalRoute.isCurrent` 仍为 `true`，首页/热门/播放器外部 `HardwareKeyboard` 监听仍会抢占或干扰遥控器按键；
- L1 与 L2 共用局部状态与入口 `FocusNode`，切换或返回时易出现按键无响应与返焦错位。

迁入独立透明 `TvModalOverlayRoute` + 嵌套子 `Navigator` 后，输入与焦点完全封闭在当前模态路由 Scope 内，退出时逐级精准返焦。

## 验证结果与遗留事项

- `flutter test`：全量 215/215 用例通过（含新增 `test/tv_modal_overlay_route_test.dart`）。
- Release APK 编译安装至真机 `192.168.5.17:5555` 并完成实机验证（右侧设置 L1→L2 导航、边界方向键不外泄、返回逐级返焦、菜单键内部一键关闭）。
- 遗留事项：无。
