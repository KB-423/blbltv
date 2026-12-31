# AGENTS.md - Bilibili TV Flutter 大屏客户端开发规范

> **项目定位**：面向 Android TV、电视盒子和投影仪的第三方 Bilibili 大屏客户端，以纯遥控器
> D-Pad 交互、10-foot UI 与原生硬件解码播放为核心。
>
> **合规边界**：项目仅用于个人技术学习、大屏 Android/Flutter 架构研究与开源技术交流，不得用于
> 商业运营、盈利活动或公开发布。
>
> **当前技术基线**：Flutter 3 / Dart 3（`^3.14`）+ Riverpod 3 + GoRouter + `material_ui`
> + Android 原生 Kotlin Media3 ExoPlayer（底层透明 `SurfaceView` 协同合成）。

## 1. 技术栈

| 维度 | 规范 |
| --- | --- |
| 语言 | Dart 3（严格空安全、`flutter_lints` 零告警）；Android 宿主层使用 Kotlin 2.x（JVM 17） |
| UI | Flutter + `material_ui` + 项目语义化 `TvDesignSystem` Tokens + `lib/core/tv_ui` |
| 焦点与返回 | `lib/core/tv_focus`（`TvFocusRuntime`、`TvFocusScope`、`TvFocusGroup`、`TvFocusable`、`TvModalOverlayRoute`、`TvBackDispatcher`） |
| 导航 | GoRouter（`lib/router/app_router.dart`、`route_paths.dart`）+ 全站统一 `TvMediaDispatcher` |
| 状态管理 | Riverpod 3（`Notifier` / `NotifierProvider`）+ Freezed 不可变状态模型 |
| 播放器 | Android 原生 Media3 ExoPlayer（`TvMedia3PlayerManager`）+ Dart 侧 `GlobalPlayerManager` 单进程唯一 Owner 协调 |
| 弹幕 | `lib/core/danmaku`（优先 `seg.so` Protobuf，自动降级 `list.so` XML） |
| 网络 | Dio + `PersistCookieJar` + `WbiSigner` + `ApiClient` |
| 持久化 | `SharedPreferences`（`StorageService`）+ CookieJar 文件持久化 |
| 构建 | Flutter Gradle Plugin + Kotlin DSL（`android/app/build.gradle.kts`） |

## 2. 目录结构

```text
.
├── android/                     # Android 宿主、MainActivity、TvMedia3PlayerManager、内联原生 IME 代理
│   └── keystore/                # 本机固定签名（bili_tv-release.jks / .password），严禁入库
├── lib/
│   ├── core/
│   │   ├── constants/           # API 端点与全局常量
│   │   ├── danmaku/             # 弹幕解析、设置与渲染覆盖层
│   │   ├── network/             # ApiClient、Cookie/Buvid/Wbi 拦截器与日志脱敏
│   │   ├── player/              # GlobalPlayerManager、TvPlayerBackend、PlaybackSession
│   │   ├── services/            # 硬件编解码/HDR 能力探测、焦点追踪、IME 与日志服务
│   │   ├── storage/             # SharedPreferences 封装
│   │   ├── theme/               # TvDesignSystem 语义化 Tokens 与主题
│   │   ├── tv_focus/            # 焦点运行时、强门禁、透明模态路由与中央返回栈
│   │   ├── tv_ui/               # 对标 Compose for TV 的懒加载容器与公共 TV 组件
│   │   └── utils/               # Wbi 签名、URL 解析、格式化、防抖与居中滚动工具
│   ├── features/                # 按业务域划分（home/popular/channel/bangumi/live/dynamics/search/player/user/settings/main）
│   ├── models/                  # 领域与接口数据模型
│   ├── native/                  # MethodChannel 原生桥接网关
│   ├── router/                  # GoRouter 路由表与路径构造
│   └── widgets/                 # 跨模块基础视图（TvImage、TvScaffold、TvVideoViewport、TvStatusView 等）
├── docs/
│   ├── plans/                   # 每次改动的实施记录（PLAN_YYYYMMDD_<TOPIC>.md）
│   └── specs/                   # 需求、交互、边界与验收契约（SPEC_<TOPIC>.md）
├── test/                        # 单元测试与大屏 D-Pad 焦点/交互 Widget 测试
├── pubspec.yaml
└── analysis_options.yaml
```

## 3. 分层与依赖方向

1. `core/` 与 `models/` 不得反向依赖具体业务页面 `features/*/presentation`。
2. 跨功能跳转播放统一经由 `TvMediaDispatcher` 按媒体类型（`ugc` / `pgc` / `live`）分发，禁止各页面自行拼装重复播放器 UI。
3. UGC 稿件伴随业务（详情、合集、相关推荐、UP 作品、点赞/投币/收藏/三连）统一下沉至 `ugcVideoCompanionProvider`；播放顺序统一由 `TvPlaybackQueueResolver`（`feedList` / `collection` / `singleRelated`）纯函数决策。
4. Widget 层默认保持轻量，禁止在 `build()` 中直接发起网络请求、复杂排序或直接修改底层播放器实例。

## 4. 状态与生命周期

1. 业务状态通过 Riverpod `Notifier` 管理，异步回调前必须检查 `_isDisposed` / `ref.mounted` / `mounted`。
2. 所有 `Timer`、`StreamSubscription`、`FocusNode`、`ScrollController`、`TvLazyListState` 必须在 `dispose` / `ref.onDispose` 中显式取消和释放。
3. 自动隐藏控制条、焦点悬停起播等计时器必须绑定页面活跃态与焦点；失焦、切页或呼出模态弹层时立即取消。
4. 前后台切换暂停与自动续播由原生 `MainActivity.onStop/onStart -> TvMedia3PlayerManager` 统一接管；Dart 侧在 `paused/hidden` 时仅负责落盘进度与上报心跳，禁止提前调用 `pause()` 破坏原生 `wasPlayingBeforeBackground` 状态。

## 5. TV 焦点契约

### 5.1 组件

1. 可聚焦与可点击控件统一使用 `TvFocusable` 或 `lib/core/tv_ui` 封装组件（如 `TvButton`、`TvOutlinedButton`、`TvChip` 等），提供稳定 `stableKey`。
2. 横向队列、纵向列表与网格优先使用 `TvLazyRow`、`TvLazyColumn`、`TvLazyVerticalGrid`，并配合 `TvFocusGroup` 与 `TvEdgeBehavior` 明确约束边缘行为。
3. 禁止使用裸 `InkWell` / `GestureDetector` 替代遥控器可聚焦按钮（全屏视频画布的触控辅助除外，且必须包裹在 `TvFocusable` 内）。

### 5.2 焦点记忆与强门禁

1. 焦点锚点使用稳定业务 key，禁止跨重建缓存临时 `BuildContext`。
2. `TvFocusRuntime` 启用强门禁（`enforceTvOnlyGate`），背景被遮挡的 `TvFocusScope` 节点不得抢夺活跃模态弹层焦点。
3. 播放器右侧设置栈、画质选择、转发扫码等浮层必须运行在独立透明路由 `TvModalOverlayRoute` 上，关闭后下一帧把焦点精确交还触发控件或明确宿主。
4. 顶栏 Down 必须同步进入当前内容入口；内容首项 Up 必须回到当前顶栏分类；页面路由变化后顶栏焦点必须重新落到当前选中分类。
5. 禁止因播放状态、选中状态或数据刷新动态替换已挂载的 `FocusNode`。
6. **已隐藏不回弹原则**：播放态中若视频栏/侧边导轨已因呼出悬浮控制层而被隐藏，则在隐藏悬浮控制层（如按 OK/返回/菜单收起控制）后必须保持纯享播放态，**严禁**重新把已隐藏的视频栏弹回；用户仅在纯享态主动按返回时才重新唤出视频栏。
7. **多行横向列表跨行焦点铁律**：嵌套在纵向容器中的横向 `TvLazyRow` / 卡片组必须保持组级焦点记忆与明确纵向边缘转移，防止横向移动数项后再按上/下失焦。

### 5.3 初始焦点

1. 横向 Tab 和按钮组默认落焦最左项（或当前选中项）。
2. 纵向列表和网格默认落焦首行首项。
3. 全屏播放器默认落焦视频画布。
4. 模态面板默认落焦**唯一**的当前生效项，无匹配项时才回退至第 0 项（严禁多个同级节点同时声明 `autofocus: true`）。

## 6. 返回调度

1. 全应用使用中央 `TvBackDispatcher` 与 `TvBackRoot` / `TvBackHandler`，按 LIFO 顺序消费返回键。
2. 透明模态路由 `TvModalOverlayRoute` 内置路由级按键屏障：方向/确认/媒体键不向底层泄漏，菜单键在路由内部关闭弹层，系统音量键透传系统。
3. 频道等平级分栏页面按返回直接回顶栏；没有处理器时释放系统默认返回，禁止全局永久消费 Back。

## 7. UI 与设计系统

1. 采用深色影院画布（`TvDesignSystem.dark.canvas = #090907`）、克制品牌色与清晰 10-foot 视觉层级。
2. 焦点状态必须提供明确的视觉区分（底色、描边或克制缩放）；普通卡片焦点缩放不超过 `1.04`，视频画布不做焦点缩放。
3. 颜色、圆角、安全边距与动效时长必须来自 `TvDesignSystem.of(context)` 与 `resolveTvMotion(context, ...)`，禁止在 `lib/features/` 中直接写硬编码十六进制颜色 `Color(0x...)`。
4. 浮层与状态切换优先使用 `TvAnimatedOverlaySwitcher`、`AnimatedSwitcher`、`AnimatedContainer`，并尊重系统减少动画设置（`MediaQuery.disableAnimationsOf`）。
5. 页面文案必须自然、简洁，符合成熟产品语气；禁止把 Spec 编号、架构术语或开发阶段信息渲染到 Release UI；调试工具入口必须限制在 `kDebugMode`。

## 8. 数据真实性

1. 生产代码严禁 Mock、Fake、硬编码视频链接或伪造 BVID/CID。
2. 互动操作（点赞、投币、收藏、一键三连等）必须调用真实服务端接口并校验返回结果，失败时回滚乐观 UI 状态，禁止仅修改本地内存假装成功。
3. 网络、解析、鉴权、限流和风控错误必须向上传播并在 UI 层通过 `TvErrorView` 展示且支持遥控器重试。
4. 测试 Fake 只允许存在于 `test/` 目录。

## 9. 网络与播放器

1. 请求统一通过 `ApiClient` 附带 `User-Agent`、`Referer`、持久化 Cookie、`buvid3` 与必要的 `WbiSigner` 签名。
2. 日志打印 URI 前必须经 `ApiClient.sanitizeUriForLog` 脱敏，Cookie、CSRF 与认证凭据严禁写入日志。
3. 播放器使用进程级单 `GlobalPlayerManager` + 原生 `TvMedia3PlayerManager`，任意时刻仅允许唯一业务 Owner；退出播放路由第 0 毫秒切断音频并解绑宿主。
4. 画质与 CDN 线路切换必须保留当前播放进度并持久化画质偏好。
5. 解码轨优选基于设备 `MediaCodec` 能力检测，默认优先 HEVC > AV1 > AVC；针对非 128 像素水平对齐或非 8 像素垂直对齐分辨率（`w % 128 != 0 || h % 8 != 0`）存在联发科硬解绿屏风险时，在同一清晰度档位内自动避开 HEVC 切 AVC/AV1。渲染层默认对标准 TV 分辨率及 HDR/杜比视界保持 `SurfaceView` 零拷贝直通，非标准 SDR 分辨率自动回退预挂载的 `TextureView`（非活跃态保持 `View.GONE`，模式切换时重建 `ExoPlayer`），并在 `updateSurfaceLayout()` 中结合 SAR 强制对齐偶数像素矩形（详见 `docs/specs/SPEC_MEDIA3_DECODE_AND_RENDER_ALIGNMENT.md`）。
6. 起播、每 15 秒周期和退出/暂停时上报观看心跳（PGC 传 `type: 4, epid, sid`）。

## 10. 测试与质量门

1. 纯逻辑（队列状态机、编解码优选、URL/Wbi 解析、模型反序列化）优先覆盖纯单元测试。
2. 遥控器焦点、模态路由拦截、返回栈、列表滚动使用真实 `KeyDownEvent`/`KeyUpEvent` 编写 Widget 交互测试。
3. 提交前必须通过：

```bash
flutter analyze
flutter test
flutter build apk --debug
flutter build apk --release
```

## 11. 真机与 Release

1. 检测到通过 `adb devices` 连接的 Android TV 真机时，调试与代码改动结束后必须构建并安装 **Release APK**（`build/app/outputs/flutter-apk/app-release.apk`）。
2. Debug 与 Release 均使用本机固定签名 `android/keystore/bili_tv-release.jks` 与 `android/keystore/.password`，严禁将 `.jks`、密码文件或明文密码提交入库。
3. Release 安装后至少验证首屏、顶栏焦点交接、本次改动路径与返回行为。

## 12. 需求、Spec 与 Plan

### 12.1 Spec

新增重要交互或业务需求应在 `docs/specs/` 编写 `SPEC_<TOPIC>.md`，明确业务目标、触发按键、作用域边界、焦点与返回契约及验收方法。

### 12.2 Plan

每次代码或文档修改必须在 `docs/plans/` 写入 `PLAN_YYYYMMDD_<TOPIC>.md`，包含：

1. YAML Frontmatter：`name`、`description`；
2. 修改了什么；
3. 为什么修改；
4. 验证结果和遗留事项。

### 12.3 代码质量

1. 禁止无理由 `!!` / `!`、裸 `dynamic` 和静默空 `catch (_) {}`（异常捕获必须明确类型或记录 `debugPrint`）。
2. 清理无用 import、死代码与 0 引用旧文件，确保 `flutter analyze` 保持 0 issues。
