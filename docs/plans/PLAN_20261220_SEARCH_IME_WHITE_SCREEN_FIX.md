---
name: search-ime-white-screen-fix
description: 彻底消除搜索页唤起电视输入法时点击瞬间与软键盘弹出区域的白屏闪烁
---

# PLAN_20261220_SEARCH_IME_WHITE_SCREEN_FIX

## 1. 修改了什么

1. **禁止根 `Scaffold` 随软键盘压缩**（[tv_main_shell.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/main/presentation/screens/tv_main_shell.dart)）：
   - 为 `TvMainShell` 的根 `Scaffold` 显式设置 `resizeToAvoidBottomInset: false`，避免软键盘弹出时 `body`（含深色背景层）被向上压缩，导致底部软键盘区域露出透明窗口底板。
2. **Android 软键盘窗口模式改为 `adjustNothing|stateHidden`**（[AndroidManifest.xml](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/android/app/src/main/AndroidManifest.xml)）：
   - 将 `MainActivity` 的 `android:windowSoftInputMode` 由 `adjustResize` 改为 `adjustNothing|stateHidden`，避免唤起搜狗电视输入法时触发 `FlutterSurfaceView` 重尺寸/重建 BLAST 缓冲区。
3. **统一深色 Activity 窗口底色，消除 `#FFFFFF` 白底**（[colors.xml](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/android/app/src/main/res/values/colors.xml)、[values/styles.xml](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/android/app/src/main/res/values/styles.xml)、[values-v31/styles.xml](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/android/app/src/main/res/values-v31/styles.xml)、[values-night-v31/styles.xml](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/android/app/src/main/res/values-night-v31/styles.xml)、[MainActivity.kt](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/android/app/src/main/kotlin/cloud/kitasaitamablues/bili_tv/MainActivity.kt)）：
   - 将 `splash_background` 从 `#FFFFFF` 改为与 `TvDesignSystem.dark.canvas` 一致的 `#090907`；
   - `LaunchTheme` 与 `NormalTheme` 统一继承 `Theme.Black.NoTitleBar` 并使用 `@color/splash_background`；
   - 在 `MainActivity.onCreate` 中显式设置 `window.setBackgroundDrawable(ColorDrawable(0xFF090907.toInt()))`。
4. **预挂载隐形原生输入代理 `EditText`**（[TvInlineNativeImeProxy.kt](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/android/app/src/main/kotlin/cloud/kitasaitamablues/bili_tv/TvInlineNativeImeProxy.kt)、[MainActivity.kt](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/android/app/src/main/kotlin/cloud/kitasaitamablues/bili_tv/MainActivity.kt)）：
   - 在 `MainActivity.onPostCreate` 调用 `inlineImeProxy?.preAttach()` 预先挂载 1×1 透明 `EditText`，并将空闲态可见性由 `View.GONE` 改为 `View.INVISIBLE`，消除首次点击搜索框时 `contentRoot.addView` 与 `GONE <-> VISIBLE` 触发的整窗重排。
5. **回归测试**（[main_shell_layout_test.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/test/main_shell_layout_test.dart)）：
   - 新增断言验证 `TvMainShell` 根 `Scaffold.resizeToAvoidBottomInset == false`。

## 2. 为什么修改

`MainActivity` 为支持原生 Media3 `SurfaceView` 底层直通渲染采用了 `TransparencyMode.transparent`：
- 当 `AndroidManifest.xml` 使用 `adjustResize` 且根 `Scaffold` 默认 `resizeToAvoidBottomInset: true` 时，点击搜索框唤起搜狗电视输入法（占据底部 `y = 630..1080`）的瞬间：
  1. 首次 `contentRoot.addView(EditText)` 与 `adjustResize` 会触发 `FlutterSurfaceView` 尺寸重排；
  2. `Scaffold` 会将深色背景 `body` 压缩到上方 `0..630`，使底部 `630..1080` 变成完全透明；
  3. 底层 `MainActivity` 的 `android:windowBackground` 仍为 Flutter 默认模板的纯白 `#FFFFFF`，于是点击瞬间以及输入法弹出区域先露出纯白底板，直到输入法窗口绘制完成后才恢复。

## 3. 验证结果与遗留事项

- 单元测试：`flutter test` 全量 **224/224** 通过（含 `TvMainShell` 根 `Scaffold.resizeToAvoidBottomInset == false` 回归断言）。
- 静态分析：`flutter analyze` 修改文件 0 warning / 0 error。
- Release 构建：`flutter build apk --release` 成功生成 `build/app/outputs/flutter-apk/app-release.apk`（58.8MB）并安装至小米电视（`192.168.5.17:5555`）。
- 真机实测（搜索页点击搜索框唤起搜狗电视输入法）：
  - `dumpsys window windows` 确认 `MainActivity` 软键盘模式已生效为 `sim={state=hidden adjust=nothing}`；
  - 搜狗电视输入法正常弹出且背景保持深色画布无闪白。
- 遗留事项：无。
