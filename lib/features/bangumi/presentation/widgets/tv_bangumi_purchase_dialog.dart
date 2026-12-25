import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../core/theme/tv_design_system.dart';
import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../core/tv_ui/tv_ui.dart';
import '../providers/bangumi_player_provider.dart';

/// PGC 付费影片官方扫码购买弹窗（独立透明模态路由）。
///
/// 展示官方详情/实时状态接口返回的定价与说明文案，二维码指向 B 站官方购片页；
/// 弹窗开启期间由 [BangumiPlayerNotifier] 后台轮询 `user/status`，
/// 付款生效后自动解锁完整正片并从试看断点续播。
class TvBangumiPurchaseDialog extends ConsumerWidget {
  final int seasonId;
  final VoidCallback onClose;
  final Future<void> Function() onRefresh;

  const TvBangumiPurchaseDialog({
    super.key,
    required this.seasonId,
    required this.onClose,
    required this.onRefresh,
  });

  static TvModalOverlayRoute<void> buildRoute({
    required int seasonId,
    required VoidCallback onClose,
    required Future<void> Function() onRefresh,
  }) {
    return TvModalOverlayRoute<void>(
      scopeKey: 'bangumi.purchase.qr',
      overlayBarrierColor: Colors.black.withValues(alpha: 0.72),
      slideBeginOffset: Offset.zero,
      onMenuClose: onClose,
      settings: const RouteSettings(name: '/bangumi/purchase_qr'),
      builder: (_) => TvBangumiPurchaseDialog(
        seasonId: seasonId,
        onClose: onClose,
        onRefresh: onRefresh,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = TvDesignSystem.of(context);
    final state = ref.watch(bangumiPlayerProvider(seasonId));
    final payInfo = state.payInfo;

    final purchaseUrl = (payInfo?.purchaseUrl.isNotEmpty ?? false)
        ? payInfo!.purchaseUrl
        : 'https://www.bilibili.com/bangumi/play/ss$seasonId';
    final dialogTitle = (payInfo?.dialogTitle.isNotEmpty ?? false)
        ? payInfo!.dialogTitle
        : '应版权方要求本片需付费购买';
    final dialogDesc = payInfo?.dialogDesc ?? '';
    final priceSummary = payInfo?.priceSummary ?? '大会员专享';
    final statusMessage = state.purchaseStatusMessage ?? '等待支付确认中...';

    return TvBackHandler(
      enabled: true,
      onBack: onClose,
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 720),
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: tokens.surfaceRaised.withValues(alpha: 0.96),
            borderRadius: tokens.panelRadius,
            border: Border.all(color: tokens.hairline),
            boxShadow: [
              BoxShadow(
                color: tokens.shadow.withValues(alpha: 0.68),
                blurRadius: 36,
                offset: const Offset(0, 16),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // 左侧：官方购片页二维码
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: tokens.focusFill,
                      borderRadius: tokens.cardRadius,
                    ),
                    child: QrImageView(
                      data: purchaseUrl,
                      version: QrVersions.auto,
                      size: 184,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '手机哔哩哔哩 App 扫码购买',
                    style: TextStyle(
                      color: tokens.textSecondary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 28),
              // 右侧：影片信息、价格、轮询状态与遥控器操作
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (state.seasonTitle.isNotEmpty)
                      Text(
                        state.seasonTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: tokens.textPrimary,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    const SizedBox(height: 8),
                    Text(
                      dialogTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: tokens.textPrimary.withValues(alpha: 0.9),
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: tokens.warning.withValues(alpha: 0.16),
                            borderRadius: tokens.pillRadius,
                            border: Border.all(
                              color: tokens.warning.withValues(alpha: 0.45),
                            ),
                          ),
                          child: Text(
                            priceSummary,
                            style: TextStyle(
                              color: tokens.warning,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (dialogDesc.isNotEmpty)
                          Text(
                            dialogDesc,
                            style: TextStyle(
                              color: tokens.textSecondary,
                              fontSize: 12.5,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (state.isCheckingPurchase)
                          Padding(
                            padding: const EdgeInsetsDirectional.only(end: 8),
                            child: SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  tokens.accent,
                                ),
                              ),
                            ),
                          ),
                        Flexible(
                          child: Text(
                            statusMessage,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: tokens.textMuted,
                              fontSize: 12.5,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    TvFocusGroup(
                      stableKey: 'bangumi.purchase.actions',
                      horizontalEdge: TvEdgeBehavior.stop,
                      verticalEdge: TvEdgeBehavior.stop,
                      child: Wrap(
                        spacing: 12,
                        runSpacing: 10,
                        children: [
                          TvButton(
                            stableKey: 'bangumi.purchase.refresh',
                            autofocus: true,
                            onClick: state.isCheckingPurchase
                                ? null
                                : () => onRefresh(),
                            child: Text(
                              state.isCheckingPurchase
                                  ? '正在刷新...'
                                  : '我已购买，立即刷新',
                            ),
                          ),
                          TvOutlinedButton(
                            stableKey: 'bangumi.purchase.close',
                            onClick: onClose,
                            child: const Text('关闭'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
