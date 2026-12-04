# SPEC-017: androidx.tv.material3 TV 组件能力对齐规范

> **文档标识**：`SPEC-017-TV-MATERIAL3-PARITY`
> **状态**：TV Material 3 核心组件已实现并通过自动化测试
> **目标模块**：新建 `lib/core/tv_ui/material/`
> **对齐对象**：`androidx.tv:tv-material` 的 TV Material 3 组件
> **依赖约束**：基于 `core/tv_focus` 与 `core/tv_ui/foundation`，不得反向依赖业务 Feature

---

## 1. 建设目标

提供与 TV Material 3 对齐的 Flutter 组件层，使焦点缩放、描边、发光、容器色、形状、交互状态和 D-Pad 行为由统一 Theme/Defaults 控制。

组件默认以 10-foot UI 为设计基线，并保持可组合插槽，不把标题、图片、元数据写死成业务模型。

## 2. 能力范围

| ID | 能力族 | TV Material 对齐对象 | 预期结果 |
| :--- | :--- | :--- | :--- |
| TVM-01 | Theme | MaterialTheme、ColorScheme、Typography、Shapes | 统一颜色、文字、形状、焦点缩放/发光参数 |
| TVM-02 | Surface | Surface/ClickableSurface/SelectableSurface/ToggleableSurface | 支持普通、点击、选中、切换表面 |
| TVM-03 | 按钮 | Button、OutlinedButton、IconButton、OutlinedIconButton、WideButton | 遥控器 Select、禁用、焦点态和宽度变体 |
| TVM-04 | 卡片 | Card、ClassicCard、CompactCard、WideClassicCard | 图片/标题/副标题/描述插槽和焦点反馈 |
| TVM-05 | 卡片容器 | StandardCardContainer、WideCardContainer | 内容卡与图片卡组合布局 |
| TVM-06 | 列表项 | ListItem、DenseListItem | leading/headline/supporting/trailing 插槽与紧凑模式 |
| TVM-07 | Tab | Tab、TabRow | 当前 Tab、焦点进入、左右移动和语义选中 |
| TVM-08 | Carousel | Carousel、CarouselState | Hero 卡片轮播、自动轮播、手动切页与焦点稳定 |
| TVM-09 | 文字 | Text | 使用 TV Theme Typography，支持溢出和语义 |
| TVM-10 | Defaults | ButtonDefaults、CardDefaults、SurfaceDefaults、ListItemDefaults | 状态颜色、边框、缩放、发光可由 Defaults 覆盖 |

## 3. 状态与视觉契约

### 3.1 交互状态

统一状态至少包含：

- Default
- Focused
- Pressed / Selected
- Disabled

每个状态可分别定义 containerColor、contentColor、border、shape、scale、glow。

1. Focus 状态只改变视觉，不改变布局尺寸。
2. 默认 Focused scale 为 1.0~1.1，动画 200ms 左右。
3. Disabled 组件不可进入 D-Pad 焦点，语义 enabled=false。
4. Pressed 状态不得覆盖并丢失 Focused 状态。
5. LongClick 与 Click 互斥，长按触发后不得再触发单击。

### 3.2 Surface

1. 非交互 Surface 不进入焦点树。
2. ClickableSurface 使用 Foundation TvClickable。
3. SelectableSurface 的 selected 必须由外部唯一状态驱动。
4. ToggleableSurface 的 checked 必须由外部唯一状态驱动并支持语义切换。

### 3.3 按钮与卡片

1. Button 默认使用 TvFocusable、AnimatedScale、AnimatedContainer。
2. IconButton 使用方形最小点击区，不依赖 iconSize 决定焦点区。
3. WideButton 支持横向内容扩张。
4. Card 只在可点击时进入焦点树。
5. ClassicCard、CompactCard、WideClassicCard 共享 Theme/Defaults，但布局槽位不同。
6. Card 的图像、标题、描述均为 Slot，不绑定 VideoItemModel。

### 3.4 TabRow

1. TabRow 外层为 TvFocusGroup。
2. 左右键只在 Tab 间移动；左右边界遵循 Theme/Defaults 的 stop/leave 策略。
3. 选中 Tab 与 Focused Tab 是两个独立状态。
4. 语义暴露 selected、button、onClick。

### 3.5 Carousel

1. CarouselState 暴露 currentPage、targetPage、isScrollInProgress。
2. `autoScrollDuration > 0` 时按周期前进，用户交互暂停自动轮播。
3. 手动翻页后从新页重新计时。
4. itemCount 变化时 currentPage clamp 到合法范围。
5. 卸载时取消 Timer、PageController 和焦点注册。

## 4. 验收矩阵

- [ ] Theme 继承与组件读取 Theme 默认值测试通过。
- [ ] Surface 普通/点击/选中/切换/禁用行为测试通过。
- [ ] Button、OutlinedButton、IconButton、WideButton 的焦点与 Select 测试通过。
- [ ] Card/ClassicCard/CompactCard/WideClassicCard 插槽渲染与焦点反馈测试通过。
- [ ] StandardCardContainer/WideCardContainer 布局测试通过。
- [ ] ListItem/DenseListItem 插槽与语义测试通过。
- [ ] Tab/TabRow 左右遍历、选中与焦点分离测试通过。
- [ ] Carousel 手动翻页、自动轮播、暂停、itemCount clamp 与 dispose 测试通过。
- [ ] 所有交互组件 Disabled 时不进入焦点树。
- [ ] 全量 `flutter test` 与静态分析无新增错误。

## 5. 非目标

- 不实现 Android View/Compose 的原生渲染。
- 不在本轮替换项目现有按钮、卡片或主题。
- 不绑定 Bilibili 业务模型、图片加载器或播放器。
- 不复制 TV Material 内部所有 Experimental API；以稳定公开能力为主。

## 6. 当前实现

代码目录：`lib/core/tv_ui/material/`

- Theme：ColorScheme、Typography、Shapes、焦点缩放、Pressed 缩放、Glow 与动画曲线。
- Defaults：SurfaceDefaults、ButtonDefaults、CardDefaults、ListItemDefaults。
- Surface：普通、点击、选中、切换表面。
- Buttons：Filled、Outlined、Text、Wide、Icon/Outlined Icon 变体。
- Cards：Card、ClassicCard、CompactCard、WideClassicCard、StandardCardContainer、WideCardContainer。
- Lists：ListItem、DenseListItem。
- Tabs：Tab、TabRow、TvTabData。
- Carousel：CarouselState、自动轮播、手动翻页、page clamp 与 Timer 清理。
- Text：TvText 与 TV Typography 角色。

当前 TV Material 专项测试 9 项通过。
完整工程测试套件共 157 项通过；本层不依赖任何现有业务页面。
