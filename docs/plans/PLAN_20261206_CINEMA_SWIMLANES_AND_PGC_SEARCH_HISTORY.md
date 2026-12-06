---
name: Cinema Swimlanes & PGC Search/History Support
description: Add top-bar 影视 (Cinema) multi-row category swimlane hub and support movies/TV shows/bangumi (PGC) in both Search and Watch History.
---

# 实施记录：影视多分类泳道页与搜索/历史 PGC 影视补全（方案 B）

## 1. 修改内容

### 1.1 观看历史支持电影、电视剧、纪录片与番剧（PGC）
- **`lib/models/user/user_history_model.dart`**（及 Freezed/JSON 生成文件）：
  - 新增 `business`（如 `archive` / `pgc`）、`seasonId`（来自 `kid` / `history.oid`）、`epId`（来自 `history.epid`）字段解析。
- **`lib/features/user/data/repositories/user_repository.dart`**：
  - 放行 `item.business == 'pgc' && item.seasonId > 0`，不再因 `bvid` 为空而丢弃影视与番剧观看记录。
- **`lib/features/user/presentation/widgets/tv_history_tab.dart`**：
  - 为 PGC 条目使用稳定焦点键 `pgc_${seasonId}_${epId}`；点击 PGC 记录时跳转 `RoutePaths.bangumiPlayerWithSeasonId(item.seasonId)`。

### 1.2 搜索支持影视与番剧（`media_ft` + `media_bangumi`）
- **`lib/features/search/data/repositories/search_repository.dart`**：
  - 新增 `searchPgcMedia(keyword)`，并行请求 `/x/web-interface/wbi/search/type` 的 `media_ft`（电影/电视剧/纪录片/综艺）与 `media_bangumi`（番剧/国创），自动清洗 `<em>` 高亮标签并按 `season_id` 去重。
- **`lib/features/search/presentation/providers/search_state.dart` / `search_provider.dart`**：
  - 新增 `pgcItems` 状态字段，与 `searchVideos` 并行加载。
- **`lib/features/search/presentation/screens/tv_search_screen.dart`**：
  - 当 `pgcItems` 非空时，在普通视频网格上方展示横向「影视 / 番剧」海报泳道，点击直达影视/番剧播放器。

### 1.3 顶栏新增「影视」分类与多行分类泳道大厅（方案 B）
- **`lib/core/constants/api_constants.dart`**：
  - 新增 `/pgc/season/index/condition` 常量，用于动态拉取各影视大类的官方题材分类（`style_id`）。
- **`lib/features/bangumi/data/repositories/bangumi_repository.dart`**：
  - 新增 `fetchSeasonIndex({seasonType, order, styleId, page, pageSize})` 与 `fetchStyleFilters({seasonType})`。
- **`lib/features/bangumi/presentation/providers/cinema_provider.dart`**：
  - 新增 `CinemaTab`（全部影视 / 电影 / 电视剧 / 纪录片 / 综艺）、`CinemaShelf`、`CinemaNotifier`：
    - 「全部影视」并行聚合当前热播与高分推荐（电影、电视剧、纪录片、综艺）；
    - 「电影」「电视剧」「纪录片」「综艺」聚合「当前热播」「高分口碑」及官方接口动态返回的多个热门题材分类泳道。
- **`lib/features/bangumi/presentation/screens/tv_cinema_screen.dart`**：
  - 采用顶部分类 Tab（`TvTabRow`）+ 纵向多行横向海报泳道（`TvLazyColumn` + `TvLazyRow`）的大屏布局，支持焦点记忆、顶栏下沉自动缩略与点击直达播放器。
- **路由与顶栏焦点 wiring**：
  - `lib/router/route_paths.dart`、`lib/router/app_router.dart`、`lib/core/tv_focus/tv_focus_id.dart`、`lib/features/main/presentation/providers/nav_rail_focus_provider.dart`、`lib/features/main/presentation/widgets/tv_top_bar.dart`、`lib/features/main/presentation/screens/tv_main_shell.dart`、`lib/main.dart`。
  - 顶栏主导航增加 `影视` 入口并包裹横向可滚容器以兼容窄视口测试布局。

### 1.4 修复嵌套泳道（`TvLazyRow` 嵌套在 `TvLazyColumn` 中）上下切行时外层纵向 offset 不回滚
- **`lib/core/tv_focus/tv_focus_runtime.dart`**：
  - 修复 `_ensureNodeVisible(FocusNode)` 仅检查最近一层 `Scrollable`（横向行）即提前返回的问题：改为沿祖先链逐层检查所有嵌套 `Scrollable`，并以当前内层 `Scrollable` 的 `RenderBox` 作为外层 `Scrollable.position.ensureVisible` 的目标对象，确保从下一行向上回到上一行的第 2 张及更右卡片时，外层纵向列表立即同步滚动回可见位置，且不打乱横向行的既有偏移。
- **`test/nested_swimlane_focus_scroll_test.dart`**：
  - 新增回归测试，覆盖“第 0 行右移至第 2 张卡片 -> 下移两行触发纵向滚动 -> 上移返回第 0 行（焦点仍在第 2 张卡片）-> 断言外层纵向 offset 立即回滚”。

## 2. 修改原因

1. Bilibili 历史接口 `/x/web-interface/history/cursor?type=all` 返回的影视/番剧记录 `history.business == "pgc"` 且 `bvid` 为空，原过滤逻辑 `bvid.isNotEmpty` 导致所有电影、电视剧、番剧历史被静默过滤。
2. Bilibili 搜索接口将普通视频（`video`）、影视（`media_ft`）和番剧（`media_bangumi`）拆分，原实现仅请求 `search_type=video`，导致搜索电影/电视剧时无法看到正片入口。
3. 大屏端用户浏览电影/电视剧需要独立的「影视」入口以及按热播、高分与题材分行的横向海报泳道布局，避免将顶栏切得过碎，同时满足快速发现与分类浏览需求。

## 3. 验证结果

- `flutter test`：**197 / 197** 全部通过。
- `flutter build apk --release`：成功产出签名 Release APK（`build/app/outputs/flutter-apk/app-release.apk`）。
- 小米电视真机（`192.168.5.7:5555`）实测验证：
  - 顶栏「影视」Tab 正常显示与落焦，下移依次进入子分类 Tab 与多行分类海报泳道（`当前热播 · 电影`、`当前热播 · 电视剧`、`高分推荐 · 电影` 等），下沉焦点时顶栏自动缩略为头像+时间胶囊；
  - 点击影视海报正常拉起 4K 影视/番剧播放器；
  - 播放后进入「历史」，`观看历史` 立即显示刚才观看的 PGC 剧集（含进度条与时间戳）；
  - 「搜索」输入关键词（如 `jojo`），结果页顶部正确呈现横向「影视 / 番剧」海报泳道及下方普通视频网格。
