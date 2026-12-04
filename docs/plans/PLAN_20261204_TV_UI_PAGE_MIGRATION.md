---
name: tv-ui-page-migration
description: 将旧有大屏页面迁移到已对齐的 TV Focus Runtime、Foundation 与 TV Material 组件，保留业务协议并逐步消灭页面私有焦点与裸交互实现。
---

# PLAN_20261204_TV_UI_PAGE_MIGRATION

## 为什么修改

1. Focus Runtime、Foundation 与 TV Material 已通过独立测试，但业务页面仍存在重复 FocusNode、手工按钮样式、裸 GestureDetector 与手写 Grid/List 焦点逻辑。
2. 若不迁移页面，新能力层无法获得真实业务回归，页面也会继续形成第二套交互实现。
3. 迁移必须分批进行，避免同时改动播放器协议、网络层和 UI 基础组件导致故障难以定位。

## 修改计划

1. 先迁移公共组件和 Shell：`TvStatusView`、顶栏、分类栏、导航和主壳。
2. 再迁移推荐/热门卡片、视频栏和控制浮层。
3. 接着迁移频道、直播、番剧、搜索网格。
4. 最后迁移播放器控制与用户/设置页面。
5. 每批迁移后运行对应模块测试，最终执行完整 `flutter test`、Dart MCP 分析与 hot reload。

## 第一批实现结果

1. 公共状态与分页：
   - `TvStatusView` 使用 TV Material Button。
   - `TvSectionPagingView` 使用 `TvCrossfade`。
2. Shell 与导航：
   - 顶栏操作使用 `TvButton`，分类 Tab 使用 `TvTab`。
   - 侧边导航使用 `TvLazyColumn + TvMaterialInteractiveSurface`，`NavRailFocusService` 新增 Requester 支持。
3. 视频展示：
   - 推荐/热门卡片、通用视频卡、直播卡、番剧卡迁移到 TV Material Surface/Card 风格。
4. 设置、用户与播放器：
   - 设置项使用 `TvListItem`。
   - 个人中心入口使用 `TvButton`，资产 Tab 使用 `TvTabRow`。
   - 播放器 Play/Pause 与 QuickSeek 使用 `TvIconButton`。
5. 验证：
   - 完整 `flutter test` 157 项通过。
   - 第一批迁移不改变现有业务协议与页面状态。
6. 第二批补充：
   - 搜索清除/提交/热搜迁移为 TV Material Button。
   - 频道一级/二级分类迁移为 TV Material Surface。
   - 用户退出、确认和二维码刷新迁移为 TV Material Button。

## 最终批次实现结果

1. 搜索页：
   - 搜索结果从页面私有 `CustomScrollView + SliverGrid` 切换到 `TvLazyVerticalGrid`。
   - 为 Foundation 垂直网格补齐 header/footer 插槽，用于搜索摘要、加载更多与结束提示。
   - 保留三列比例、间距、触底加载、首项自动落焦与播放器路由。
2. 设置页：
   - 从裸 `ListView` 切换到 `TvLazyColumn`。
   - Debug HDR 与登录账号条件项继续按真实 Riverpod 状态动态构建。
   - 首个设置项默认落焦，清晰度循环与提示行为保持不变。
3. 用户内容与播放器：
   - 历史、收藏、追番统一使用共享 `TvUserMediaCard + TvLazyVerticalGrid`。
   - 推荐控制浮层、画质面板、选集抽屉、播放器头部和控制按钮统一 TV Material 外观与焦点契约。
4. 代码整洁：
   - 清理播放器与测试中的 3 个未使用 import。
   - 页面业务协议、网络层、Riverpod 状态机、路由和播放器内核未改动。
5. 验证：
   - `flutter test` 158 项通过。
   - Dart 分析 0 error / 0 warning；74 条 info 为仓库级 Flutter Material SDK 迁移提示。
   - 业务页面裸 List/Grid/CustomScrollView 扫描结果为 0。
   - 当前无运行中的 Flutter 应用，无法执行 hot reload；完整测试已完成冷编译验证。

## 后续边界

页面迁移目标已完成。后续若继续技术演进，可单独规划 Flutter SDK 的 `material_ui` 包迁移，
以及将播放器/导轨中为物理事件和稳定恢复保留的 FocusNode 进一步统一到 Requester 内部实现。
这两项不属于本轮页面重构的遗留阻塞。
