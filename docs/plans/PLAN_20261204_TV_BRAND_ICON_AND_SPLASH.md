---
name: tv-brand-icon-and-splash
description: 将应用图标替换为云视听小电视，并使用 flutter_native_splash 与 Flutter 2233 启动页组成全局初始化门控。
---

# PLAN_20261204_TV_BRAND_ICON_AND_SPLASH

## 修改原因

仅使用 Flutter Splash 会在 Dart 引擎启动前显示原生白屏；仅使用原生 Splash 又无法复现此前
2233 娘与底部字标的 Flutter 构图。因此采用双阶段启动：原生图标负责引擎加载窗口，
Flutter Splash 负责品牌展示与全局依赖初始化。

## 实施内容

1. 获取云视听小电视图标：粉色底、白色小电视与云朵。
2. 替换五档 Launcher Icon、Adaptive Icon 前景与 Android TV Banner。
3. 使用 `flutter_native_splash 2.4.8` 生成原生 Splash，只显示云视听小电视图标。
4. 恢复 Flutter 2233 娘与 `bilibili` 字标启动页，按电视尺寸收敛。
5. 将日志、焦点追踪、存储、HDR 与硬解能力探测移入 Flutter Splash 期间的初始化门控。
6. 初始化完成后注入 Riverpod 依赖并挂载首页；失败时显示 `TvErrorView` 重试。
7. 移除原先“原生 Splash 直接进入首页”的行为，保证 Flutter Splash 为第二启动阶段。

## 验证

1. Flutter Splash Widget 测试验证两张素材、电视尺寸上限与焦点隔离。
2. 完整测试验证首页、焦点、播放器和存储初始化无回归。
3. Debug/Release APK 构建并确认仍使用固定签名。
4. 完整 `flutter test` 159 项通过。
