---
name: BRAND_FESTIVAL_SPLASH_PRELOAD
description: 更新闪屏页为最新 B 站官方 2233 插画与粉色 bilibili 字标，接入官方品牌/节日闪屏接口并实现后台本地磁盘预加载
---

# PLAN_20261220_BRAND_FESTIVAL_SPLASH_PRELOAD

## 1. 修改了什么

1. **更新内置默认闪屏资源为最新 B 站官方素材**：
   - 将 [bilibili_wordmark.png](../../assets/brand/bilibili_wordmark.png) 由旧版蓝色字标替换为 B 站官方粉色 `bilibili` 字标（来自官方 `logo_url`）。
   - 将 [bilibili_splash_2233.png](../../assets/brand/bilibili_splash_2233.png) 替换为 B 站最新官方 `2233 款式三` 高清插画（自动裁切多余白边以适配 16:9 TV 大屏）。
2. **接入 B 站官方品牌与节日闪屏接口及本地预加载**（[api_constants.dart](../../lib/core/constants/api_constants.dart)、[storage_service.dart](../../lib/core/storage/storage_service.dart)、[splash_preload_service.dart](../../lib/core/services/splash_preload_service.dart)）：
   - 接入官方签名接口 `https://app.bilibili.com/x/v2/splash/brand/list`（含 `preload` 活动时间窗与 `list` 品牌/节日闪屏池：元旦、妇女节、劳动节、周年庆、万圣节、圣诞节及 2233 系列）。
   - 实现 `SplashPreloadService`：
     - `selectActiveSplash` 按「服务端 `preload` 生效时间窗 > 当前节日匹配 > 最新 2233 半屏品牌闪屏」三级优先级选出当前闪屏；
     - `refreshAndPreload` 在后台静默下载图片与字标到本地目录 `<appDocDir>/bili_tv_splash/`，按 `pull_interval` 节流并自动清理旧缓存文件；
     - `loadValidCached` 在冷启动阶段同步校验磁盘文件与有效期，0ms 渲染无网络等待。
3. **升级闪屏页与启动预加载接入**（[tv_splash_page.dart](../../lib/features/splash/presentation/widgets/tv_splash_page.dart)、[main.dart](../../lib/main.dart)）：
   - `TvSplashPage` 同时支持半屏品牌模式（白底 + 2233 居中 + 底部粉色 `bilibili` 字标）与全屏节日模式（全屏节日插画 + 底部字标），本地缓存缺失或加载失败时无感回退至随包默认资源。
   - `main.dart` 在启动初始化时读取本地已预加载闪屏，并在进入 `BiliTvApp` 后后台异步触发 `refreshAndPreload()` 供下次冷启动展示。
4. **新增自动化测试**（[splash_preload_service_test.dart](../../test/splash_preload_service_test.dart)）：
   - 覆盖普通日 / 节日 / 服务端 `preload` 时间窗选图优先级、磁盘下载与 `pull_interval` 节流缓存、以及 `TvSplashPage` 默认渲染。

## 2. 为什么修改

将闪屏页升级为与最新版 B 站一致的粉色 `bilibili` 字标 + 最新 2233 视觉风格，并通过接入官方品牌/节日闪屏接口与本地磁盘预加载，实现节日自动换肤与冷启动零闪烁展示。

## 3. 验证结果与遗留事项

- `flutter analyze`：0 issues。
- `flutter test`：全量通过。
- `flutter build apk --release`：验证通过。
- 遗留事项：无。
