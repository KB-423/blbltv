---
name: DYNAMICS_REDESIGN_AND_DETAIL
description: 改版关注动态页为「左 UP 筛选栏 + 右富媒体动态流」，新增全屏动态详情页（左文图画廊 + 全屏看图灯箱，右常驻只读评论区含排序与子回复），视频/转发视频直达播放器无评论
---

# PLAN_20261226_DYNAMICS_REDESIGN_AND_DETAIL

## 1. 修改了什么

1. **接口常量与数据模型**：
   - [api_constants.dart](../../lib/core/constants/api_constants.dart)：新增 `dynamicsPortal`、`dynamicsDetail`、`replyMainWbi`、`replyMainLegacy`。
   - [dynamic_feed_model.dart](../../lib/features/dynamics/data/models/dynamic_feed_model.dart)：
     - 新增 `DynamicUpPortalItem`；
     - `DynamicVideoAttachment` 支持 `seasonId` / `epId`；
     - `DynamicFeedItem` 新增 `originalItem`（递归解析 `orig`，限深 1 层防异常嵌套）、`commentIdStr`、`commentType` 及 `effectiveVideo`、`effectiveLive`、`effectiveImages`、`opensVideoPlayer`、`opensLivePlayer`、`opensDetailPage`、`resolvedCommentOid`、`resolvedCommentType`。
   - 新增 [dynamic_comment_model.dart](../../lib/features/dynamics/data/models/dynamic_comment_model.dart)：`DynamicCommentSort`（最热/最新）、`DynamicCommentItem`（含内联 2~3 条热门子回复）、`DynamicCommentPage`。
   - 通过 `dart run build_runner build` 重新生成 Freezed 代码。
2. **仓库、Provider 与路由**：
   - [dynamics_repository.dart](../../lib/features/dynamics/data/repositories/dynamics_repository.dart)：`fetchFollowingDynamics` 支持 `host_mid` 过滤；新增 `fetchPortalUpList`、`fetchDynamicDetail`、`fetchComments`（优先 WBI，失败/风控降级 legacy `/x/v2/reply/main`）。
   - [dynamics_provider.dart](../../lib/features/dynamics/presentation/providers/dynamics_provider.dart)：新增 `upList`、`selectedHostMid`、`isSwitchingUp` 与 `selectUp(int?)`。
   - 新增 [dynamic_detail_provider.dart](../../lib/features/dynamics/presentation/providers/dynamic_detail_provider.dart)：详情补全、评论排序切换、自动分页与请求代数防竞态。
   - [route_paths.dart](../../lib/router/route_paths.dart)、[app_router.dart](../../lib/router/app_router.dart)、[main.dart](../../lib/main.dart)：注册独立根路由 `/dynamics/detail/:id` 并加入失焦自愈排除列表。
3. **动态列表页改版**（[tv_dynamics_screen.dart](../../lib/features/dynamics/presentation/screens/tv_dynamics_screen.dart)）：
   - 左侧新增关注 UP 主筛选栏（`全部关注` + 关注 UP 头像/更新红点/昵称），左右方向键与右侧动态流无缝切焦；
   - 右侧强化多媒体卡片预览（视频/番剧/直播 16:9 封面与播放量/时长角标、图文/转发图文 1~3 图条带与 `+N` 溢出徽标、转发引用框）；
   - 点击分流：视频/番剧/直播（含转发）直达统一播放器（无评论）；文字/图文/专栏/转发非视频跳转独立全屏详情页。
4. **独立全屏动态详情页与看图灯箱**（[tv_dynamic_detail_screen.dart](../../lib/features/dynamics/presentation/screens/tv_dynamic_detail_screen.dart)）：
   - 左侧 62%：完整正文、话题、专栏标题、转发原动态卡片、多图画廊（按 OK 进 `TvDynamicImageLightbox` 模态路由全屏看图，左右切换，返回恢复原图焦点）。
   - 右侧 38%：常驻**只读**评论区（零回复输入框与回复按钮），支持「最热 / 最新」排序切换、自动分页加载更多、每条主评论内联 2~3 条热门子回复及评论图片预览。
5. **测试与文档**：
   - 更新 [dynamics_repository_test.dart](../../test/dynamics_repository_test.dart)、[dynamics_screen_test.dart](../../test/dynamics_screen_test.dart)；
   - 新增 [dynamic_detail_screen_test.dart](../../test/dynamic_detail_screen_test.dart)；
   - 更新 [SPEC_FOLLOWING_DYNAMICS_TV.md](../specs/SPEC_FOLLOWING_DYNAMICS_TV.md)。

## 2. 为什么修改

原有动态页仅支持纯文字/图文原位展开，多媒体展示较弱且无法查看完整图文与评论。改版后提供接近官方大屏的左侧 UP 筛选、富媒体预览、独立详情页、全屏看图及只读侧边评论区，同时保持视频类内容直达播放器（无评论）的纯净观看体验。

## 3. 验证结果与遗留事项

- `flutter analyze`：0 issues（`No issues found!`）。
- `flutter test`：265 / 265 全部通过（含 [dynamics_repository_test.dart](../../test/dynamics_repository_test.dart)、[dynamics_screen_test.dart](../../test/dynamics_screen_test.dart) 与新增 [dynamic_detail_screen_test.dart](../../test/dynamic_detail_screen_test.dart)）。
- `flutter build apk --debug`：构建通过（`build/app/outputs/flutter-apk/app-debug.apk`，203M）。
- `flutter build apk --release`：构建通过（`build/app/outputs/flutter-apk/app-release.apk`，59.5MB）。
- 真机安装：`adb devices` 当前无连接设备，待连接设备后安装 Release APK。
