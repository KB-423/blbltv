---
name: TV_LAZY_HORIZONTAL_OVERSCAN_CLIP
description: 将 TvLazyColumn 与 TvLazyVerticalGrid 改为仅纵向裁切（横向预留 48px 焦点放大与辉光余量），彻底解决历史记录及其他全站列表/网格卡片获焦放大左右被裁切的问题
---

# PLAN_20261220_TV_LAZY_HORIZONTAL_OVERSCAN_CLIP

## 1. 修改了什么

1. **公共容器层与顶栏解除辉光硬裁切**（[tv_lazy.dart](../../lib/core/tv_ui/foundation/tv_lazy.dart)、[tv_main_shell.dart](../../lib/features/main/presentation/screens/tv_main_shell.dart)、[tv_recommend_rail.dart](../../lib/features/home/presentation/widgets/tv_recommend_rail.dart)、[tv_popular_rail.dart](../../lib/features/popular/presentation/widgets/tv_popular_rail.dart)）：
   - `TvMainShell` 顶栏在展开态（`!isHidden`）设为 `Clip.none`，仅在收起隐藏态启用裁切，顶栏 Tab 辉光完整溢出显示。
   - 推荐/热门导轨移除 `topFadeExtent`（移除 `ShaderMask` 的 `saveLayer` 强制边界裁切），导轨卡片辉光四周完整显示。
   - `_TvVerticalOnlyClipper` 支持 `horizontalOverscan: 48`、`bottomOverscan: 24`，顶部按 `(spacing - contentPadding.top).clamp(0, 24)` 自动外扩，同时确保滚出的上一行不露头、首行辉光自由向上溢出；历史记录列表 `spacing` 调至 `22` 匹配 `12px` 顶部外扩。
2. **克制全宽列表行获焦缩放**（[tv_material_card.dart](../../lib/core/tv_ui/material/tv_material_card.dart)、[tv_history_tab.dart](../../lib/features/user/presentation/widgets/tv_history_tab.dart)）：
   - `TvCardDefaults.style` 支持可选 `focusScale` 覆盖参数，历史记录全宽列表行设为 `1.015`，视觉上更克制且不越出安全边距。
3. **测试同步**（[row_start_scroll_regression_test.dart](../../test/row_start_scroll_regression_test.dart)）：
   - 更新裁切断言校验外层 `ClipRect` 存在，保持追番/影视像素级对齐验证。

## 2. 为什么修改

此前 `TvLazyFocusAlignment.start` 对列表容器施加四边 `Clip.hardEdge`，导致历史记录等全宽卡片获焦放大时左右边缘被容器硬裁切；通过下沉到共享 `TvLazy` 容器彻底解决全站所有列表与网格的同类问题。

## 3. 验证结果与遗留事项

- `flutter analyze`：0 issues。
- `flutter test`：250 / 250 全部通过。
- `flutter build apk --release`：构建通过（59.3 MB）。
- 真机部署：已安装并拉起至 Android TV（`192.168.5.17:5555`）。
- 遗留事项：无。
