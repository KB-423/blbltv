---
name: Compose for TV 焦点与懒加载引擎根因修复
description: 修复 TvFocusRuntime 跨行候选框与懒加载回收复原缺陷，将 TvLazyListState 驱动状态与 TvFocusGroup 绑定，并清理业务页手写焦点补丁。
---

# Plan: Compose for TV 焦点与懒加载引擎根因修复

## 1. 问题与根因

在嵌套多行横向懒加载列表（如播放控制浮层推荐区、影视/搜索页等）中，用户执行「上下切行 → 左右移动若干卡片 → 再按上/下切行」时，反复出现焦点丢失或无法切回上一行的问题。

排查定位到移植 Jetpack Compose for TV 的核心引擎（`lib/core/tv_focus/` 与 `lib/core/tv_ui/foundation/tv_lazy.dart`）存在三处架构级缺陷：

1. **组候选框退化为单卡矩形**：`TvFocusRuntime._candidatesForGroup` 与 `_candidatesForScope` 之前仅用组内单个入口卡片的 `Rect` 代表整个 `TvFocusGroup`（`TvLazyRow`）。当用户在行 B 向右滚动多张卡片后按上/下键，由于目标行 A 的入口卡片 X 坐标与当前焦点的 X 轴错位，几何匹配直接失败导致跨行失焦。
2. **懒加载驱动对象与焦点记忆脱节**：外层/内层 `TvLazyListState` 本身常驻不被回收，但未与 `TvFocusGroup` / `TvFocusRuntime` 绑定。当记忆的子项滑出视口被 `ListView.builder` 回收后，运行时无法驱动列表滚动将其重新实例化（Materialize），导致回切时记忆失效。
3. **多层滚动嵌套可见性校验使用过期矩形**：`_ensureNodeVisible` 在向上遍历多层 `Scrollable` 祖先时，始终拿最内层卡片的 `nodeRect` 判断外层容器是否需要滚动，导致外层纵向列表未及时滚动露出行容器。

## 2. 修改内容

### 2.1 焦点与懒加载引擎核心
- [tv_focus_types.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/core/tv_focus/tv_focus_types.dart)：新增 `TvFocusMaterializeItemCallback`，并在 `TvFocusGroupController` 暴露 `focusMaterializeItem`。
- [tv_focus_group.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/core/tv_focus/tv_focus_group.dart)：为 `TvFocusGroup` 增加 `onMaterializeItem` 回调；新增 `TvLazyItemIndexScope`（`InheritedWidget`）向懒加载子项注入逻辑索引。
- [tv_focusable.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/core/tv_focus/tv_focusable.dart)：读取 `TvLazyItemIndexScope` 并通过独立字段 `lazyIndex` 上报至 `TvFocusRuntime`（不覆盖 `focusOrder`，避免干扰居中锁定滚动策略）。
- [tv_lazy.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/core/tv_ui/foundation/tv_lazy.dart)：
  - 为 `TvLazyColumn`、`TvLazyRow`、`TvLazyVerticalGrid`、`TvLazyHorizontalGrid` 统一接入 `onMaterializeItem`（调用常驻 `TvLazyListState.scrollToItem`）。
  - 通过 `_wrapLazyItem` 注入 `TvLazyItemIndexScope`，并使用私有 `_TvLazyItemKey` 代理原 `Key` 配合 `_wrapFindItemIndexCallback`，既保留头部裁剪防抖的 `findItemIndexCallback` 语义，又避免与业务卡片 Key 冲突。
- [tv_focus_runtime.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/core/tv_focus/tv_focus_runtime.dart)：
  - `_candidatesForGroup` / `_candidatesForScope` 优先采用组容器完整边界矩形 `_rectOf(child.node)`，并在具备 `focusMaterializeItem` 时允许跨行命中。
  - 新增 `_memoryIndexByGroup` 记录每个组的 `(stableKey + lazyIndex)`，在 `_focusGroupEntry` 中若记忆子项已被回收则通过 `focusMaterializeItem(rememberedIndex)` 驱动列表滚回并恢复落焦；新增 `focusGroupByKey` 与 `clearGroupMemory`。
  - 修复 `_ensureNodeVisible` 按当前层 `targetBox` 实时计算 `targetRect`。

### 2.2 业务页清理
- [tv_ugc_control_overlay.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/player/presentation/ugc/tv_ugc_control_overlay.dart)：移除手工维护的 `_cardNodes`、`_groupLastFocusedKey`、`_groupLastFocusedIndex` 以及 `SingleChildScrollView + Column` 绕过方案，恢复标准 `ListView.builder` + `TvLazyRow`，通过 `TvFocusRuntime.current?.focusGroupByKey(...)` 统一交由引擎记忆与复原焦点。

### 2.3 自动化测试
- [tv_compose_parity_upgrades_test.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/test/tv_compose_parity_upgrades_test.dart)：新增嵌套 `TvLazyColumn + TvLazyRow` 深度横向滚动后跨行切焦与记忆复原压力测试。

## 3. 验证结果

- `flutter test`：全部 **210 / 210** 项测试通过（包含 `home_feed_test`、`spec_003_autofocus_and_tab_resume_test`、`tv_ugc_player_test`、`nested_swimlane_focus_scroll_test` 与新增跨行压力测试）。
- Release APK 构建与真机安装（小米电视 `192.168.5.11:5555`）：验证通过（见下方执行结果）。
