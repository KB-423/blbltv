import 'package:flutter/material.dart';

import '../core/theme/tv_design_system.dart';
import '../core/tv_ui/tv_ui.dart';

/// TV loading state with a quiet ambient surface.
class TvLoadingView extends StatelessWidget {
  final String message;

  const TvLoadingView({super.key, this.message = '正在加载中...'});

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    return Center(
      child: Semantics(
        liveRegion: true,
        label: message,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 44,
              height: 44,
              child: CircularProgressIndicator(
                strokeWidth: 3,
                valueColor: AlwaysStoppedAnimation<Color>(tokens.accentCool),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: tokens.textSecondary, fontSize: 15),
            ),
          ],
        ),
      ),
    );
  }
}

/// TV error state with a measured surface and a single retry action.
class TvErrorView extends StatelessWidget {
  final String error;
  final VoidCallback onRetry;

  const TvErrorView({super.key, required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    return Center(
      child: _StatusPanel(
        icon: Icons.wifi_off_rounded,
        iconColor: tokens.danger,
        title: '内容暂时不可用',
        message: error,
        action: TvButton(
          stableKey: 'status.error.retry',
          autofocus: true,
          onClick: onRetry,
          leading: const Icon(Icons.refresh_rounded, size: 19),
          child: const Text('重新加载'),
        ),
      ),
    );
  }
}

/// TV empty state with an optional refresh action.
class TvEmptyView extends StatelessWidget {
  final String message;
  final VoidCallback? onRefresh;

  const TvEmptyView({super.key, this.message = '暂无内容', this.onRefresh});

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    return Center(
      child: _StatusPanel(
        icon: Icons.video_library_outlined,
        iconColor: tokens.textMuted,
        title: message,
        message: '这里还没有可展示的内容',
        action: onRefresh == null
            ? null
            : TvButton(
                stableKey: 'status.empty.refresh',
                variant: TvButtonVariant.outlined,
                autofocus: true,
                onClick: onRefresh,
                leading: const Icon(Icons.refresh_rounded, size: 18),
                child: const Text('刷新'),
              ),
      ),
    );
  }
}

class _StatusPanel extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String message;
  final Widget? action;

  const _StatusPanel({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.message,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    return Container(
      constraints: const BoxConstraints(maxWidth: 560),
      padding: const EdgeInsetsDirectional.fromSTEB(34, 30, 34, 30),
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          tokens.glassStrong,
          tokens.canvas.withValues(alpha: 0.34),
        ),
        borderRadius: tokens.panelRadius,
        border: Border.all(color: tokens.hairline),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: Color.alphaBlend(
                iconColor.withValues(alpha: 0.13),
                tokens.glass,
              ),
              borderRadius: tokens.cardRadius,
              border: Border.all(color: iconColor.withValues(alpha: 0.26)),
            ),
            child: Icon(icon, color: iconColor, size: 28),
          ),
          const SizedBox(height: 18),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: tokens.textPrimary,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 9),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: tokens.textSecondary,
              fontSize: 14,
              height: 1.45,
            ),
          ),
          if (action != null) ...[const SizedBox(height: 22), action!],
        ],
      ),
    );
  }
}
