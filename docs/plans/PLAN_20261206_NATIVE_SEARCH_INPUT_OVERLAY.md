---
name: Native EditText Search Input Overlay Plan
description: Implemented Option B using an Android-native EditText search dialog bridged through TvImeGateway so Sogou TV IME and other Android TV IMEs reliably appear and submit queries into the Flutter search screen.
---

# Flutter 搜索页原生 EditText 输入弹窗（方案 B）实施记录

## 1. 修改了什么

1. **规范文档**：
   - 新增 [SPEC_TV_NATIVE_SEARCH_INPUT_OVERLAY.md](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/docs/specs/SPEC_TV_NATIVE_SEARCH_INPUT_OVERLAY.md)。
2. **Android 原生输入弹窗（`android/`）**：
   - 新增 [TvNativeSearchInputDialog.kt](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/android/app/src/main/kotlin/cloud/kitasaitamablues/bili_tv/TvNativeSearchInputDialog.kt)：使用原生 `Dialog` + 真实 Android `EditText`（`IME_ACTION_SEARCH`）承接搜索输入与系统输入法唤起（`SHOW_IMPLICIT` + `SHOW_FORCED` 回退，移除废弃 `toggleSoftInput`），支持确定搜索与返回取消，并在 `onDismiss`/`onDestroy` 时释放 IME 与延时回调。
   - 更新 [MainActivity.kt](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/android/app/src/main/kotlin/cloud/kitasaitamablues/bili_tv/MainActivity.kt)：在 `cloud.kitasaitamablues.bili_tv/ime` 通道新增 `openNativeSearchInput` 方法并在 `onDestroy` 安全清理活跃弹窗。
3. **Flutter 能力边界与搜索页（`lib/`）**：
   - 扩展 [tv_ime_service.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/core/services/tv_ime_service.dart) 与 [method_channel_tv_ime_gateway.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/native/method_channel_tv_ime_gateway.dart)，新增 `TvSearchInputResult`（`Submitted` / `Cancelled` / `Unavailable`）与 `promptSearchInput`。
   - 更新 [tv_search_screen.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/search/presentation/screens/tv_search_screen.dart)：搜索框按 OK 时调用 `promptSearchInput` 调起原生输入弹窗，提交后回填关键词并触发真实搜索；将 Flutter 侧 `TextField` 设为 `readOnly: true` 避免 `FlutterView` 代理输入连接与原生弹窗竞争。
4. **测试更新（`test/`）**：
   - 更新 [search_screen_test.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/test/search_screen_test.dart) 与 [settings_screen_test.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/test/settings_screen_test.dart)，覆盖原生输入提交、取消、不可用提示与方向键焦点流转。

## 2. 为什么修改

小米电视 `MiTV MFFU0` 默认输入法（`com.sohu.inputmethod.sogou.tv/.SogouIME`）对标准 Android `EditText` 兼容性稳定，但对 `FlutterView` 代理 `InputConnection` + `toggleSoftInput` 存在冷启动被误关或连接不激活的问题。通过方案 B 使用原生 `EditText` 对话框与已验证可行的 `ImeDiagnosticsActivity` 同源链路彻底解决。

## 3. 验证结果和遗留事项

- **Flutter 测试**：`flutter test` 全部 **197 项通过**（含 `search_screen_test.dart` 与 `settings_screen_test.dart`）。
- **Release 构建**：`flutter build apk --release` 成功产出 `build/app/outputs/flutter-apk/app-release.apk`（57.9MB）。
- **小米电视真机验证（`192.168.5.7:5555`）**：
  - 安装 Release APK 后进入搜索页并按确认键，原生深色玻璃输入弹窗顺利弹出，**搜狗 TV 输入法完整显示**（含语音输入、跨屏输入二维码与 `搜索` 动作键）。
  - 实测输入 `gta6` 并回车提交，系统输入法自动收起、弹窗关闭，Flutter 搜索页立即回填关键词并加载出真实搜索结果列表。
