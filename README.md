# Bili TV

面向 Android TV、电视盒子与投影仪的第三方 Bilibili 大屏客户端，以纯遥控器 D-Pad 交互、10-foot 视觉层级与原生硬解播放为核心，用于个人技术学习与大屏端架构研究。

## 已实现功能

- **沉浸式推荐首页**：启动直入全屏推荐流，支持纯享播放、一键呼出控制与相关推荐无缝切流。
- **多频道大屏浏览**：覆盖热门、分区频道、影视/番剧多行横向内容流（Swimlanes）、直播与关注动态。
- **聚合搜索**：支持影视/番剧横向入口与普通视频网格在同一滚动视口内联动浏览，内置大屏输入体验。
- **个人中心与账号同步**：支持二维码扫码登录、观看历史（含普通视频与番剧/影视记录）、收藏夹与播放设置。
- **统一全屏播放体验**：支持多画质切换（含 4K/高码率）、倍速播放、纯享态长按 OK 2x 倍速、进度条连续长按加速快进/快退、选集/合集、CDN 线路切换与番剧/影视断点续播。
- **实时弹幕**：支持滚动/顶部/底部弹幕渲染，可按需开关并调节字号、速度与显示区域。

## 架构与核心设计理念

- **按视频类型统一封装播放器**：不按业务页面重复实现控制条，而是严格按视频类型抽象为三套高内聚整页播放器——普通投稿 `TvUgcPlayer`、番剧/影视 `TvPgcPlayer`、直播 `TvLivePlayer`。推荐、热门、搜索、历史、影视、直播等任意入口直接按类型拉起，保证交互语言与状态机完全一致。
- **大屏焦点与基础组件体系**：在 `lib/core/tv_focus` 与 `lib/core/tv_ui` 中对标 Jetpack Compose for TV 的交互范式，实现基于稳定业务 Key 的焦点记忆、Pivot 居中对齐懒加载容器（`TvLazyRow` / `TvLazyColumn` / `TvLazyVerticalGrid`）以及中央 LIFO 返回调度栈（`TvBackDispatcher`）。
- **原生 Media3 硬件解码协同**：视频渲染与解码交由 Android 原生 Media3 ExoPlayer（`TvMedia3PlayerManager`）承载，底层原生 `SurfaceView` 与上层透明 `FlutterView` 协同合成；单进程全局播放协调器保证任意时刻仅存在唯一活跃播放宿主，退出路由第 0 毫秒切断音频并回收解码资源（详见 [硬件解码与渲染对齐契约](docs/specs/SPEC_MEDIA3_DECODE_AND_RENDER_ALIGNMENT.md)）。
- **多源弹幕解析引擎**：在 `lib/core/danmaku` 中优先解析 `seg.so` Protobuf 分段弹幕并支持 `list.so` XML 自动降级，内置轨道防重叠、最大存活时间与暂停状态保护。

## 技术栈

- **跨端框架与状态管理**：Flutter 3 / Dart 3、Riverpod 3、GoRouter、Freezed
- **网络与本地存储**：Dio、CookieJar、SharedPreferences
- **原生播放与解码**：Android Kotlin、Media3 ExoPlayer、MediaCodec 硬件解码检测

## 目录结构

```text
.
├── android/          # Android 宿主、Media3 播放器管理、CDN 容灾与硬件解码能力探测
├── lib/
│   ├── core/         # 焦点引擎、TV 基础组件、弹幕引擎、播放协调器、网络与主题 Token
│   ├── features/     # 按业务域划分的页面与状态（home/popular/channel/bangumi/live/search/player/user 等）
│   ├── models/       # 领域与接口数据模型
│   └── router/       # 路由定义与页面导航
├── docs/             # 需求规格（specs）与实施记录（plans）
└── test/             # 单元测试与大屏遥控器焦点/交互 Widget 测试
```

## 本地构建与测试

环境要求：Flutter SDK（Dart ^3.14）、JDK 17、Android SDK。

```bash
# 1. 拉取依赖
flutter pub get

# 2. 运行单元与大屏交互测试
flutter test

# 3. 静态代码检查
flutter analyze

# 4. 构建 Debug / Release APK
flutter build apk --debug
flutter build apk --release
```

说明：Debug 与 Release 均使用固定签名配置（`android/keystore/bili_tv-release.jks` 与 `android/keystore/.password`），构建 APK 前需在本地自行准备。

## 免责声明

本项目仅用于个人技术学习、大屏 Android/Flutter 架构研究与开源技术交流，与哔哩哔哩（Bilibili）官方无任何关联。请勿将本项目用于任何商业运营、盈利活动或公开渠道分发。
