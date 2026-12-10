# AGENTS.md - Bilibili TV 原生客户端开发规范

> **项目定位**：面向 Android TV、电视盒子和投影仪的第三方大屏客户端，以遥控器交互和
> 10-foot UI 为核心。
>
> **合规边界**：项目仅用于个人技术学习、大屏 Android 架构研究与开源技术交流，不得用于
> 商业运营、盈利活动或公开发布。
>
> **当前技术基线**：Kotlin + Jetpack Compose for TV。仓库根目录就是 Android Gradle
> 工程根目录，不得重新引入其他 UI 运行时或桥接层。

## 1. 技术栈

| 维度 | 规范 |
| --- | --- |
| 语言 | Kotlin 2.x，严格空安全和公开 API 显式类型 |
| UI | Jetpack Compose + Compose for TV |
| 设计系统 | Material 3 / TV Material + 项目语义化 Design Tokens |
| 导航 | Navigation Compose，类型安全 `@Serializable` 路由 |
| 状态 | MVVM + UDF，`StateFlow` 状态与 `SharedFlow` 一次性事件 |
| 依赖注入 | Hilt，禁止 Service Locator |
| 播放器 | Media3 ExoPlayer，单进程播放协调器 |
| 网络 | Retrofit + OkHttp + kotlinx.serialization |
| 持久化 | DataStore + Room |
| 异步 | Coroutines + Flow |
| 构建 | Gradle Kotlin DSL + Version Catalog + KSP |

当前构建基线：`compileSdk = 37`、`targetSdk = 37`、`minSdk = 24`。

AGP 9 迁移期间暂时保留 `android.builtInKotlin=false` 和 `android.newDsl=false`。升级到
AGP 10 前必须完成 built-in Kotlin 与新 DSL 迁移。

## 2. 根目录结构

```text
.
├── app/                         # 应用入口、Hilt Application、MainActivity
├── core/
│   ├── designsystem/            # Theme、Tokens、公共 TV 组件
│   └── tv/                      # 焦点记忆、返回调度、TV 交互基础设施
├── feature/
│   └── shell/                   # TV 主壳、顶栏、类型安全页面路由
├── gradle/
│   └── libs.versions.toml       # 唯一依赖版本来源
├── docs/
│   ├── plans/                   # 每个改动的实施记录
│   └── specs/                   # 需求、交互、边界和验收契约
├── keystore/                    # 本机正式签名，内容不得入库
├── build.gradle.kts
├── settings.gradle.kts
├── gradle.properties
├── gradlew
└── gradlew.bat
```

新建模块必须使用 Kotlin DSL 和 Version Catalog，并在模块内声明 `namespace`。

## 3. 分层与依赖方向

推荐依赖链：

```text
app -> feature -> core:designsystem / core:tv / domain / model
app -> data implementation
data -> domain / model / network / database
```

硬性规则：

1. Domain 和 Model 是纯 Kotlin，不依赖 Android、Compose、Retrofit、Room 或 Media3。
2. Feature 之间不得直接依赖，跨功能只传稳定 ID。
3. DTO、Room Entity 和 Media3 对象不得进入 ViewModel 或 Composable。
4. Repository 接口在 Domain，实现位于 Data。
5. `app` 是唯一组装根，负责 Hilt、导航和全局播放器生命周期。

## 4. 状态与并发

1. 一个 Screen 对应一个 ViewModel/StateHolder。
2. 每个页面使用单一 `sealed interface XxxUiState` 表达加载、内容、空态和错误。
3. Composable 使用 `collectAsStateWithLifecycle()` 收集状态。
4. 导航、Snackbar、对话框等一次性事件使用 `SharedFlow`。
5. 事件回调使用单一 intent/action 方法，禁止 View 直接修改业务状态。
6. 所有协程必须绑定 `viewModelScope`、`Lifecycle` 或明确的 UI scope。
7. 自动计时器必须绑定焦点和 Lifecycle；焦点离开区域时在同一帧取消。

## 5. TV 焦点契约

### 5.1 组件

1. 可点击和可聚焦容器统一使用 `androidx.tv.material3.Surface`。
2. TV Material `Surface` 负责 D-Pad Enter、焦点底色、焦点描边和缩放。
3. 不得用裸 `Box.clickable` 替代可聚焦 Surface。
4. 方向移动使用 `focusGroup()`、`focusProperties`、`FocusRequester`。
5. 横向队列和纵向内容优先使用 Compose for TV 的 Lazy 组件。

### 5.2 焦点记忆

1. 焦点锚点使用稳定业务 key，禁止保存 Composable 实例。
2. 每个 key 的 `FocusRequester` 在挂载时注册、卸载时注销。
3. 顶栏 Down 必须同步进入当前内容入口。
4. 内容首项 Up 必须回到当前顶栏分类。
5. 页面路由变化后，顶栏焦点必须重新落到当前选中分类。
6. 弹层关闭后，下一帧把焦点交还明确宿主。
7. 禁止因播放状态、选中状态或数据刷新动态替换 FocusRequester。
8. **已隐藏不回弹原则**：播放态中若视频栏/侧边导轨已因呼出悬浮控制层而被隐藏，则在隐藏悬浮控制层（如按 OK/返回/菜单收起控制）后必须保持纯享播放态，**严禁**重新把已隐藏的视频栏弹回；用户仅在纯享态主动按返回时才重新唤出视频栏。
9. **多行横向列表跨行焦点铁律**：嵌套在纵向容器中的横向 `TvLazyRow` / 卡片组不得依赖临时节点引用或只聚焦首项，必须保持父级分区常驻（或具备可回滚的组级焦点记忆），并明确约束纵向边缘转移与滚动同步，防止横向移动数项后再按上/下失焦。

### 5.3 初始焦点

1. 横向 Tab 和按钮组默认落焦最左项。
2. 纵向列表和网格默认落焦首行首项。
3. 全屏播放器默认落焦视频画布。
4. 模态面板默认落焦当前生效项或第 0 项。

## 6. 返回调度

1. 全应用使用中央 `TvBackDispatcher`，处理器按 LIFO 执行。
2. 页面和浮层通过可关闭注册句柄加入返回栈。
3. 只有真正的模态层级允许多级返回。
4. 频道等平级分栏页面按返回直接回顶栏。
5. 没有处理器时释放系统默认返回，禁止全局永久消费 Back。

## 7. Compose UI

1. Screen 必须消费 Scaffold/页面框架提供的 Insets。
2. Lazy 列表和网格必须提供稳定 `key`。
3. 状态变化不得通过裸 `if` 直接硬切用户可见区域；使用
   `AnimatedContent`、`AnimatedVisibility` 或 `AnimatedSwitcher` 并显式声明 enter/exit。
4. 动画不得改变最终状态；系统关闭动画或减少动画时，焦点归属和可读性必须保持正确。
5. 文本、颜色、间距、圆角、动画时长只能来自 Design System Tokens。
6. 所有 Icon-only 控件必须有 `contentDescription`。
7. 正文对比度至少 4.5:1，大字至少 3:1。
8. 可点击区域最小 48dp。
9. 不在 Composable 中执行网络、数据库、复杂排序或格式化业务逻辑。
10. 默认 Stateless Composable，状态提升到 ViewModel。

## 8. 设计系统与视觉

1. 采用深色影院画布、克制的品牌色和清晰的内容层级。
2. 焦点状态必须同时使用底色、描边和缩放等至少两个视觉信号。
3. 普通卡片焦点缩放不超过 `1.04`；播放器画布不做焦点缩放。
4. 页面使用 4dp 网格和统一页面安全边距。
5. 不允许在业务页面直接写十六进制颜色、裸字号或裸动画时长。
6. 页面文案必须自然、简洁，符合成熟产品语气。
7. 禁止把设计步骤、Spec 编号、架构术语、开发阶段或内部实现描述渲染到 UI。
8. 禁止使用“内容服务准备中”等开发态文案作为最终产品内容；当前骨架页在接入真实业务时
   必须替换为真实加载、空态或错误状态。

## 9. 数据真实性

1. 生产代码严禁 Mock、Fake、硬编码视频链接或伪造 BVID/CID。
2. 网络、解析、鉴权、限流和风控错误必须向上传播。
3. Core / Repository / Provider 遇到未知状态码、非法枚举、缺失必填字段和越界状态时，
   必须显式抛出错误或返回类型化 Failure，禁止静默兜底为空值、空列表或假对象。
4. UI 使用标准错误状态展示真实错误并允许遥控器重试。
5. 测试 Fake 只允许存在于 `src/test` 或 `src/androidTest`。

## 10. 网络与播放器

1. 请求统一附带 User-Agent、Referer、Cookie 和必要的 Wbi 签名。
2. Cookie 和认证信息不得写入普通日志。
3. 播放器使用进程级单 `PlaybackCoordinator`，任意时刻只允许一个业务 Owner。
4. 退出全屏播放器必须停止音频并处理 Surface/Player 生命周期。
5. 画质切换必须保留当前播放进度。
6. 解码轨优先顺序为 HEVC > AV1 > AVC，并验证设备 MediaCodec 能力。
7. 起播、每 15 秒和退出时写入观看心跳。

## 11. 测试与质量门

1. 业务逻辑优先纯 JVM 单测。
2. ViewModel 使用 fake repository 和测试协程调度器测试。
3. DAO 使用真实内存数据库测试，不 mock DAO。
4. Compose TV 交互使用真实 Key 事件测试 Down/Up/Enter/Back。
5. 焦点测试必须断言目标节点 `isFocused`。
6. 每个功能至少覆盖成功、空态、错误、重试和取消/清理。
7. 提交前执行：

```bash
./gradlew testDebugUnitTest
./gradlew lintDebug
./gradlew :app:assembleDebug
./gradlew :app:assembleRelease
```

涉及 D-Pad、导航、焦点或返回逻辑时，还必须执行连接的 Compose 仪器测试。

## 12. 真机与 Release

1. 检测到连接的 Android 设备时，调试结束后必须安装 Release。
2. Release 使用 `keystore/bili_tv-release.jks` 和本机 `.password`。
3. 不得提交 jks、密码或签名配置明文。
4. Release 安装后至少验证首屏、顶栏、本次改动路径和返回行为。

## 13. 需求、Spec 与 Plan

### 13.1 Spec

每个新交互或业务需求必须先在 `docs/specs/` 编写：

1. 业务目标与触发按键；
2. 严格作用域边界；
3. 交互与焦点契约；
4. 互斥、取消和清理机制；
5. 验收与测试方法。

命名格式：`SPEC_<TOPIC>.md`。

### 13.2 Plan

每次代码或文档修改必须在 `docs/plans/` 写入：

1. YAML Frontmatter：`name`、`description`；
2. 修改了什么；
3. 为什么修改；
4. 验证结果和遗留事项。

命名格式：`PLAN_YYYYMMDD_<TOPIC>.md`。

### 13.3 Commit

提交信息必须关联对应 Spec 和 Plan 的章节，并说明“为什么改、边界是什么”。

## 14. 代码质量

1. 文件职责单一，避免超长 Composable 和 God ViewModel。
2. 公开 API 必须有 KDoc；私有实现只在“为什么”不明显时写注释。
3. 禁止 `lateinit var` 作为可空状态的逃逸；优先明确初始化边界。
4. 禁止无理由 `!!`、裸 `dynamic` 和静默 `catch (_: Exception)`。
5. import 分组排序，删除无用依赖和死代码。
6. 新增依赖必须进入 Version Catalog 并说明用途。
7. 不升级依赖只为了让 lint 的“有新版”提示消失；升级必须有构建和真机验证。

## 15. 当前阶段

Phase 1 原生骨架已经完成：

- 根 Android 工程；
- 类型安全导航；
- TV Material 焦点视觉；
- 顶栏/内容焦点交接；
- 中央返回调度；
- Release 构建与真机验证。

下一阶段应从真实数据层开始，优先建立 `core:model`、`core:domain`、`core:network` 和
`core:data`，随后接入推荐页真实 API。不得用占位内容替代真实实现。
