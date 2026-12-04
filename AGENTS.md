# AGENTS.md - Bili for TV 开发与架构规范

> **适用对象**：所有在此仓库中进行代码编写、架构设计、重构与排错的 AI 编码智能体（AI Agents）及开发者。
> **项目定位**：基于 Flutter 的第三方大屏客户端（Android TV / 电视盒子 / 投影仪），以遥控器交互与 10-foot UI 为核心体验。
> **技术合规与边界**：本项目纯粹用于个人技术学习、跨端大屏架构研究与开源技术交流，**严禁用于任何商业运营、盈利活动或公开发布**。

---

## 1. 核心技术栈与架构准则

| 维度 | 选型与版本 | 职责与规范 |
| :--- | :--- | :--- |
| **语言与框架** | Flutter (Dart 3.x) | 充分运用 Dart 3 模式匹配、Records、Sealed Classes 与严格空安全。 |
| **状态管理** | `flutter_riverpod: ^3.4.3` | **严禁引入 GetX**。所有业务状态统一采用 `AsyncNotifier` / `Notifier` / `Provider`，业务与 UI 严格解耦。 |
| **路由导航** | `go_router: ^18.1.2` | 声明式路由管理。使用 `ShellRoute` 承载 TV 左侧导轨，全屏播放器使用独立 Root 路由（暴露 `rootNavigatorKey`）。 |
| **数据建模** | `freezed: ^4.0.3` + `json_serializable` | 不可变数据模型，自动实现 `copyWith`、`fromJson`/`toJson` 与深层对比。 |
| **网络层** | `dio: ^5.11.1` + `cookie_jar: ^4.0.9` | 统一会话管理、Cookie 持久化、Wbi 请求签名拦截器、Buvid 设备标识、防盗链 Referer 注入。 |
| **持久化** | `shared_preferences: ^2.5.6` | 轻量化本地偏好与会话存储，通过 Riverpod 统一注入。 |
| **代码生成** | `build_runner: ^2.17.1` | 自动生成 `.freezed.dart` 与 `.g.dart`。 |
| **TV 交互** | `core/tv_focus` (自研 Compose for TV 架构) | **统一使用自研 `core/tv_focus` 框架**（`TvFocusRuntime`、`TvFocusScope`、`TvFocusGroup`、`TvFocusTarget/TvFocusable`、`TvFocusRequester`、`TvFocusCoordinator`、`TvBackRoot`、`TvBackHandler`），**严禁引入第三方 `dpad` 或手写分散 `PopScope`**。 |
| **TV UI 能力层** | `core/tv_ui` (Compose Foundation / TV Material 对齐) | Foundation 与 TV Material 组件统一经 `TvFocusable` 接入自研焦点运行时；新页面优先复用 `TvClickable/TvLazyColumn/TvSurface/TvButton/TvCard/TvTabRow/TvCarousel`，不得重新手写同类基础能力。 |
| **数据源与真实性** | 真实 API，**严格零 Mock** | **生产代码严禁使用或写入任何 Mock 数据 / 假数据 / 兜底假链接**。网络或接口异常一律向上抛出并走 UI 错误重试。 |

---

## 2. 遥控器与大屏焦点核心准则 (`core/tv_focus` - Compose for TV 架构)

项目已彻底移除第三方 `dpad` 库，采用对标 Jetpack Compose for TV 的自研焦点与返回调度框架 `lib/core/tv_focus/tv_focus.dart`，**所有 TV 交互必须严格遵守以下规范，严禁自行手写裸 Focus/InkWell 或分散 `PopScope` 轮子**：

### 2.1 根组件挂载与层级
在 `MaterialApp.router` 或 `MaterialApp` 中通过 `builder` 挂载 `TvFocusRoot.wrap()`。若挂载全局调试遥控器，**必须将调试遥控器作为 `TvFocusRoot` 的直接子组件**：

```dart
MaterialApp.router(
  routerConfig: router,
  builder: TvFocusRoot.wrap(
    childBuilder: (context, child) =>
        TvDebugRemoteOverlay(child: child ?? const SizedBox.shrink()),
  ),
)
```

### 2.2 可聚焦组件、区域管理与命名焦点转移 (`TvFocusGroup` / `TvFocusable` / `TvFocusCoordinator`)
所有需要被遥控器落焦与点击的组件，**一律使用 `TvFocusable` 包裹**；每个独立的内容模块与结构区块，**必须使用 `TvFocusGroup` 包裹**：

```dart
import 'package:bili_tv/core/tv_focus/tv_focus.dart';

TvFocusGroup(
  id: TvFocusId.regionHomeRail,
  memoryKey: 'region.home.rail',        // 区域切出切回时保持焦点记忆
  enter: TvEnterBehavior.restore,
  horizontalEdge: TvEdgeBehavior.stop,   // 阻止左右意外逃逸跨界
  verticalEdge: TvEdgeBehavior.leave,
  onExit: (dir) => dir == TraversalDirection.up ? TvFocusId.navRecommend : null,
  child: TvFocusable(
    id: TvFocusId.playerCanvas,          // 可选：命名锚点，支持 TvFocusCoordinator.instance.focusTo(...)
    autofocus: true,
    isEntry: true,                       // 区域无历史记忆时的默认首焦入口
    onSelect: () => context.push('/player/BVxxxx'),
    child: VideoCard(video),
  ),
)
```

- **命名焦点转移**：局部 Target/Group 优先使用 `TvFocusRequester.requestFocus(...)`；仅导航栏、页面区域等全局公开锚点使用 `TvFocusCoordinator.instance.focusTo(TvFocusId.xxx)`。禁止各页面私有 `FocusNode` 满天飞、硬编码回调或跨路由直接抢占隐藏节点。
- **按键响应**：确定事件使用 `onSelect`，长按（如呼出菜单）使用 `onLongSelect`。

### 2.3 区域隔离与声明式返回栈 (`TvBackRoot` + `TvBackHandler`)
* **区域隔离**：各独立内容区必须使用 `TvFocusGroup` 隔离，通过 `horizontalEdge: TvEdgeBehavior.stop` / `verticalEdge: TvEdgeBehavior.leave` 杜绝斜向串焦。
* **声明式返回栈（严禁到处 `PopScope`）**：全应用仅在 `TvMainShell` 与独立路由根挂载单一 `TvBackRoot`；各业务浮层/纯享态只需声明 `TvBackHandler(enabled: ..., onBack: ...)`。当所有 `TvBackHandler` 均为 `enabled: false` 时，`TvBackRoot` 自动将 `PopScope.canPop` 释放为 `true`，确保系统返回键可原生出栈或退出应用，彻底根治嵌套 `PopScope(canPop: false)` 导致的死锁。

### 2.4 初始焦点默认定向准则 (Default Initial Focus Traversal)
为了保证大屏开屏、切屏与弹窗时遥控器落点的确定性与一致性：
1. **水平方向默认最左侧为初始落焦点**：所有横向排布的 Tab 栏、工具按钮组、横向筛选列表，默认将第 0 项（最左）设为默认或首项进入焦点；
2. **垂直方向默认最顶部为初始落焦点**：所有纵向列表、多列卡片网格、设置页列表，默认将第 0 行/首项卡片作为默认进入焦点；
3. **播放器页面以视频画面本身为初始焦点**：全屏播放器进入时，必须默认将第一焦点锚定在全屏视频画面容器（`_videoFocusNode`），用户按确定键或方向键时才唤起浮层控制栏并进行焦点交接；退出控制栏时立即自愈抓回视频画面；
4. **弹窗与浮层同理**：画质面板、选集抽屉等进入时，默认落焦在当前正在生效的选项（或第 0 项），收起时严密回交原宿主节点。

### 2.5 动态浮层销毁与焦点自愈机制 (Focus Self-Healing)
* **根因**：TV 场景下当弹出浮层（如播放器控制栏、画质选择面板）自动超时隐藏或卸载（unmount）时，原本处于浮层内部的焦点会被 Flutter 系统直接释放为 `null`，导致页面无法再接收任何按键事件（如返回键失效、快进快退失效）。
* **规范**：
  1. 页面全屏根容器必须持有一个专属且固定的 `FocusNode`（如 `_playerFocusNode`）；
  2. 使用 Riverpod 的 `ref.listen` 监听浮层关闭状态，在关闭发生后的下一帧通过 `WidgetsBinding.instance.addPostFrameCallback` 立即抓回焦点：
     ```dart
     ref.listen(playerProvider(bvid).select((s) => s.showControls), (prev, show) {
       if (prev == true && !show) {
         WidgetsBinding.instance.addPostFrameCallback((_) {
           if (mounted) _playerFocusNode.requestFocus();
         });
       }
     });
     ```

### 2.6 TV 文本输入框与软键盘调起规范
* **遥控器按键映射**：遥控器 OK 键发送的是 `LogicalKeyboardKey.select`（Android `KEYCODE_DPAD_CENTER`），Flutter `TextField` 默认只监听 `Enter`。输入框必须包裹在 `TvFocusable(excludeChildFocus: false)` 中，并在 `Focus(onKeyEvent: ...)` 与 `onTap` 中统一拦截 `select`、`enter`、`gameButtonA` 触发输入法。
* **物理键盘策略穿透 (`SHOW_FORCED`)**：当大屏外接遥控器或物理设备时，Android 默认判定有物理键盘并隐藏虚拟软键盘（`show_ime_with_hard_keyboard = 0`）。必须在原生 `MainActivity.kt` 开辟 MethodChannel，配合 `InputMethodManager.SHOW_FORCED` 强制调起系统输入法。

### 2.7 平板/PC 调试虚拟遥控器规范 (`TvDebugRemoteOverlay`)
* **运行隔离**：严格通过 `if (!kDebugMode) return widget.child;` 隔离，Release 构建零开销且完全不可见；
* **焦点隔离 (`ExcludeFocus`)**：虚拟遥控器整体容器必须使用 `ExcludeFocus(excluding: true)` 包裹，**彻底杜绝触控点击遥控器时夺走或清除主界面中正在落焦的 TV 组件焦点**；
* **禁止重复位移 (消除“跳两下”)**：
  * 按下按键投递 `KeyDownEvent` 已经由系统 `DirectionalFocusAction` / `DpadTraversalPolicy` 驱动移动了一步；
  * **松手或结束时严禁再次调用 `dpad.move()`**，否则会导致单次点击连续位移两次；
* **物理时序分离**：
  * **单次轻触**：投递 `KeyDown`，50ms 后投递 `KeyUp`；
  * **长按快进/快退**：按下立即投递 `KeyDown`，超过 220ms 周期投递 `KeyRepeat`（驱动播放器长按快进/快退 HUD 累计计时），松手投递 `KeyUp`（触发最终 seek 跳转）；
  * **触控零延迟**：方向按键优先采用原生 `Listener(onPointerDown, onPointerUp)`，杜绝 `GestureDetector` 内部 `GestureArena` 竞技裁决产生的 500ms 延迟。

### 2.8 全量动效组件强制规范 (Animated Widgets Mandate)
* **核心准则**：在 TV 场景中，生硬无过渡的状态突变（如尺寸跳变、显隐骤变、颜色突变）会严重破坏大屏 10-foot UI 的高级感与沉浸感。**项目要求所有具有 `Animated*` 版本的 Flutter 组件，必须全量且统一使用其对应 Animated 版本**：
  * `Container` 涉及边框、背景色、圆角、内外边距或宽高变化时，**必须使用 `AnimatedContainer`**；
  * `Opacity` 显隐过渡一律使用 **`AnimatedOpacity`**；
  * `Padding` 边距动态伸缩一律使用 **`AnimatedPadding`**；
  * `Positioned` 绝对位置流转一律使用 **`AnimatedPositioned`**；
  * 区域高度/宽度折叠展开（如合集抽屉伸缩）优先使用 **`AnimatedSize`** 或 **`AnimatedCrossFade`**；但顶栏、焦点边界等会因焦点变化而触发布局的容器，禁止直接对内在高度使用 `AnimatedSize`，必须改用固定高度 `AnimatedContainer`、`AnimatedSwitcher` 或 `Offstage + ExcludeFocus`，避免 `RenderAnimatedSize was mutated in its own performLayout`；
  * 画面与抽屉滑移一律使用 **`AnimatedSlide`**；
  * 字体样式或颜色变更一律使用 **`AnimatedDefaultTextStyle`**；
  * 组件内容切换一律使用 **`AnimatedSwitcher`**。
* **内容切换与显隐是强制动效场景**：只要状态变化会新增、移除、替换或显示/隐藏用户可见组件，
  就必须使用 Animated 组件，不允许通过裸 `if`、三元表达式或直接插入/移除子组件完成硬切：
  * 同一个位置切换不同内容（加载/错误/空状态、登录/游客信息、不同图标或文案、菜单内容等）
    一律使用 **`AnimatedSwitcher`**，默认使用 `FadeTransition`；需要方向语义时使用
    淡入淡出配合短距离 `SlideTransition` 或 `ScaleTransition`，禁止使用突兀位移；
  * 布尔显隐区域优先使用 **`TvAnimatedVisibility` / `AnimatedSwitcher`**；仅改变透明度时使用
    **`AnimatedOpacity`**；浮层、控制栏和抽屉必须使用 **`AnimatedOpacity + AnimatedSlide`**；
  * 退出也必须动画化。不得让父组件立即 unmount 正在消失的内容；`AnimatedSwitcher` 必须通过
    替换后的子组件保留旧 child 到退出动画结束，抽屉/浮层必须在隐藏动画完成后再卸载；
  * 隐藏或正在退出的交互内容必须同步 `ExcludeFocus`、禁止点击或移出焦点树；焦点只能回到明确
    宿主，不得因显隐动画抢焦或产生焦点闪烁；
  * 直接 `Visibility`、`Offstage` 或“只返回 `SizedBox.shrink()`”不能作为用户可见显隐的最终实现；
    它们只能作为 Animated 切换内部的布局/焦点实现细节；
  * 每次内容切换或显隐都必须声明合适的简单动效：常规淡入淡出使用 `motionFast` 或
    `motionMedium`，大面积面板切换使用 `motionMedium`，全屏/抽屉转场使用 `motionSlow`；
    reduced-motion 下由 `resolveTvMotion` 归零，但最终状态、可读性与焦点归属必须保持正确。
* **参数配置**：所有动效默认时长建议控制在 200ms ~ 320ms，曲线统一优先采用 `Curves.easeOutCubic` 或 `Curves.easeInOutCubic`，保证丝滑跟随遥控器操作且无拖沓。

---

## 3. 代码生成与 `build_runner` 工作流 (Build Runner Directives)

根据项目根目录 `build.yaml` 的配置，**所有生成的源码必须严格隔离到同级 `generated/` 子目录中**：

```yaml
targets:
  $default:
    builders:
      source_gen:combining_builder:
        options:
          build_extensions:
            "{{dir}}/{{file}}.dart": "{{dir}}/generated/{{file}}.g.dart"
      freezed:freezed:
        options:
          build_extensions:
            "{{dir}}/{{file}}.dart": "{{dir}}/generated/{{file}}.freezed.dart"
```

### 3.1 模型与 Part 编写规则
编写任何 Freezed 数据模型或使用 `json_serializable` 时，**必须使用带 `generated/` 路径的 part 声明**：

```dart
import 'package:freezed_annotation/freezed_annotation.dart';

part 'generated/example_model.freezed.dart';
part 'generated/example_model.g.dart';

@freezed
abstract class ExampleModel with _$ExampleModel {
  const factory ExampleModel({
    required String id,
    required String title,
    @Default(0) int viewCount,
  }) = _ExampleModel;

  factory ExampleModel.fromJson(Map<String, dynamic> json) =>
      _$ExampleModelFromJson(json);
}
```

### 3.2 触发代码生成指令
只要新增或修改了带有 `@freezed`、`@JsonSerializable` 或注解的类，Agent 必须通过命令行执行构建：

```bash
# 执行代码生成构建
dart run build_runner build

# 若遇到输出冲突时执行清理构建
dart run build_runner build --delete-conflicting-outputs
```

> **注意**：切勿手动编辑或篡改 `generated/` 目录中的任何生成代码。

---

## 4. 参考资产映射与重构策略 (`third/lib` -> `lib/`)

项目在 `third/lib` 存放了优秀的移动端参考源码（PiliPalaX）。Agent 在实现功能时应积极借鉴其协议解析与业务逻辑，但必须遵守以下重构映射法则：

```text
third/lib/ (参考源)                 lib/ (现代 TV 架构)
├── http/api.dart           ──>   lib/core/constants/api_constants.dart (端点常量)
├── http/init.dart          ──>   lib/core/network/api_client.dart (Dio + CookieJar + 拦截器)
├── utils/wbi_sign.dart     ──>   lib/core/utils/wbi_signer.dart (Wbi 签名算法)
├── models/                 ──>   lib/models/ (重构成 Freezed + json_serializable)
├── pages/login/            ──>   lib/features/user/ (重构为 TV 二维码扫码登录)
├── pages/home/             ──>   lib/features/home/ (重构为大屏 4 列网格 + D-Pad 导航)
├── pages/video/            ──>   lib/features/player/ (重构为 TV 遥控器全屏播放器)
└── router/app_pages.dart   ──>   lib/router/app_router.dart (GetX 路由重构为 GoRouter)
```

### 关键业务逻辑移植要点：
1. **Wbi 签名机制**：
   B 站大多数 Web 接口（如首页推荐 `/x/web-interface/index/top/feed/rcmd`）强制需要 Wbi 签名。调用前必须提取 `img_key` 和 `sub_key` 并按字典序排列参数拼接 MD5。
2. **防盗链 Header 与 MCDN 节点过滤**：
   - 请求 B 站图片与视频流时，必须在 Header 中附加 `Referer: https://www.bilibili.com` 与合规 `User-Agent`；
   - 必须通过 `VideoUrlResolver` 剔除含有 `mcdn.bilivideo.cn` / `pcdn` 的边缘不稳定节点，改写为主站官方高速 CDN 镜像。
3. **免密码 TV 扫码登录**：
   TV 场景坚决摒弃账号密码输入框。使用 `/x/passport-login/web/qrcode/generate` 并在大屏渲染高清二维码，后台轮询 `/x/passport-login/web/qrcode/poll`，成功后提取 Cookie 存入 `cookie_jar`。
4. **播放器生命周期与音画同步防坑指南**：
   - **退出彻底掐断音频**：播放器 `dispose`、`PopScope` 退出以及 `ref.onDispose` 必须同步执行 `player.stop()`，杜绝退出界面后声音继续播放；
   - **音画时钟基准同步**：外挂独立 DASH 音频流与视频流混合解复用时，底层必须开启 `'video-sync': 'audio'`, `'hr-seek': 'yes'`, `'hr-seek-framedrop': 'yes'`, `'autosync': '30'`；
   - **进度条闪烁抑制**：起播时 MPV 底层会广播 0 秒初始事件，状态机必须采用 `isWaitingInitialSeek` 闸门过滤，严禁在业务层增加 300ms 二次 seek；
   - **画质切换记忆续播**：画质变更时提取当前精准进度，换流起播后直接定位至记忆位置，绝不重新从头播放；
   - **Android Surface 精确尺寸前置预热（防重头播放与音画不同步）**：`p.open()` 之前必须按目标流真实 `(width, height)` 调用 `TvPlayerEngineHelper.prewarmAndroidSurface` 与 `waitForSurfaceReady`（并取消 `AndroidVideoController.videoParamsSubscription`），确保 `wid` 与 `vo=gpu` 在开流前 100% 落地；严禁在 `p.open()` 之后因分辨率差异触发 `SetSurfaceSize` 重建 `wid` 及 `widListener` 的 `seek(0)`（会回绕 `ffmpeg` 流指针导致缓存耗尽后出现 `Invalid video timestamp -> 0.000000`，详见 `docs/specs/SPEC_PLAYER_SURFACE_PREWARM_AND_LIFECYCLE.md`）；
   - **多级分层返回拦截**：全屏播放器 `PopScope` 设置为 `canPop: false`，遵循分级返回策略：画质面板 $\to$ 控制栏 $\to$ 退出播放器。
5. **硬件解码优先与掉帧优化策略**：
   - 在选择流轨道时按 **HEVC (H.265, codecid: 12) > AV1 (codecid: 13, 针对 4K/8K/1080P60 专用大屏 ASIC 硬解) > AVC (H.264, codecid: 7)** 智能排序；
   - 彻底避免在 4K 60fps 等超高清规格下选用高码率 AVC（H.264 硬件解码器大多受限于 Level 5.2，4K 60fps 会导致 70%+ 灾难性丢帧），充分利用大屏现代 SOC（如联发科 Pentonic MT5877/MT9655）的 `c2.mtk.hevc.decoder` 与 `c2.mtk.av1.decoder` 硬件解码流水线。
6. **云端心跳与观看历史同步**：
   - 起播、每 15 秒以及退出播放器时，必须调用 `POST /x/click-interface/web/heartbeat`；
   - 从 Cookie 中提取 `bili_jct` (csrf token) 并携带 `played_time`，确保视频播放真实写入云端历史记录。
7. **严格零 Mock 原则 (Zero Mock Policy)**：
   - **生产代码零 Mock**：`lib/` 源码中严禁编写或保留任何硬编码的假数据、伪造 BVID/CID、兜底写死的视频流链接或本地模拟列表。
   - **真实错误传播**：网络异常、接口限流、风控或未登录时，必须将真实错误状态向上抛出并交由 Riverpod 状态层管理，由 UI 层展示标准的 `TvErrorView` 错误提示并提供遥控器重试按钮，严禁静默降级为假数据。

---

## 5. 项目目录结构规范

```text
lib/
├── core/                           # 基础设施与全局公用能力
│   ├── constants/                  # API 常量与尺寸配置 (api_constants.dart, app_constants.dart)
│   ├── network/                    # 网络客户端与拦截器 (api_client.dart, api_response.dart)
│   ├── storage/                    # 本地数据持久化 (storage_service.dart)
│   ├── theme/                      # TV 暗色主题与色盘 (tv_theme.dart)
│   ├── tv_focus/                   # 自研 Scope/Group/Target/Requester/Back 焦点运行时
│   ├── tv_ui/                      # Compose Foundation 与 TV Material 对齐能力层
│   │   ├── foundation/             # Modifier、布局、交互、Lazy、Pager、动画
│   │   └── material/               # Theme、Surface、Button、Card、List、Tab、Carousel
│   └── utils/                      # Wbi 签名、URL 优选、计数/时长格式化 (wbi_signer.dart, video_url_resolver.dart)
│
├── models/                         # 领域实体模型 (全部使用 Freezed 声明)
│   ├── common/                     # 通用包装类 (api_response_model.dart 等)
│   ├── user/                       # 用户数据模型 (user_info_model.dart)
│   └── video/                      # 视频与卡片数据模型 (video_item_model.dart, play_url_model.dart)
│       └── generated/              # 由 build_runner 生成的 .freezed.dart 和 .g.dart
│
├── widgets/                        # TV 专用核心基础控件
│   ├── tv_scaffold.dart            # 大屏防切边脚手架
│   ├── tv_image.dart               # 带防盗链 Referer 的图片组件
│   ├── tv_status_view.dart         # 大屏加载中、错误重试与空状态
│   └── tv_debug_remote_overlay.dart# 平板/PC 专用 Debug 虚拟遥控器浮层
│
├── router/                         # 路由配置
│   ├── route_paths.dart            # 路由静态常量
│   └── app_router.dart             # GoRouter 配置（ShellRoute 承载侧边导轨，导出 rootNavigatorKey）
│
├── features/                       # 业务功能模块 (按 Feature 划分，避免一次性生成全量未验证代码)
│   ├── main/                       # TV 外壳容器与左侧导航导轨 (tv_main_shell.dart, tv_nav_rail.dart)
│   ├── home/                       # 首页推荐流 (screens/, providers/, repositories/, widgets/)
│   ├── popular/                    # 热门专区
│   ├── live/                       # 直播专区
│   ├── bangumi/                    # 追番与影视
│   ├── search/                     # 大屏检索（支持电视系统输入法）
│   ├── player/                     # TV 视频播放器核心（全屏控制栏、画质面板、极客调试面板）
│   ├── user/                       # 个人中心与扫码登录
│   └── settings/                   # 播放设置与系统设置
│
└── main.dart                       # 应用程序统一入口
```

---

## 6. 需求工程、交互契约与作用域边界规范 (Requirements Specs & Interaction Contracts)

为了彻底根治“只在事后排查才明白、编写代码总有偏差、上下文失忆、缺乏边界守卫”的系统性问题，所有 Agent 和开发者必须严格执行以下需求与交互工程规范：

### 6.1 需求必出 Spec 规则 (Mandatory Spec Document)
* **严禁脑补开发**：每次接收到新的交互或业务需求，严禁直接盲写代码！必须首先在 `docs/specs/` 目录下创建或更新对应的 Spec 文档（命名规范：`SPEC_<FEATURE_NAME>.md`）。
* **Spec 核心结构要素**：每个 Spec 文档必须白纸黑字严格定义以下四项要素：
  1. **业务目标与触发按键**：明确由哪个按键（如 OK / Down / Left）或前置状态触发；
  2. **严格作用域边界（Scope & Boundary）**：明确在什么焦点范围内生效（例如：**仅限焦点在视频流导轨内部**）；焦点逃逸后必须立即执行什么（例如：**立即同步销毁所有倒计时**）；
  3. **交互与焦点契约（Interaction & Focus Contract）**：按键后界面发生什么变化？列表是否隐藏？焦点必须死锁在哪里？
  4. **互斥与清理机制（Cancellation & Teardown）**：在什么情况下必须立即取消或复原。

### 6.2 自动化倒计时作用域硬守卫规范 (Timer Scope Guardians)
* **根因与教训**：代码中若设立了无边界的全局后台 Timer（如 5 秒静止自动纯享、3 秒悬停自动切播），当用户通过遥控器把焦点移出视频流（例如移到顶部导航栏、搜索、账号、分类 Tab 或弹窗）时，若后台 Timer 依然倒数，时间一到就会自作主张执行隐匿或换流，直接将用户正在操作的顶栏和界面砸没，造成严重的失控与混乱。
* **架构规范**：
  1. 所有自动化 Timer（`_idleTimer`、`_hoverPlayTimer` 等）**必须与当前容器的焦点状态严格绑定**；
  2. 容器（如 `TvRecommendRail` / `TvPopularRail`）必须通过 `Focus` / `FocusScope` / `DpadRegion` 监听整块区域的焦点逃逸；
  3. **焦点逃逸第一毫秒灭活**：一旦检测到整个区域失去焦点（焦点移入顶栏或其它组件），**必须在第 0 毫秒立即同步调用 `cancelAllTimers()` 彻底掐灭所有后台 Timer**；
  4. 绝不允许在非目标区域持有任何处于 active 状态的自动倒计时。

### 6.3 列表项 FocusNode 绝对稳定与不变性规范 (Focus Node Immutability)
* **根因与教训**：在 `ListView` 或 `GridView` 的 `itemBuilder` 中，**绝对严禁根据状态动态挪用或置换组件的 `FocusNode`**（例如典型的灾难反模式：`focusNode: isCurrentlyPlaying ? widget.activeCardFocusNode : null`）。
  当用户在某一项按 OK 确定起播，`currentIndex` 发生突变，该项的 `FocusNode` 瞬间从私有 Node 变为外部 Node，原 Node 被 Flutter 焦点树强制 Detach。Flutter 焦点管理器判定当前落焦点失效，立即触发邻近方向寻焦兜底——**焦点瞬间跳到上一个（前一项）或下一个（后一项）**！
* **架构规范**：
  1. 列表/网格中的每一个卡片项必须持有自身稳定、生命周期持久的 `FocusNode`（通过专用 State 缓存或由卡片内部自闭环持有），**其 FocusNode 实例在整个生命周期内禁止因数据或播放状态变更而被动态替换**；
  2. 用户在任意卡片按 OK 选片起播时，必须满足契约：**背景视频换流起播，当前卡片的 FocusNode 绝不销毁或置换，焦点稳如泰山锁在当前选中的卡片上**；
  3. 退出全屏或控制栏自愈回列表时，必须通过缓存的持久节点索引精准请求焦点，杜绝任何随机落焦。

### 6.4 真机遥控器焦点自动化测试红线 (D-Pad Focus Automated Verification)
* **根因与教训**：单元测试只校验 Riverpod 状态字段（如 `state.currentIndex == 1`），哪怕 100% 通过，也完全检测不出 Flutter 焦点树被摧毁、焦点漂移到邻近项的致命交互 BUG。
* **架构规范**：
  1. 所有涉及遥控器导轨、网格、弹窗与多级返回的组件，必须编写真实的 `WidgetTester` 遥控器按键测试；
  2. 模拟真实键盘硬件事件（`await tester.sendKeyEvent(LogicalKeyboardKey.select)`）；
  3. **必须显式断言主焦点（primaryFocus）的归属**：
     ```dart
     // 选片后断言焦点牢牢锁在当前卡片，未跳向上一个或下一个
     expect(cardNode2.hasFocus, isTrue);
     expect(cardNode1.hasFocus, isFalse);
     expect(cardNode3.hasFocus, isFalse);
     ```
  4. 模拟焦点移出视频流到顶栏后，断言所有后台 Timer 已经被灭活，不会触发非预期隐藏。

### 6.5 提交可追溯性与上下文传承 (Traceable Commits)
* 每次 Git Commit 必须在 Commit 消息中注明关联的 `docs/specs/` 文档编号与条款，明确记录本次改动的“为什么改、前置条件是什么、边界如何设防”，将上下文沉淀在工程代码库中，杜绝多轮交互后的上下文失忆。

### 6.6 真实产品化文案、零假数据兜底与本地 Plan 归档红线 (Zero Fake Fallback, Natural Product Copy & Local Plan Mandate)
* **严禁擅自制造假数据兜底**：无论何时，在没有获得用户明确允许的情况下，**严禁制作任何假数据、Mock 数据或硬编码数据用于兜底**（包括接口异常、空列表、调试占位等场景）。真实异常必须如实向上传播并交由标准错误/空状态视图处理。
* **严禁将提示词内容写入代码/前端文本与日志**：设计代码、前端 UI 文本及运行日志时，**绝对不允许将提示词指令或需求描述直接照搬写入用户可见文本或日志中**（避免出现明显不像正常开发应用的机械提示、需求原话或内部指令）。所有文案、提示与日志必须自然、克制、符合真实成熟应用的产品规范。
* **遇红线必修正**：在阅读或修改代码过程中，一旦发现违反上述红线的存量文案、日志或假数据兜底代码，**必须主动一并修正**。
* **每次修改必留存本地 Plan 记录**：每次修改代码或文档时，必须在本地 `docs/plans/` 目录下生成对应的 Plan 记录文件（命名规范：`PLAN_YYYYMMDD_<TOPIC>.md`），清晰记录 **“修改了什么”** 与 **“为什么修改”**；且文件开头必须采用类似 Skill 的 YAML Frontmatter（包含 `name` 与 `description` 字段），在开头简明概括该文件的大概内容。

### 6.7 顶栏—内容双向焦点交接与平级返回规范 (Top Bar ↔ Content Focus Contract)

以下规则来自真实 TV 遥控器回归问题，属于强制实现契约。任何页面不得依赖“再按一次方向键”或“先按返回键兜底”来掩盖焦点错误。

#### 6.7.1 顶栏向下：同步提交，禁止假消费

1. 顶栏分类项按向下键时，必须**优先同步进入当前路由的内容 Group 或已挂载的内容焦点记忆节点**。
2. 只有同步焦点请求已经被接受时，`onDirection` 才能返回 `true`。不得先启动异步恢复回调并立即返回 `true`，否则按键已被消费但焦点尚未提交，用户会感到第一次向下键无效。
3. 内容焦点恢复回调必须返回 `bool`：成功同步落焦返回 `true`；节点未挂载、需要异步滚动或不可聚焦时返回 `false`，再回退到 `TvFocusCoordinator` 的内容 Group。
4. `TvMainShell` 的命令栏 `full / compact` 必须共用同一外部高度。内容卡片获焦时不得修改顶栏展示模式；只有焦点真正进入顶栏时才允许展开。

#### 6.7.2 内容向上：每个页面必须有明确出口

1. 所有纵向列表、纵向网格的首行首项按上键必须离开内容 Group 并进入对应顶栏入口。
2. 页面页眉中的刷新、顶部、搜索等可聚焦操作按钮也必须显式处理向上键回顶栏，不得形成“页眉死角”。
3. `TvLazyColumn` / `TvLazyVerticalGrid` 的默认边界应为：
   - 主滚动方向 `verticalEdge: TvEdgeBehavior.leave`；
   - 交叉方向 `horizontalEdge: TvEdgeBehavior.stop`。
   `TvLazyRow` / `TvLazyHorizontalGrid` 必须允许上下离开，不得四边全部 `stop`。
4. 页面必须为边界项配置显式 `onDirection(up)` 或等效 Group 出口；禁止假设 Flutter 默认遍历会自动跨 Group 找到顶栏。
5. 纵向分类菜单中只有第 0 项允许把向上键交接给顶栏；第 1 项及之后的向上键必须返回 `false`，交由运行时移动到上一项，严禁每个菜单项都直接跳顶栏。

#### 6.7.3 返回键：内容区直接回顶栏

1. 频道等左右分栏页面中，一级菜单、二级菜单和内容网格是**平级区域**；左右键负责区域切换，返回键必须从任意区域直接回当前顶栏分类。
2. 禁止使用返回键逐级执行“网格 → 细分菜单 → 一级菜单 → 顶栏”的隐式层级。
3. 只有播放器控制层、画质面板、选集抽屉等真正的模态层级可以使用多级返回。

#### 6.7.4 内容焦点记忆：回到用户刚才的位置

1. 列表/网格中的每一项都必须使用稳定、逐项持有的 `FocusNode`；不得只给首项创建节点。
2. 页面必须记录最后聚焦的内容区域与项目索引；焦点返回顶栏后，下一次向下必须优先恢复：
   - 最后所在区域；
   - 最后聚焦的具体卡片；
   - 对应的滚动位置。
3. 频道页返回顶栏后再向下必须精确回到原视频卡，不得回落到首张卡或左侧一级分类。
4. 页面卸载时必须注销内容焦点恢复回调并释放全部逐项 `FocusNode`，杜绝旧页面继续抢焦。

#### 6.7.5 焦点回归验证方法

1. 必须使用 `KeyDownEvent` 验证首次按键，不得只在 `sendKeyEvent` 后延迟多帧掩盖时序问题。
2. 必须覆盖以下真实序列，并在焦点动画结束后再次断言 `primaryFocus`：
   - 顶栏向下 → 内容首项；
   - 内容首项向上 → 顶栏；
   - 顶栏再次向下 → 原内容项；
   - 频道第二张卡 → 上键顶栏 → 下键 → 同一张卡；
   - 频道第二张卡 → 返回顶栏 → 下键 → 同一张卡。
3. `AnimatedSize` 相关修改必须检查真机日志中不存在 `RenderAnimatedSize was mutated in its own performLayout`。
4. 焦点修复必须在**完整停止并重新启动应用**后复测；热重载会保留旧 `FocusNode`、顶栏模式和页面状态，不能作为最终验收依据。

### 6.8 真机调试后的 Release 安装规则 (Release Install After Device Verification)

1. 只要本机检测到已连接的真实 Android 设备，完成 Debug 版本调试和验证后，**必须继续构建并安装 Release 版本到该设备**，不得只停留在 Debug 安装状态。
2. 推荐执行顺序：
   ```bash
   flutter devices
   flutter build apk --release
   flutter install --release -d <device-id>
   ```
3. Release 安装完成后必须确认目标设备上的应用已启动或可正常启动，至少验证首屏、主导航或本次改动路径没有被 Release 编译、混淆或签名差异破坏。
4. Release 必须使用仓库既定的正式签名配置。若签名缺失、证书不匹配、安装被设备拒绝或 Release 构建失败，必须明确报告阻塞原因；**严禁用 Debug APK 冒充 Release 交付**。
5. 若同一设备上存在不同签名的旧版本，导致升级安装失败，应先向用户说明签名冲突，不得擅自卸载会清除应用数据的旧包。
6. 本规则适用于本轮任务结束时仍连接真机的情况；调试完成后不得只保留 Flutter `flutter run` 的 Debug 会话。

---

## 7. Agent 编码质量与自检清单 (Verification Checklist)

Agent 在每次提交代码变更或完成任务前，必须执行以下自检：

- [ ] **本地变更 Plan 归档**：本次修改是否已在 `docs/plans/` 生成带有 Skill 风格 `name`/`description` 开头、记录“改了什么及为什么改”的本地 Plan 文件？
- [ ] **文案与日志自然合规**：是否已排查并清除了所有将提示词/内部需求直接写入前端文本或日志的痕迹？
- [ ] **需求 Spec 文档归档**：本次改动是否已在 `docs/specs/` 编写或更新对应的交互与边界 Spec？
- [ ] **Timer 作用域硬守卫**：所有自动倒计时是否已做焦点边界隔离？焦点移出目标区时是否在第 0 毫秒立即 `cancel()`？
- [ ] **列表 FocusNode 不变性**：是否彻底杜绝了 `isPlaying ? activeNode : null` 动态换节点反模式？选片起播后焦点是否稳如泰山？
- [ ] **测试覆盖焦点断言**：是否编写了真实的 `primaryFocus` 按键模拟测试，防止焦点退化与跳动？
- [ ] **统一使用自研 Compose for TV 焦点框架**：是否全部采用 `core/tv_focus`（`TvFocusable`、`TvFocusGroup`、`TvFocusRoot`、`TvFocusCoordinator`）？
- [ ] **顶栏向下首次提交**：顶栏向下是否同步进入当前内容 Group 或内容记忆节点？是否杜绝了“异步恢复但立即返回 true”的假消费？
- [ ] **顶栏尺寸稳定**：`full / compact` 是否共用固定外部高度？内容卡片获焦是否不再修改顶栏模式？
- [ ] **内容向上出口**：所有列表/网格首行首项及页眉操作按钮是否都有明确的上键回顶栏路径？公共 Lazy 容器是否不再四边 `stop`？
- [ ] **平级返回层级**：左右分栏页面返回键是否直接从任意内容区域回顶栏，而不是逐级回左侧菜单？
- [ ] **内容焦点记忆**：列表每项是否有稳定 FocusNode？返回顶栏后再向下是否能恢复最后区域、卡片与滚动位置？
- [ ] **焦点回弹真机验证**：是否完整重启应用后，用真实遥控器或 KeyDown 序列验证过“首卡片 ↔ 顶栏”和“视频卡记忆恢复”？
- [ ] **真机 Release 安装**：连接真机完成 Debug 验证后，是否已构建 Release 并安装到该设备，且确认本次改动路径在 Release 构建中可正常启动？
- [ ] **TvFocusGroup 嵌套与边界隔离**：各内容区域是否包裹 `TvFocusGroup` 并配置 `memoryKey` 与边界行为，杜绝左右键意外串焦？
- [ ] **初始焦点默认定向**：水平方向是否默认最左为首焦，垂直方向默认最上为首焦，播放器进入是否默认以视频画面为首焦？
- [ ] **浮层焦点自愈**：播放器控制栏或弹窗浮层收起后，是否已通过 `ref.listen` 或 `TvFocusCoordinator.popOrigin()` 及时将焦点抓回根节点，杜绝焦点丢失？
- [ ] **按键时序纯粹性**：虚拟遥控器是否已包裹 `ExcludeFocus`？方向键是否仅通过单一硬件按键事件分发，杜绝一次点击位移两次？
- [ ] **播放器退出彻底**：退出播放器是否已调用 `player.stop()` 并安全 `dispose()`，杜绝声音继续残留？
- [ ] **声明式返回栈不卡死**：是否统一使用 `TvBackRoot` + `TvBackHandler(enabled, onBack)` 替代分散的 `PopScope(canPop: false)`，确保无启用处理器时原生 `canPop == true` 可顺畅退出？
- [ ] **软键盘 TV 适配**：文本输入框是否采用 `TvFocusable(excludeChildFocus: false)`，并支持遥控器 `Select` / `Enter` 键唤起输入法？
- [ ] **严格零 Mock**：生产代码（`lib/`）中是否彻底杜绝了任何 Mock/Fake/兜底假数据？错误是否真实传播至 UI？临时测试数据是否已全部清理？
- [ ] **全量 Animated 组件规范**：所有涉及过渡、状态变化、内容替换、显隐或尺寸伸缩的组件，是否已采用对应的 Animated 变体？是否存在裸 `if` / 三元表达式直接插入或移除可见组件、直接 `Visibility` / `Offstage` 硬切、退出内容立即 unmount、显隐过程未处理焦点等违规？同时确认顶栏/焦点边界等会因焦点变化触发重排的容器没有直接对内在高度使用 `AnimatedSize`，而是采用固定高度 `AnimatedContainer`、`AnimatedSwitcher` 或等效安全方案。
- [ ] **代码生成校验**：是否运行了 `dart run build_runner build` 并确保所有生成文件（`generated/*.freezed.dart`, `generated/*.g.dart`）正常同步。
- [ ] **静态分析无报错**：运行 `flutter analyze` 或确认无严重警告与编译错误。
- [ ] **音画同步与硬件解码**：播放器配置是否开启了 `video-sync=audio`？画质选择是否优先调度了 HEVC 硬解流？
- [ ] **保持非商业合规**：代码与注释严禁包含任何商业化或对外运营宣称，严格定位为技术研究与学习代码。
