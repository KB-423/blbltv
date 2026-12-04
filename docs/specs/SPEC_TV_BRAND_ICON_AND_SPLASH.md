# SPEC-019: 云视听小电视图标与双阶段冷启动页

> **文档标识**：`SPEC-019-TV-BRAND-ICON-AND-SPLASH`
> **状态**：已实现并通过自动化测试与 Android APK 构建验证
> **目标模块**：Android Launcher Icon、Android TV Banner、flutter_native_splash、Flutter 启动页、全局初始化门控
> **素材来源**：云视听小电视应用详情页图标、萌娘共享 2233 loading 素材、公开官方来源 bilibili 字标
> **来源地址**：`https://app.shafa.com/apk/yunshitingxiaodianshi.html`、`https://commons.moegirl.org.cn/index.php?title=File:2233_loading.png&oldid=2329294`、`https://asvg.app/icons/bilibili`
> **使用边界**：仅用于本项目个人技术学习与大屏跨端研究，不用于商业运营或公开分发

---

## 1. 业务目标

1. 应用图标替换为“云视听小电视”图标：粉色底、白色闭眼小电视与右下角云朵。
2. Android 原生 Splash 仅展示该图标，负责覆盖 Dart 引擎加载阶段。
3. Dart 首帧可绘制后切换到 Flutter Splash：中部 2233 娘，底部独立 `bilibili` 字标。
4. Flutter Splash 展示期间完成日志、焦点追踪、存储、HDR 与硬件解码能力初始化。
5. 全局初始化完成后再进入首页；初始化失败显示标准错误页和遥控器重试入口。

## 2. 启动状态机

| 阶段 | 画面 | 完成条件 | 后续动作 |
| :--- | :--- | :--- | :--- |
| Native Splash | 白底 + 云视听小电视图标 | Dart 首帧可绘制 | 自动移除 |
| Flutter Splash | 白底 + 2233 娘 + `bilibili` 字标 | 最短 1.2 秒且全局初始化完成 | 进入首页 |
| App | `MaterialApp.router` 首页 | 依赖 ProviderScope 已注入 | 正常焦点与路由 |
| Error | 标准错误页 | 任一全局初始化抛出异常 | 用户按 OK 重试 |

## 3. 视觉与焦点契约

1. 原生 Splash 不使用全屏 2233 背景，只显示云视听小电视图标。
2. Flutter Splash 使用纯白背景；2233 娘居中，底部字标固定留白。
3. 1920 宽度下 2233 娘约 518px，底部字标约 144px；4K 最大不超过 600px / 160px。
4. Flutter Splash 不进入焦点树，不抢遥控器焦点。
5. 初始化失败页使用 `TvFocusRoot + TvErrorView`，重试按钮获得焦点。

## 4. 生命周期与清理

1. `main()` 先挂载 `FlutterNativeSplash.preserve`，再运行 Flutter 启动门控。
2. Flutter Splash 首帧绘制后，由全局初始化 Future 接管。
3. 初始化完成、最短展示时间结束且页面仍挂载时才切换首页。
4. 重试时清理旧错误状态，不重复并发执行初始化。
5. Timer/延迟和异步初始化必须在 unmount 后停止更新 UI。

## 5. 平台与资源

- Launcher Icon：`assets/brand/yunshiting_tv_icon.png`，mdpi 至 xxxhdpi 与 Adaptive Icon。
- Android TV Banner：使用云视听小电视图标重新生成全部密度资源。
- 原生 Splash：`flutter_native_splash 2.4.8`，旧版 Android 为白底居中图标，Android 12+ 为系统 Splash 图标。
- Flutter 2233 素材：`assets/brand/bilibili_splash_2233.png`。
- Flutter 字标素材：`assets/brand/bilibili_wordmark.png`。

## 6. 验收

- [x] 应用图标已替换为云视听小电视图标。
- [x] 原生 Splash 只显示云视听小电视图标。
- [x] Dart 首帧显示 Flutter 2233 娘启动页。
- [x] 全局初始化完成前不进入首页。
- [x] 初始化失败可遥控器重试。
- [x] Flutter Splash 不进入焦点树。
- [x] 自动化测试和 Android APK 构建通过。
- [x] 完整测试 159 项通过，Debug/Release APK 使用固定签名构建成功。
