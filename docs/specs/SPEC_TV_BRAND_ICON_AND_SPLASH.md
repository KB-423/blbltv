# SPEC-019: Bilibili Launcher 图标与白底冷启动页

> **文档标识**：`SPEC-019-TV-BRAND-ICON-AND-SPLASH`
> **状态**：已实现并通过自动化测试与 Android APK 构建验证
> **目标模块**：Android Launcher Icon、Android TV Banner、flutter_native_splash、Flutter 启动页、全局初始化门控
> **素材来源**：用户准备的 Bilibili Launcher 图标、萌娘共享 2233 loading 素材、公开官方来源 bilibili 字标
> **来源地址**：`assets/brand/bilibili_tv_icon.png`、`https://commons.moegirl.org.cn/index.php?title=File:2233_loading.png&oldid=2329294`、`https://asvg.app/icons/bilibili`
> **使用边界**：仅用于本项目个人技术学习与大屏跨端研究，不用于商业运营或公开分发

---

## 1. 业务目标

1. Launcher 图标使用用户准备的 Bilibili 字标图标，不再使用 Flutter 模板图标，也不复用官方“云视听小电视”的粉底小电视图标。
2. Android 原生启动窗口只显示白色背景，不显示应用图标或品牌图形，负责覆盖 Dart 引擎加载阶段。
3. Dart 首帧可绘制后切换到 Flutter Splash：中部 2233 娘，底部独立 `bilibili` 字标。
4. Flutter Splash 展示期间完成日志、焦点追踪、存储、HDR 与硬件解码能力初始化。
5. 全局初始化完成后再进入首页；初始化失败显示标准错误页和遥控器重试入口。

## 2. 启动状态机

| 阶段 | 画面 | 完成条件 | 后续动作 |
| :--- | :--- | :--- | :--- |
| Native Splash | 纯白背景 | Dart 首帧可绘制 | 自动移除 |
| Flutter Splash | 白底 + 2233 娘 + `bilibili` 字标 | 最短 1.2 秒且全局初始化完成 | 进入首页 |
| App | `MaterialApp.router` 首页 | 依赖 ProviderScope 已注入 | 正常焦点与路由 |
| Error | 标准错误页 | 任一全局初始化抛出异常 | 用户按 OK 重试 |

## 3. 视觉与焦点契约

1. 原生 Splash 不显示图标、品牌图形或 2233 背景，只显示纯白背景。
2. Flutter Splash 使用纯白背景；2233 娘居中，底部字标固定留白。
3. 1920 宽度下 2233 娘约 518px，底部字标约 144px；4K 最大不超过 600px / 160px。
4. Flutter Splash 不进入焦点树，不抢遥控器焦点。
5. 初始化失败页使用 `TvFocusRoot + TvErrorView`，重试按钮获得焦点。

## 4. 生命周期与清理

1. `main()` 先挂载 `FlutterNativeSplash.preserve`，确保白色原生窗口延续到 Dart 首帧。
2. Flutter Splash 首帧绘制后，由全局初始化 Future 接管。
3. 初始化完成、最短展示时间结束且页面仍挂载时才切换首页。
4. 重试时清理旧错误状态，不重复并发执行初始化。
5. Timer/延迟和异步初始化必须在 unmount 后停止更新 UI。

## 5. 平台与资源

- Launcher Icon：`assets/brand/bilibili_tv_icon.png`，生成 mdpi 至 xxxhdpi 普通图标与全部密度 Adaptive Icon 前景。
- Android TV Banner：与 Launcher Icon 使用同一新图标素材，覆盖 `android:banner` 的桌面展示路径。
- Android 12+ 系统启动屏强制加载应用图标；`windowSplashScreenAnimatedIcon` 使用透明 drawable 覆盖，保证视觉上只有白色背景。
- 原生 Splash：`flutter_native_splash 2.4.8` 仅保留白色背景配置，不配置启动图。
- Flutter 2233 素材：`assets/brand/bilibili_splash_2233.png`。
- Flutter 字标素材：`assets/brand/bilibili_wordmark.png`。

## 6. 验收

- [x] Manifest 的 `android:icon` 指向 `@mipmap/ic_launcher`。
- [x] 五档 Launcher Icon 与五档 Adaptive Icon 前景均来自同一 Bilibili 素材。
- [x] Application 与 Leanback Activity 均显式声明同一图标和 Banner。
- [x] 五档 TV Banner 左侧图标与 Launcher Icon 使用同一素材。
- [x] 原生启动窗口在浅色、深色、Android 12+ 下均为纯白背景且无图标。
- [x] Dart 首帧显示 Flutter 2233 娘启动页。
- [x] 全局初始化完成前不进入首页。
- [x] 初始化失败可遥控器重试。
- [x] Flutter Splash 不进入焦点树。
- [x] 构建 APK 后通过 `aapt` 检查图标投递链与最终资源。

## 7. 电视图标排障契约

1. 电视显示 Flutter 默认图标不能只改资源文件判定为完成，必须检查最终 APK。
2. APK 内 Manifest、`mipmap/ic_launcher`、各密度前景与资源哈希必须与新素材一致。
3. 修复同名应用混淆前必须先确认实际包名。小米电视实测中：
   - `com.xiaodianshi.tv.yst` 是官方独立安装的“云视听小电视”应用，使用粉底小电视图标；
   - `cloud.kitasaitamablues.bili_tv` 是当前项目，使用 Bilibili 字标图标。
   卸载或重装当前项目不会改变前者，电视桌面同时出现两个同名图标属于预期现象。
4. 若最终 APK 已包含新图标且已排除同名应用，再按“旧安装包或 Launcher 图标缓存”处理：
   - 覆盖安装同一 `applicationId` 并确认构建时间；
   - 卸载旧包后重新安装；
   - 部分电视 Launcher 仍需重启或断电重连以刷新图标缓存。
5. Android TV 桌面可能读取 `android:banner` 而不是 `android:icon`；两者必须同时更新，且 Activity 应显式继承同一资源。
6. 相同 `versionCode` 的覆盖安装可能继续命中部分 OEM Launcher 缓存，因此图标/banner 变更时必须递增 build number。
7. 不允许通过修改应用名称或制造临时包名绕过缓存；若需要区分同名应用，应由用户决定改名或卸载独立旧应用。
