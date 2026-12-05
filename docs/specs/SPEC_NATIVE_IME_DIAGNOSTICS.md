---
name: native-ime-diagnostics
description: Defines the standalone Android-native IME diagnostics page used to isolate TV system keyboard failures from Flutter text input and focus handling.
---

# Android 原生输入法诊断页契约

## 1. 业务目标与触发入口

搜索框无法唤起输入法时，需要排除 Flutter 文本输入连接、焦点树和遥控器按键处理的影响，
直接验证电视系统输入法服务是否能被原生 Android 页面唤起。

触发规则：

1. 设置页提供“输入法诊断（原生页面）”入口，按遥控器 OK / Select / Enter 打开。
2. 入口只能通过 `TvImeGateway` 能力边界启动原生页面，Flutter 页面不得直接创建
   `MethodChannel` 或持有 Android `Intent`。
3. 原生页进入后默认落焦输入框，并自动发起一次标准 `SHOW_IMPLICIT` 唤起请求。

## 2. 严格作用域边界

原生诊断页只用于输入法能力检测，不参与搜索业务，不读取、生成或提交搜索内容。

1. 页面是独立 Android `Activity`，不得嵌入 Flutter 焦点运行时。
2. 输入内容只存在于当前原生页面生命周期内，退出页面即丢弃。
3. 页面必须为非导出 Activity，仅允许应用进程内部启动。
4. 启动失败必须返回稳定失败结果，不得静默吞掉。

## 3. 交互与诊断契约

1. “标准唤起”：调用 `InputMethodManager.showSoftInput`，标志为
   `SHOW_IMPLICIT`，用于验证普通 Android 输入框行为。
2. “强制唤起”：调用 `showSoftInput(..., SHOW_FORCED)`，用于验证电视系统把应用识别为
   连接物理键盘时的 `SHOW_FORCED` 路径。
3. “隐藏键盘”：调用 `hideSoftInputFromWindow`，用于观察输入法窗口能否正常退出。
4. “系统输入法设置”：尝试打开 `Settings.ACTION_INPUT_METHOD_SETTINGS`；设备无对应设置页时
   必须保持诊断页可见并显示失败状态。
5. 页面实时展示以下信息：
   - 当前请求类型；
   - IME 窗口是否真实可见；
   - 输入框是否获得焦点；
   - 是否建立输入连接；
   - 系统是否报告物理键盘；
   - 默认输入法标识、已启用输入法数量与名称。

## 4. 成功判定与清理机制

1. 只有 Android 报告 IME Insets 可见，或旧系统可视窗口缩小达到合理阈值时，才允许显示
   “键盘可见”。
2. `showSoftInput` 返回值、输入框获得焦点或存在输入连接都不等价于 IME 可见。
3. 页面退出时取消所有延时状态刷新任务，并请求隐藏输入法。
4. 返回设置页后不得保留原生页面对象、输入内容或延时回调。

## 5. 验收

1. Flutter Widget 测试使用 Fake `TvImeGateway`，断言设置页入口只调用一次
   `openDiagnostics()`，并覆盖失败提示。
2. Android Debug/Release 构建必须成功，Kotlin 原生页面参与编译。
3. 真机测试按以下顺序记录：
   - 原生页标准唤起是否可见；
   - 强制唤起是否可见；
   - 搜索页唤起是否可见；
   - 原生页失败而搜索页成功，优先排查 Flutter 输入连接；
   - 两页均失败但默认输入法已启用，优先排查电视系统输入法进程。
