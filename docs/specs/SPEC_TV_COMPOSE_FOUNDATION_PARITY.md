# SPEC-016: Jetpack Compose Foundation TV 能力对齐规范

> **文档标识**：`SPEC-016-TV-COMPOSE-FOUNDATION-PARITY`
> **状态**：TV 相关 Foundation 能力已实现并通过自动化测试
> **目标模块**：新建 `lib/core/tv_ui/foundation/`
> **对齐对象**：`androidx.compose.foundation`、`androidx.compose.foundation.lazy`、`androidx.compose.foundation.pager`
> **约束**：不迁移、不重写现有业务页面

---

## 1. 建设目标

建立一套 Flutter 原生的 TV Foundation 能力层，使页面无需自行拼接裸 FocusNode、ListView、GestureDetector 和动画，即可获得 Compose Foundation 在 TV 场景下的核心行为。

对齐以“能力契约等价”为目标，不复制 Kotlin 内部实现。所有组件必须适配遥控器、焦点事务、稳定 Key、流式布局与可访问性。

## 2. 能力范围

| ID | 能力族 | Compose 对齐对象 | 预期结果 |
| :--- | :--- | :--- | :--- |
| FND-01 | Modifier 组合 | `Modifier.padding/size/fillMaxSize/background/border/clip/offset/opacity/aspectRatio` | 可链式组合且顺序稳定，尺寸/布局/绘制互不越权 |
| FND-02 | 基础布局 | `Box`、`Row`、`Column`、`Spacer`、`Arrangement`、`Alignment` | TV 安全尺寸与流式排列可声明，无需手写 Stack/Spacer 组合 |
| FND-03 | 点击交互 | `clickable`、`combinedClickable` | Select 单击、长按、禁用与语义点击行为一致 |
| FND-04 | 状态交互 | `selectable`、`toggleable` | 选中/切换状态由唯一 boolean 值驱动，焦点与视觉不漂移 |
| FND-05 | 懒加载列表 | `LazyColumn`、`LazyRow` | 长列表只构建可视区域，焦点跨视窗时自动滚动并恢复稳定项 |
| FND-06 | 懒加载网格 | `LazyVerticalGrid`、`LazyHorizontalGrid` | 多列/多行网格支持跨距、方向键逐项移动和懒构建 |
| FND-07 | 滚动状态 | `rememberScrollState`、`LazyListState` | 暴露 pixels/maxExtent/viewport，可 scrollTo/animateScrollTo 指定项 |
| FND-08 | Pager | `HorizontalPager`、`VerticalPager` | 横向/纵向分页、当前页状态、遥控器翻页与焦点稳定 |
| FND-09 | 动画 | `AnimatedVisibility`、`Crossfade` | 显隐和内容切换使用声明式 Animated 组件，卸载时取消焦点 |
| FND-10 | 基础文字 | `BasicText` | 统一 TV 字号、行高、溢出和语义文本 |
| FND-11 | 绘制修饰 | `background`、`border`、`shape`、`clip` | 焦点态与普通态绘制修改不触发布局抖动 |
| FND-12 | 语义 | `semantics` | 焦点、角色、启用、选中、点击与长按语义可由测试断言 |
| FND-13 | Bring Into View | `bringIntoViewRequester` | 焦点项被滚动容器完整展示，取消后旧请求不得再滚动 |

## 3. 严格行为契约

### 3.1 Modifier 与布局

1. `TvModifier` 是不可变组合，不直接修改 Widget。
2. 尺寸、Padding、Offset、Background、Border、Clip 支持有序链式调用。
3. `fillMaxWidth/Height/Size` 只在有界父约束中扩张；无界约束下不得抛布局异常。
4. Row/Column 支持主轴间距、交叉轴对齐、反向排列和 `TvSpacer`。
5. 所有间隔、Padding 与尺寸使用 `double` 逻辑像素，由调用方决定 10-foot 比例。

### 3.2 Lazy 列表与网格

1. `TvLazyColumn/Row/Grid` 必须只构建当前视窗及 cache 范围。
2. 每个 Item 的 FocusNode 由稳定 ItemKey 管理，数据刷新和播放状态变化不得替换节点。
3. 焦点移动超过已构建区域时，容器滚动一屏并只落焦一个目标。
4. `scrollToItem` 为立即定位；`animateScrollToItem` 可取消，后发请求覆盖旧请求。
5. reverseLayout、contentPadding、spacing 与 Grid 跨距必须改变布局而不破坏方向遍历。
6. 到达真实数据边界后返回边界失败/Stop，不进行无意义空滚动。

### 3.3 Pager

1. PagerState 暴露 currentPage、targetPage、pageOffset 和 isScrollInProgress。
2. 遥控器左右/上下按键可驱动 page 变化，页面内部 Target 不因翻页被随机重建。
3. 翻页过程中快速重复输入只产生一个最终 settled page。

### 3.4 动画、语义与清理

1. 可见性切换默认 200~320ms、`easeOutCubic` 或 `easeInOutCubic`。
2. 隐藏节点从焦点树移除时，不得留下 active FocusNode 或定时器。
3. 语义点击与遥控器 Select 必须触发同一回调且不会双触发。
4. Bring Into View 请求带 generation/token，卸载后自动失效。

## 4. 验收矩阵

- [ ] Foundation 布局修饰顺序、无界约束和常用尺寸测试通过。
- [ ] Click/CombinedClick/Selectable/Toggleable 的遥控器与语义交互测试通过。
- [ ] LazyColumn/Row 长列表焦点越窗滚动与稳定节点测试通过。
- [ ] LazyVerticalGrid/HorizontalGrid 跨行/跨列焦点测试通过。
- [ ] ScrollState scrollTo/animateScrollTo 覆盖和取消测试通过。
- [ ] HorizontalPager/VerticalPager 的状态与按键翻页测试通过。
- [ ] AnimatedVisibility/Crossfade 显隐与焦点清理测试通过。
- [ ] Bring Into View 旧 generation 不生效测试通过。
- [ ] 全量 `flutter test` 与静态分析无新增错误。

## 5. 非目标

- 不实现 Compose Kotlin 编译器、SlotTable、重组器或自定义 Layout 引擎。
- 不复制 Compose ModifierNodeElement 生命周期。
- 不在本轮把现有业务页面迁移到 Foundation 2.0。
- 不追求 Foundation 中与 TV 无关的 Canvas/Graphics/Text 编辑器全集。

## 6. 当前实现

代码目录：`lib/core/tv_ui/foundation/`

- `TvModifier`：Padding、Size、Fill、AspectRatio、Background、Gradient、Border、Clip、Offset、Opacity。
- `TvBox/TvRow/TvColumn/TvSpacer`：基础布局包装。
- `TvClickable/TvCombinedClickable/TvSelectable/TvToggleable`：遥控器与语义交互。
- `TvLazyColumn/TvLazyRow/TvLazyVerticalGrid/TvLazyHorizontalGrid`：懒列表与网格。
- `TvLazyListState`：pixels/max/viewport、scrollToItem、bringIntoView 与 generation 取消。
- `TvHorizontalPager/TvVerticalPager`、`TvPagerState`：状态翻页与方向键翻页。
- `TvAnimatedVisibility/TvCrossfade`、`TvBasicText`。

当前 Foundation 专项测试 10 项通过。
完整工程测试套件共 157 项通过；本层不依赖任何现有业务页面。
