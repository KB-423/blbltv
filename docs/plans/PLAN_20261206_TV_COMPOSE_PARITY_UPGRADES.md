---
name: Jetpack Compose for TV Parity Upgrades
description: Complete all 5 audited Compose-for-TV parity gaps across TvFocusRuntime, TvFocusGroup, TvLazyColumn/Row, TvTabRow, and TvClickableSurface.
---

# 实施记录：TV 基础组件与焦点运行时 Jetpack Compose for TV 对齐补全

## 1. 修改内容

1. **嵌套懒加载越界滚动寻焦**（`lib/core/tv_focus/tv_focus_runtime.dart`）：
   - `_tryScrollAndFocusNext()` 新增 `ownerGroup` 约束并在 `_handleGroupBoundary()` 的 `TvEdgeBehavior.leave` 冒泡路径上支持外层父 Group 越界滚动，确保 `TvLazyRow` 嵌套在 `TvLazyColumn` 中时，横向越界由内层行处理、纵向越界由外层列自动建项并落焦。
2. **消除 `TvFocusGroup` 重建注销抖动**（`lib/core/tv_focus/tv_focus_group.dart`）：
   - `didUpdateWidget()` 仅在 `stableKey` 或 `id` 真正变化时才重新注册，避免父页面状态刷新导致所有 Group 反复注销与重注册。
3. **Pivot 焦点对齐滚动与 `TvLazyColumn` header/footer**（`lib/core/tv_focus/tv_focus_types.dart`、`lib/core/tv_focus/tv_focus_runtime.dart`、`lib/core/tv_ui/foundation/tv_lazy.dart`）：
   - 新增 `TvLazyFocusAlignment.pivot` 与 `pivotFraction`，在 `TvFocusRuntime._ensureNodeVisible()` 中按 Group 声明的 pivot 锚点平滑滚动（220ms `easeOutCubic`），无需固定 `estimatedItemExtent`。
   - 补齐 `TvLazyColumn` 的 `header`/`footer` 渲染（使用 `CustomScrollView` + `SliverList.separated`）。
4. **`TvTabRow` / `TvTab` 对齐 Compose TV Material 3**（`lib/core/tv_ui/material/tv_material_tab.dart`）：
   - `TvTab` 改由 `TvMaterialInteractiveSurface` + `TvTabDefaults` 驱动；
   - `TvTabRow` 新增 `enter: TvEnterBehavior.entry` + `entryRequester` 指向当前 `selectedIndex`、`focusOrder` 显式顺序以及横向 `SingleChildScrollView` 溢出保护。
5. **业务海报卡统一收口至 `TvClickableSurface` + Pivot 滚动**：
   - `lib/core/tv_ui/material/tv_material_surface.dart`（为 `TvClickableSurface` 补充 `onFocusChange`、`style`）；
   - `lib/features/bangumi/presentation/screens/tv_cinema_screen.dart` 与 `lib/features/search/presentation/screens/tv_search_screen.dart` 切换至 `TvClickableSurface` 与 `TvLazyFocusAlignment.pivot`。
6. **自动化回归测试**（`test/tv_compose_parity_upgrades_test.dart`）：
   - 覆盖嵌套泳道越界建项 + Pivot 等步长滚动、`TvLazyColumn` header/footer、`TvTabRow` 选中态入场与父重建稳定性。

## 2. 验证结果

- `flutter test`：全量测试通过（含 3 项新增 Compose TV 对齐专项测试）。
- `flutter build apk --release`：产出签名 Release APK 并在小米电视真机（`192.168.5.7:5555`）实测通过。
