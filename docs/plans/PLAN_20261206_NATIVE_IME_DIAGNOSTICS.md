---
name: native-ime-diagnostics-page
description: Adds an Android-native keyboard invocation diagnostics page and a settings entry routed through the existing Flutter IME capability boundary.
---

# 原生输入法诊断页

## 修改内容

1. 新增 Android Kotlin `ImeDiagnosticsActivity`，直接使用原生 `EditText` 与
   `InputMethodManager` 测试输入法唤起。
2. 页面提供标准 `SHOW_IMPLICIT`、强制 `SHOW_FORCED`、隐藏键盘和跳转系统输入法设置。
3. 页面显示真实 IME 可见性、输入连接、焦点、物理键盘状态、默认输入法和已启用输入法。
4. 扩展 `TvImeGateway` 与 MethodChannel，实现从 Flutter 设置页打开原生诊断页。
5. 在设置页新增“输入法诊断（原生页面）”入口，不直接依赖 MethodChannel。
6. 补充 Spec、Widget 测试与实现 Plan。

## 修改原因

1. 搜索页请求已经到达 Android 输入法服务，但电视输入法进程可能启动失败；需要原生页面区分
   “Flutter 输入链路问题”和“电视系统输入法问题”。
2. 原生 `EditText` 不经过 Flutter 文本输入插件、自研焦点运行时或全局遥控器按键拦截，适合作为
   最小复现环境。
3. 现有 `TvImeGateway` 已承担平台输入法边界，扩展同一个能力接口可避免页面直接创建
   `MethodChannel`。
4. 诊断页必须展示 IME 窗口的真实可见性，避免把请求已发送误判为键盘已显示。

## 验证记录

1. `search_screen_test.dart` 与 `settings_screen_test.dart` 共 7 项通过；完整 Flutter 测试套件
   197 项全部通过。
2. `flutter build apk --debug` 与 `flutter build apk --release` 均成功，Kotlin 页面、主题和
   Manifest 注册均参与编译。
3. 小米电视 `MiTV MFFU0` 真机验证：
   - 页面打开后标准 `SHOW_IMPLICIT` 请求返回 `false`，但约 1.5 秒后
     `WindowInsets.Type.ime()` 报告键盘可见；
   - 强制 `SHOW_FORCED` 请求返回 `true` 且键盘保持可见；
   - 当前默认输入法为 `com.sohu.inputmethod.sogou.tv/.SogouIME`；
   - “隐藏键盘”返回 `true` 后状态切换为“键盘未显示”。
4. 真机结论：电视系统搜狗输入法可以由原生 `EditText` 正常唤起和隐藏，问题不在电视输入法
   服务永久不可用。搜索页仍需进一步核对 Flutter 文本输入连接建立时机与原生请求窗口。
5. 现场测试使用的临时可导出配置已在完成后恢复为 `android:exported="false"`，最终 APK
   将重新构建。
6. Flutter Debug 会话已在电视上启动，Dart VM Service 热重载成功。
