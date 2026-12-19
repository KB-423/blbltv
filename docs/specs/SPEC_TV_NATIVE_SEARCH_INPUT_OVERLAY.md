# SPEC_TV_NATIVE_SEARCH_INPUT_OVERLAY

> [!NOTE]
> **状态：已由内联原生代理方案取代**。本 Spec 中的弹窗式 `TvNativeSearchInputDialog` 已被 `TvInlineNativeImeProxy.kt`（1×1 透明原生内联代理，见 `docs/plans/PLAN_20261206_INLINE_IME_HDR_TOPBAR_AND_RAIL_OK.md` 与 `docs/plans/PLAN_20261220_SEARCH_IME_WHITE_SCREEN_FIX.md`）取代。

## 1. 业务目标与触发按键

解决 Flutter TV 搜索页在小米电视搜狗 TV 输入法（`com.sohu.inputmethod.sogou.tv/.SogouIME`）等定制 IME 环境下无法通过 `FlutterView` 稳定唤起系统输入法的问题：

- 用户在搜索页聚焦搜索框并按 `OK / Enter` 时，通过 `TvImeGateway` 调起 Android 原生 `EditText` 承载的轻量输入对话框（`Dialog` + 原生 `EditText`，与已验证 100% 成功的 `ImeDiagnosticsActivity` 同源）。
- 原生 `EditText` 获得焦点后自动以 `SHOW_IMPLICIT` / `SHOW_FORCED` 唤起系统输入法（不调用已废弃的 `toggleSoftInput`）。
- 用户在原生输入法中完成输入并按搜索键（`IME_ACTION_SEARCH`）或点击「搜索」按钮确认时，隐藏系统输入法、关闭弹窗并将关键词回传 Flutter `TvSearchScreen`，自动填充搜索框并触发真实搜索请求。
- 用户按 `Back` 键取消时，隐藏系统输入法、关闭弹窗并返回取消结果，焦点回到 Flutter 搜索框，不修改原有搜索内容。

## 2. 严格作用域边界

- **边界归属**：Android 原生输入弹窗封装于 `android/app/src/main/kotlin/cloud/kitasaitamablues/bili_tv/TvNativeSearchInputDialog.kt`，通过现有 `cloud.kitasaitamablues.bili_tv/ime` MethodChannel 暴露 `openNativeSearchInput` 方法。
- **Dart 契约**：扩展 `TvImeGateway`（`lib/core/services/tv_ime_service.dart`）与唯一实现 `MethodChannelTvImeGateway`（`lib/native/method_channel_tv_ime_gateway.dart`），搜索页不得直接创建 `MethodChannel`。
- **界面文案**：原生输入弹窗仅呈现简洁产品化中文提示与按钮（「搜索视频、番剧或 UP 主」「搜索」「取消」），禁止出现任何调试或内部术语。

## 3. 交互与焦点契约

1. 搜索页搜索框按 `OK / Enter` -> 调用 `TvImeGateway.promptSearchInput(initialText: ...)`。
2. 原生弹窗打开 -> 原生 `EditText` 立即 `requestFocus()`、光标移至末尾并请求系统输入法。
3. 提交（`IME_ACTION_SEARCH` / 回车 / 确认按钮）-> 隐藏 IME、关闭弹窗、返回 `TvImeInputSubmitted(text)`；Flutter 更新 `_searchController` 并触发 `_submitSearch(text)`，焦点保持在搜索页可用控件上。
4. 取消（`Back` / 取消按钮）-> 隐藏 IME、关闭弹窗、返回 `TvImeInputCancelled()`；Flutter 保持原有文本并将焦点留在 `_searchInputFocusNode`。

## 4. 互斥、取消和清理机制

- 若已有原生输入弹窗打开，新请求直接忽略或先关闭旧弹窗，防止重复实例叠加。
- `Activity.onDestroy()` 或 `Dialog.onDismiss()` 时取消所有 `Handler` 延时回调并安全释放 IME，确保回调只完成一次（`result` 绝不重复回复）。

## 5. 验收与测试方法

1. 更新 `test/search_screen_test.dart`，覆盖原生输入提交、取消、不可用提示以及搜索框方向键退出行为；执行 `flutter test` 全部通过。
2. 执行 `flutter build apk --release`，安装到小米电视 `192.168.5.7:5555`，实测搜索页按 OK 顺利唤起搜狗 TV 输入法并可正常输入/取消/提交搜索。
