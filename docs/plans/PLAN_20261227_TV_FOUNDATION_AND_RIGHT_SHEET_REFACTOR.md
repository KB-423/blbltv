---
name: TV 基础设施原语与播放器右侧内容区重构
description: 先提交动态改版与纯享返回修复，再完成 TvOverlaySurface、TvPassiveOverlay、TvRightSheetStack/TvQrDialog、TvKeyScope、TvOverscanClip、TvSplitFocusLayout 重构并收口播放器控制状态。
---

# PLAN_20261227_TV_FOUNDATION_AND_RIGHT_SHEET_REFACTOR

## 修改了什么

1. **Git 检查点提交**：
   - 将此前的动态页改版与纯享播放返回键修复完整提交为 `01444d6`。
2. **P0 — 交互/被动浮层原语与遗留死代码清理**：
   - 新增 [tv_overlay.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/core/tv_ui/foundation/tv_overlay.dart)（`TvOverlaySurface` 与 `TvPassiveOverlay`），并在 [tv_foundation.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/core/tv_ui/foundation/tv_foundation.dart) 导出。
   - `TvOverlaySurface` 在 `visible` 变为 `false` 的第 0 帧同步翻转内部 `ValueNotifier<bool>` 并通过 `TvOverlaySurface.isActiveOf(context)` 向下传播，彻底根治淡出期间旧 `TvFocusScope`/`TvBackHandler` 抢焦或吞返回键的问题。
   - `TvPassiveOverlay` 强制包含 `IgnorePointer` + `ExcludeFocus` + `ExcludeSemantics` + `AnimatedOpacity`（可选 `AnimatedSlide`）。
   - 将 `TvUgcPlayer`、`TvLivePlayer`、`TvUgcControlOverlay`、`TvHomeScreen`、`TvPopularScreen`、`TvHdrSwitchingOverlay`、`GlobalTvVideoSurface` 迁移至上述原语。
   - 删除 10 个 0 生产引用的旧版播放器遗留组件及其废弃测试（`test/quality_panel_test.dart`、`test/player_components_test.dart`、`test/part_drawer_test.dart`），并清理 `test/recommend_player_test.dart`、`test/live_player_test.dart` 中的过期引用。
3. **播放器右侧内容区通用组件抽取**：
   - 新增 [tv_right_sheet.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/core/tv_ui/material/tv_right_sheet.dart)（`TvRightOptionItem`、`TvRightOptionTile`、`TvRightOptionList`、`TvRightInfoCard`、`TvRightSheetFrame`、`TvRightSheetRoute.single`、`TvRightSheetStack<TSubPage>`、`TvQrDialog`），并在 [tv_material.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/core/tv_ui/material/tv_material.dart) 导出。
   - 将 [tv_ugc_right_option_stack.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/player/presentation/ugc/tv_ugc_right_option_stack.dart) 重构为基于 `TvRightSheetStack` / `TvRightOptionList` / `TvRightInfoCard` / `TvQrDialog` 的薄业务包装层，保留全部现有 `stableKey` 与对外 API。
   - 将 [tv_live_player.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/features/player/presentation/live/tv_live_player.dart) 的详情、画质、转发扫码全部迁移至 `TvRightSheetRoute.single` / `TvRightInfoCard` / `TvRightOptionList` / `TvQrDialog`，删除重复私有组件 `_LiveOptionRow` 与 `_LiveRightCloseButton`。
4. **P1 — 声明式按键作用域 `TvKeyScope`**：
   - 将 `isTvRouteCurrentInHierarchy` 下沉到 [tv_focus_scope.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/core/tv_focus/tv_focus_scope.dart)（支持 `listen` 参数），`tv_player_overlay_controller.dart` 直接复用。
   - 新增 [tv_key_scope.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/core/tv_focus/tv_key_scope.dart) 并在 [tv_focus.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/core/tv_focus/tv_focus.dart) 导出。
   - 迁移全部 5 处业务层 `HardwareKeyboard.instance.addHandler`（`tv_home_screen.dart`、`tv_popular_screen.dart`、`tv_ugc_player.dart`、`tv_ugc_control_overlay.dart`、`tv_live_player.dart`），并补充 `_UgcProgressBar` 失焦取消长按定时器监听。
5. **P2 — `TvOverscanClip` Token 化与双栏分屏焦点布局**：
   - 在 [tv_design_system.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/core/theme/tv_design_system.dart) 新增 `focusOverscanHorizontal`（`48.0`）与 `focusOverscanVertical`（`24.0`），并同步更新 `copyWith` 与 `lerp`。
   - 新增 [tv_overscan_clip.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/core/tv_ui/foundation/tv_overscan_clip.dart)，替换 `tv_lazy.dart` 中私有 `_TvVerticalOnlyClipper`。
   - 在 [tv_layout.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/lib/core/tv_ui/foundation/tv_layout.dart) 新增 `TvSplitFocusLayout` 及 `handoffToGroup`，迁移 `tv_channel_screen.dart`、`tv_dynamics_screen.dart`、`tv_dynamic_detail_screen.dart`。
6. **P3 — 播放器浮层控制状态收口**：
   - 移除 `PlayerNotifier`、`BangumiPlayerNotifier`、`LivePlayerNotifier` 中与 `TvPlayerOverlayController` 冲突的重复 `_hideControlsTimer`，以及 `PlayerNotifier` 中播放/快进快退副作用自动改写 `showControls` 的逻辑。
   - `TvMainShell._buildBackground` 中 `showRailScrim` 同步纳入 `playerOverlayProvider.hasAnyOverlay`，消除顶栏、角标与背景遮罩双源漂移。
7. **新增单元测试与 Widget 测试**：
   - 新增 [tv_foundation_primitives_test.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/test/tv_foundation_primitives_test.dart)，覆盖上述全部新增基础组件与原语。

## 为什么修改

此前推荐页返回键失效、透明 HUD 吞点击以及播放器右侧面板在 UGC/PGC 与直播间重复实现等问题，根源在于焦点域失活时机、被动浮层隔离、全局键盘监听、裁切常量与右侧浮层栈分散在业务层手写。通过沉淀为 `lib/core/tv_focus` 与 `lib/core/tv_ui` 中的统一原语并收口重复状态，后续新增页面或修改行为只需维护单一入口。

## 验证结果

- `flutter analyze`：**No issues found!**（2.1s）
- `flutter test --reporter compact`：**261 / 261 全部通过**（含新增 [tv_foundation_primitives_test.dart](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/test/tv_foundation_primitives_test.dart) 10/10 通过）
- 架构审计：
  - `rg -n "HardwareKeyboard.instance.addHandler" lib/`：仅保留 `lib/core/services/tv_focus_tracker.dart`、`lib/core/tv_focus/tv_key_scope.dart`、`lib/core/tv_focus/tv_focus_root.dart` 3 个核心文件，业务层 0 残留
  - `rg -n "Color\(0x" lib/features/`：NONE
  - `rg -n "features/" lib/core/`：NONE
- `flutter build apk --debug`：构建成功（`build/app/outputs/flutter-apk/app-debug.apk`，240M，8.6s）
- `flutter build apk --release`：构建成功（`build/app/outputs/flutter-apk/app-release.apk`，59.5MB，30.4s）
- `adb devices`：当前无已连接设备，未执行真机安装

## 遗留事项

- 联调阶段若发现 `TvLivePlayer` 或其他新业务接入右侧单层面板时误传 `maybePop()`，`TvRightSheetRoute.single` 与 `TvQrDialog` 现已内置 `_isClosing` 防重入保护；推荐调用方统一使用 `route.navigator?.pop()`。
- 若后续引入新的多栏页面或新的播放器右侧面板（如弹幕高级筛选、音频轨道切换），直接基于 `TvSplitFocusLayout` 与 `TvRightSheetStack` / `TvRightSheetRoute.single` 扩展，禁止手写重复 `HardwareKeyboard` 或右侧弹层模板代码。
