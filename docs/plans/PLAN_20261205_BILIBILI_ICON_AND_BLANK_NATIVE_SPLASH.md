---
name: bilibili-icon-and-blank-native-splash
description: 排查电视仍显示 Flutter 默认图标的原因，接入用户准备的 Bilibili Launcher 图标，并将原生启动页改为无图标的纯白背景。
---

# PLAN_20261205_BILIBILI_ICON_AND_BLANK_NATIVE_SPLASH

## 修改原因

电视端仍显示旧 Flutter 图标。真机核对后确认，官方 `com.xiaodianshi.tv.yst` 使用粉底小电视图标，
当前项目 `cloud.kitasaitamablues.bili_tv` 被电视 Launcher 持久缓存成 Flutter 图标。两者名称相同，
仅靠名称无法区分。当前项目应使用独立的 `assets/brand/bilibili_tv_icon.png` 字标图标，避免与官方应用混淆。
另外，原生启动页不再展示应用图标，只保留纯白背景。

## 实施内容

1. 将 `assets/brand/bilibili_tv_icon.png` 生成 mdpi、hdpi、xhdpi、xxhdpi、xxxhdpi 五档 Launcher Icon。
2. 补齐五档 Adaptive Icon 前景，避免 Android 8+ 只读取单一 `xxxhdpi` 前景时出现缩放和缓存不一致。
3. 自适应背景色调整为与 Bilibili 图标一致的高饱和粉色。
4. 移除 `flutter_native_splash` 配置中的启动图标，仅保留白色背景；新图标只作为 Launcher 图标，不重新放回原生启动页。
5. 所有旧版 Android `launch_background` 改为纯白。
6. Android 12+ 保留白色系统启动背景，并使用透明 drawable 覆盖系统默认应用图标。
7. 删除不再引用的旧 Splash 位图资源，避免后续打包误用。
8. 重新生成五档 Android TV Banner，使 home screen 的 `android:banner` 与新 Launcher Icon 使用同一素材。
9. 在 Application 与 Leanback Activity 上同时显式声明 `android:icon`、`android:roundIcon` 和 `android:banner`。
10. 将 build number 从 `1` 提升到 `3`，避开小米电视 Launcher 对相同版本包的图标缓存。
11. 更新 `SPEC_TV_BRAND_ICON_AND_SPLASH`，补充最终 APK 核验与电视 Launcher 缓存排障契约。

## 验证

1. 检查各密度 Launcher Icon 与 Adaptive Icon 前景尺寸和内容。
2. 构建 Release APK，使用 `aapt` 确认 Manifest 的 `android:icon` 仍指向 `@mipmap/ic_launcher`。
3. 使用 `aapt2 dump resources` 确认各密度图标与 Banner 均被打包，启动主题为白底透明图标。
4. 使用 `aapt dump badging` 确认 versionCode 已递增，Application 与 Leanback Activity 均指向新资源。
5. 如电视仍显示旧图标，卸载旧包后重新安装，并重启电视 Launcher 刷新缓存。

## 真机排查结论

在小米电视 `MiTV_MFFU0` 上安装 versionCode 2 后，桌面同时显示两个“云视听小电视”：

- `com.xiaodianshi.tv.yst`：官方独立应用，粉底小电视图标，versionCode 108900。
- `cloud.kitasaitamablues.bili_tv`：当前项目，重启 Launcher 前显示 Flutter 缓存图标，重启后刷新为新资源。

因此“桌面仍是旧图标”同时包含 Launcher 缓存和同名应用混淆两层原因。
最终当前项目使用 Bilibili 字标图标，并通过递增 versionCode 与重启 Launcher 完成刷新。
