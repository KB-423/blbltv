---
name: tv-compose-foundation-material-parity
description: 在业务页面保持不动的前提下，建立 Flutter 版 Compose Foundation 与 TV Material 能力层，并补齐焦点运行时 P1/P2 行为与综合测试。
---

# PLAN_20261204_TV_COMPOSE_FOUNDATION_MATERIAL_PARITY

## 为什么修改

1. 现有 `core/tv_focus` 已完成 P0，但 Compose Focus 的显式顺序、语义焦点、诊断与预测返回决策仍需补齐。
2. 项目目前缺少独立、可复用的 TV Foundation 层，页面容易继续直接拼装 `FocusNode`、`ListView`、`GestureDetector` 和基础动画。
3. TV Material 3 的交互状态、Surface、Button、Card、Tab、Carousel 尚无统一 Flutter 实现，无法通过 Theme/Defaults 统一焦点视觉与 D-Pad 行为。
4. 用户明确要求先建立预期文档，再完成代码与测试，且本轮不迁移已有业务页面。

## 修改计划

1. 扩展 Focus Runtime：
   - 增加显式 focusOrder。
   - 增加可访问性 Semantics。
   - 增加 diagnostics snapshot。
   - 增加预测返回决策结果。
2. 新增 `lib/core/tv_ui/foundation/`：
   - Modifier 与布局。
   - Clickable/CombinedClickable/Selectable/Toggleable。
   - Lazy List/Grid、ScrollState、Pager、AnimatedVisibility、Crossfade、Bring Into View。
3. 新增 `lib/core/tv_ui/material/`：
   - Theme、State 配置与 Defaults。
   - Surface、Button、Card、CardContainer、ListItem、TabRow、Carousel、Text。
4. 新增 Foundation/TV Material 独立测试：
   - 单元测试覆盖状态计算、Theme、Carousel 状态。
   - Widget 测试覆盖 D-Pad、长按、Lazy 滚动、Tab、Pager 和组件状态。
5. 不修改现有业务页面；完成后运行完整 `flutter test`、Dart MCP 分析与可用时的 hot reload。

## 实现结果

1. Focus P1/P2：
   - 增加 `focusOrder`、Semantics、Diagnostics snapshot 和预测返回三态决策。
2. Foundation：
   - 新增 `lib/core/tv_ui/foundation/`，包含 Modifier、布局、Clickable/CombinedClickable/Selectable/Toggleable、Lazy Column/Row/Grid、ScrollState、Horizontal/Vertical Pager、Visibility/Crossfade 和 BasicText。
3. TV Material：
   - 新增 `lib/core/tv_ui/material/`，包含 Theme、ColorScheme、Typography、Shapes、InteractionStyle、Surface、Button 变体、Card/Container 变体、ListItem、TabRow、Carousel 和 TvText。
4. 测试：
   - Focus 专项测试扩展到 20 项。
   - Foundation 专项测试 10 项。
   - TV Material 专项测试 9 项。
   - 完整工程测试套件 157 项通过。
   - 不修改任何现有业务页面。
   - Dart MCP 对 Focus、Foundation、TV Material 及其测试文件分析无错误。
   - DTD 已连接但当前没有运行中的 Flutter App，因此 hot reload 无法执行，需在下一次 Debug 启动后补做。
