---
name: PGC_PAID_MOVIE_QR_PURCHASE
description: 支持 PGC 付费电影试看（is_preview）检测、控制栏扫码购买入口、独立透明模态二维码购买弹窗与 2.5s 轮询自动解锁续播（方案 A）
---

# PLAN_20261226_PGC_PAID_MOVIE_QR_PURCHASE

## 1. 修改了什么

1. **接口常量与数据模型扩展**：
   - [api_constants.dart](../../lib/core/constants/api_constants.dart)：新增 `bangumiSeasonUserStatus = '/pgc/view/web/season/user/status'`。
   - [play_url_model.dart](../../lib/models/video/play_url_model.dart)：`VideoPlayInfo` 新增 `isPreview` 与 `previewStatus`。
   - [bangumi_episode_model.dart](../../lib/features/bangumi/data/models/bangumi_episode_model.dart)：新增 `shareUrl` 与 `link`。
   - 新增 [bangumi_pay_info.dart](../../lib/features/bangumi/data/models/bangumi_pay_info.dart)：解析 `payment` / `user_status` / `dialog` / `real_price` / `vip_info`，提供 `requiresSinglePurchase`、`isEntitled`、`priceSummary`、`actionLabel`、`mergeUserStatus`。
   - [bangumi_player_state.dart](../../lib/features/bangumi/presentation/providers/bangumi_player_state.dart)：新增 `isPreview`、`payInfo`、`showPurchaseDialog`、`isCheckingPurchase`、`purchaseStatusMessage`。
   - 通过 `dart run build_runner build` 重新生成对应 Freezed/JSON 代码。
2. **仓库层解析**：
   - [player_repository.dart](../../lib/features/player/data/repositories/player_repository.dart)：解析 `pgc/player/web/playurl` 返回的 `is_preview` 与 `status`。
   - [bangumi_repository.dart](../../lib/features/bangumi/data/repositories/bangumi_repository.dart)：`fetchSeasonPlayableContent` 返回 `payInfo`，新增 `fetchSeasonUserStatus(int seasonId)`。
3. **播放器状态机试看拦截、轮询与断点续播**：
   - [bangumi_player_provider.dart](../../lib/features/bangumi/presentation/providers/bangumi_player_provider.dart)：
     - 试看期（`isPreview == true`）并行拉取实时价格与弹窗文案；
     - 试看 6 分钟播完时拦截普通播完/连播，保存 `_previewResumePosition` 并弹出官方扫码购买弹窗；
     - 弹窗开启期间每 2.5 秒轮询 `user/status`（并提供手动 `checkPurchaseAndResume()` 入口）；
     - 检测到已购/有权益且重新拉取 `playurl` 返回 `isPreview == false` 后自动关闭弹窗并从试看断点续播完整正片。
4. **播放器 UI 与扫码购买模态路由**：
   - [tv_ugc_player_contract.dart](../../lib/features/player/presentation/ugc/tv_ugc_player_contract.dart)、[tv_ugc_player.dart](../../lib/features/player/presentation/ugc/tv_ugc_player.dart)、[tv_pgc_player.dart](../../lib/features/player/presentation/pgc/tv_pgc_player.dart)：透传 `isPreview`、`previewHint`、`purchaseActionLabel`、`onOpenPurchase`。
   - [tv_ugc_control_overlay.dart](../../lib/features/player/presentation/ugc/tv_ugc_control_overlay.dart)：左上角显示试看价格徽标，操作行首增加 `ugc.act.purchase` 圆形→胶囊购买按钮。
   - 新增 [tv_bangumi_purchase_dialog.dart](../../lib/features/bangumi/presentation/widgets/tv_bangumi_purchase_dialog.dart)：基于 `TvModalOverlayRoute` 与 `TvDesignSystem` Tokens 展示官方购片页二维码（`QrImageView`）、价格摘要、说明文案、轮询状态及「我已购买，立即刷新」「关闭」按钮（唯一 `autofocus: true`）。
   - [tv_bangumi_player_screen.dart](../../lib/features/bangumi/presentation/screens/tv_bangumi_player_screen.dart)：托管 `TvBangumiPurchaseDialog` 模态路由生命周期，并在试看静默态左下角显示轻量提示条。
5. **新增专项测试**：
   - [bangumi_purchase_flow_test.dart](../../test/bangumi_purchase_flow_test.dart)：覆盖单购电影（`ss41742`）与大会员专享（`ss41937`）模型解析、`is_preview` 解析、试看结束弹框 → 未支付提示 → 轮询检测到支付自动解锁续播、以及 `TvBangumiPurchaseDialog` 交互回归。

## 2. 为什么修改

B 站单点付费电影（如蜘蛛侠系列）在未购买时接口仅下发 6 分钟试看流（`is_preview: 1, status: 8`）。通过方案 A（官方页面二维码 + 实时轮询 `user/status` 自动解锁），在不逆向内部交易网关、零风控的前提下完整支持付费电影购买与无缝续播。

## 3. 验证结果与遗留事项

- `flutter analyze`：0 issues（`No issues found!`）。
- `flutter test`：261 / 261 全部通过（含新增 [bangumi_purchase_flow_test.dart](../../test/bangumi_purchase_flow_test.dart) 5 项回归测试）。
- `flutter build apk --debug`：构建通过（`build/app/outputs/flutter-apk/app-debug.apk`，203M）。
- `flutter build apk --release`：构建通过（`build/app/outputs/flutter-apk/app-release.apk`，59.3MB）。
- 真机安装：`adb devices` 当前无连接设备，待连接设备后安装 Release APK。
