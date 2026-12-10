# SPEC-018: 旧页面迁移到 TV Foundation / TV Material / Focus Runtime

> **文档标识**：`SPEC-018-TV-UI-PAGE-MIGRATION`
> **状态**：全部页面完成迁移，综合测试与静态分析通过
> **迁移原则**：业务状态与协议不变，只替换 UI 基础能力、焦点身份和遥控器交互实现
> **关联规范**：SPEC-015（Focus）、SPEC-016（Foundation）、SPEC-017（TV Material）

---

## 1. 业务目标

将现有大屏页面逐步迁移到已经对齐的 `core/tv_focus`、`core/tv_ui/foundation`、`core/tv_ui/material`，消除页面内重复的裸 `FocusNode`、分散 `GestureDetector`、手工 Grid/List 焦点逻辑和重复按钮视觉状态。

迁移不改变 Bilibili API、Riverpod 状态机、播放器内核、路由语义和真实业务文案。

## 2. 组件映射

| 旧实现 | 新实现 |
| :--- | :--- |
| 页面私有 FocusNode + `TvFocusable` | `TvFocusRequester` + 稳定业务 Key 的 `TvClickable/TvButton/TvCard` |
| 裸 `GestureDetector(onTap)` | `TvClickable` / `TvButton` |
| 裸 `onLongPress` | `TvCombinedClickable` / `TvButton.onLongClick` |
| 手工按钮 Container + Focus 样式 | TV Material `TvButton` / `TvSurface` |
| 手工卡片 FocusNode Map | `TvCard` + 稳定 Item Key + `TvLazy*` |
| 手写 `ListView/GridView` Focus 管理 | `TvLazyColumn/TvLazyRow/TvLazyVerticalGrid/TvLazyHorizontalGrid` |
| 手工 Tab 横向焦点 | `TvTabRow` |
| 手工 Pager | `TvHorizontalPager/TvVerticalPager` |
| 分散空/错/加载状态按钮 | `TvStatusView` 内部使用 TV Material Button |

## 3. 页面迁移顺序

### Phase A：Shell 与导航

- `TvMainShell`
- `TvTopHeader` / `TvCategoryBar`
- `TvNavRail`

预期：

1. 顶栏和导航使用 `TvClickable/TvSurface`，FocusNode 由组件或持久 Requester 管理。
2. 顶栏折叠后返回仍精准落焦当前分类。
3. 左右导航被 Stop 边界锁在导航组内，向下交回内容当前项。

### Phase B：推荐与热门

- `TvRecommendRail`
- `TvPopularRail`
- `TvVideoCard`
- `TvRecommendControlOverlay` 的按钮/面板

预期：

1. 视频卡使用 TV Material Card/Surface 焦点视觉。
2. 背景播放、切台、纯享模式状态不变。
3. 列表 ItemKey 稳定，起播后焦点不跳项。

### Phase C：频道、直播、番剧、搜索网格

- `TvChannelScreen`
- `TvLiveScreen`
- `TvBangumiScreen`
- `TvSearchScreen`

预期：

1. 使用 `TvLazyVerticalGrid` 或 Foundation Grid。
2. 长列表跨视窗滚动后只落焦目标项。
3. 返回键层级不变。
4. 搜索 TextField 仍能由 Select 唤起输入法。

### Phase D：播放器

- `TvPlayerControls`
- `TvQualityPanel`
- `TvEpisodeDrawer`
- `TvPlayPauseButton`、`TvQuickSeekButton`
- 三个播放器页面

预期：

1. 控制按钮使用 TV Material Button/IconButton。
2. 模态 Scope 捕获、关闭恢复 Origin 不变。
3. 长按快进/快退、播放暂停、选集和画质切换行为不变。

### Phase E：用户与设置

- `TvUserScreen`、登录/历史/收藏/追番子页
- `TvSettingsScreen`
- 公共 `TvStatusView`、`TvSectionPagingView`

预期：

1. 页面按钮、列表项和状态页统一 TV Material。
2. 个人中心分页与 Tab 焦点保持。
3. 错误/空状态真实传播，不产生假数据。

## 4. 硬性交互契约

1. 迁移后页面中不得新增裸 `GestureDetector` 处理遥控器 Action。
2. 列表项 FocusNode 在数据刷新、播放状态变化时身份不变。
3. 单个方向键事件最多移动一个目标。
4. 模态关闭后下一帧恢复宿主焦点。
5. 长按与单击互斥。
6. 所有可聚焦 TV Material 组件 Disabled 时不进入焦点树。
7. 保留现有业务 Spec 中冷启动首焦、纯享恢复、播放器模态和网格滚动行为。

## 5. 验收

- [x] Shell、顶栏、导航视觉与焦点行为不回归。
- [x] 推荐/热门视频流现有交互测试全部通过。
- [x] 频道/直播/番剧/搜索网格焦点与滚动测试通过。
- [x] 播放器控制和浮层测试全部通过。
- [x] 用户与设置页测试全部通过。
- [x] 业务页面已无裸 `ListView/GridView/CustomScrollView` 容器，交互动作统一接入 `core/tv_focus` + `core/tv_ui`。
- [x] 完整 `flutter test` 158 项通过；Dart 分析 0 error / 0 warning。

## 6. 非目标

- 不改变页面信息架构或视觉主题色。
- 不同时改造播放器协议、网络协议或 Riverpod 状态模型。
- 不删除业务专用 FocusNode 兜底之前，必须先通过稳定 Requester 或组件内节点完成等价验证。

## 7. 全部页面迁移结果

| 页面 / 能力 | 已对齐实现 | 交互结果 |
| :--- | :--- | :--- |
| `TvMainShell`、顶栏、分类栏、侧边导航 | `TvBackRoot`、`TvTab`、`TvButton`、`TvLazyColumn`、`TvMaterialInteractiveSurface` | 分类首焦、折叠后恢复、上下区域交接和单一返回栈保持 |
| 推荐 / 热门 | `TvLazyColumn`、TV Material Surface/Card、稳定 Item FocusNode | 稳定项身份、起播不跳项、纯享恢复、倒计时随区域焦点灭活 |
| 推荐控制浮层 | TV Material Button/Surface、`TvFocusScope`、`TvBackHandler` | 模态焦点捕获、关闭回交宿主、按钮长按与单击互斥 |
| 频道专区 | `TvLazyColumn`、`TvLazyVerticalGrid`、TV Material Surface | 一级频道、二级频道、视频网格三区左右交接与返回层级保持 |
| 直播专区 | `TvLazyVerticalGrid`、TV Material Surface | 顶部首焦、响应式列数、触底分页与播放器跳转保持 |
| 追番 / 影视 | `TvLazyVerticalGrid`、TV Material Surface | 顶部首焦、海报网格、背景联动和分页加载保持 |
| 搜索 | TV Material 工具栏、`TvLazyRow`、带 header/footer 的 `TvLazyVerticalGrid` | 输入法宿主、热搜直达、三列结果、摘要、分页状态与首项落焦保持 |
| 普通 / 番剧 / 直播播放器 | `TvFocusable` 画面宿主、`TvIconButton`、`TvButton`、`TvFocusScope` | 视频画面首焦、控制栏交接、画质面板、选集抽屉和多级返回保持 |
| 个人中心与登录 | `TvTabRow`、`TvLazyVerticalGrid`、TV Material Button/Card | 二维码登录、退出确认、资产 Tab 与历史/收藏/追番网格保持 |
| 设置 | `TvLazyColumn`、`TvListItem` | 顶部首项落焦、动态 Debug/账号项、清晰度循环与提示保持 |
| 公共状态与分页 | `TvStatusView`、`TvSectionPagingView` | 真实错误/空状态重试、跨区域 Crossfade 与焦点恢复保持 |

### 7.1 有意保留的物理焦点宿主

页面级自动扫描中仅剩以下 `TvFocusable`，均不是旧交互残留：

1. 搜索 `TextField`：必须承接软键盘输入与 `select/enter/gameButtonA`。
2. 推荐、热门纯享态焦点接收器：必须直接接收上下切台与确定唤出控制层。
3. 普通、番剧、直播播放器画面：必须作为全屏视频首焦、控制层关闭后的自愈锚点和上下文菜单开关。

推荐/热门卡片、播放器控制栏、画质面板与选集抽屉仍保留持久 `FocusNode`，用于满足
Item FocusNode 不变性、模态当前项落焦和跨组件同步交接。它们统一由 TV Material 组件托管，
不再承担旧式卡片点击、按压视觉或分散返回拦截。

### 7.2 架构扫描结果

- `lib/features` 中裸 `ListView`、`GridView`、`CustomScrollView`、`SliverGrid` 与 `SliverList` 均为 0。
- 普通按钮、Icon 按钮、列表项、视频卡片、Tab、状态页和主要交互 Surface 已统一到 TV Material。
- 页面方向与区域交接统一使用 `TvFocusGroup`、稳定 Key、`TvFocusCoordinator` 和持久 Requester。
- 剩余 `GestureDetector` 仅用于播放器画面触控和关闭浮层的透明背景点击，不处理遥控器 D-Pad Action。

### 7.3 验证结果

- `flutter test`：158 项全部通过。
- Dart 项目分析：0 error、0 warning。
- 剩余 74 条 info 是 Flutter SDK 对 `package:material_ui/material_ui.dart` 的批量弃用提示，
  属于后续仓库级 `material_ui` 迁移，不影响本轮页面与焦点能力验收。
- 当次验证时没有运行中的 Flutter 应用，因此未执行 hot reload；代码已通过完整测试冷编译。
