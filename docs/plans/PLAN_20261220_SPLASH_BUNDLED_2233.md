---
name: splash-bundled-2233
description: 启动闪屏页固定使用内置 assets/brand/bilibili_splash_2233.png，移除远程闪屏预加载覆盖逻辑
---

# 启动闪屏页切换为内置 2233 插画

## 修改了什么

1. 更新 `lib/features/splash/presentation/widgets/tv_splash_page.dart`：
   - 固定渲染内置资源 `assets/brand/bilibili_splash_2233.png`（居中）与底部 `assets/brand/bilibili_wordmark.png`。
   - 移除 `preloadedSplash` 外部配置分支与远程文件覆盖逻辑，并补充对系统 `MediaQuery.disableAnimationsOf(context)` 的支持。
2. 更新 `lib/main.dart`：
   - 移除启动期读取远程闪屏缓存和进入主页后后台预拉取 `/x/v2/splash/brand/list` 的逻辑，直接渲染 `const TvSplashPage()`。
3. 清理 0 引用旧代码：
   - 删除 `lib/core/services/splash_preload_service.dart` 与 `test/splash_preload_service_test.dart`。
   - 清理 `lib/core/constants/api_constants.dart` 中的 `splashBrandList` 与 `lib/core/storage/storage_service.dart` 中的 `splashCacheJson` / `saveSplashCacheJson`。

## 为什么修改

原有启动页在设备已有 `/x/v2/splash/brand/list` 远程预加载缓存时会优先渲染远程下载图，导致本地新替换的 `assets/brand/bilibili_splash_2233.png` 无法生效。改为固定使用内置资源后，冷启动零延迟、无额外启动后网络请求，且视觉表现完全可控。

## 验证结果与遗留事项

- `flutter analyze`：通过（0 issues）。
- `flutter test`：通过（250 项全绿，含 `test/tv_splash_page_test.dart`）。
- `flutter build apk --debug`：构建通过。
- `flutter build apk --release`：构建通过（`build/app/outputs/flutter-apk/app-release.apk`，58.9MB）。
- 真机安装验证：已通过 ADB 覆盖安装至 `192.168.5.17:5555` 并冷启动拉起。
- 无遗留事项。
