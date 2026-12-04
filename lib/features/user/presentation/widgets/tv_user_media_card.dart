import 'package:flutter/material.dart';

import '../../../../core/theme/tv_design_system.dart';
import '../../../../core/tv_ui/tv_ui.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../widgets/tv_image.dart';

class TvUserMediaCard extends StatelessWidget {
  final String stableKey;
  final String coverUrl;
  final String title;
  final String subtitle;
  final String? badgeText;
  final int durationSeconds;
  final double progress;
  final double aspectRatio;
  final bool autofocus;
  final FocusNode? focusNode;
  final VoidCallback? onClick;
  final ValueChanged<bool>? onFocusChange;

  const TvUserMediaCard({
    super.key,
    required this.stableKey,
    required this.coverUrl,
    required this.title,
    required this.subtitle,
    this.badgeText,
    this.durationSeconds = 0,
    this.progress = 0,
    this.aspectRatio = 16 / 9,
    this.autofocus = false,
    this.focusNode,
    this.onClick,
    this.onFocusChange,
  });

  @override
  Widget build(BuildContext context) {
    return TvCard(
      stableKey: stableKey,
      focusNode: focusNode,
      autofocus: autofocus,
      onClick: onClick,
      onFocusChange: onFocusChange,
      semanticLabel: title,
      child: _TvUserMediaCardContent(
        coverUrl: coverUrl,
        title: title,
        subtitle: subtitle,
        badgeText: badgeText,
        durationSeconds: durationSeconds,
        progress: progress,
        aspectRatio: aspectRatio,
      ),
    );
  }
}

class _TvUserMediaCardContent extends StatelessWidget {
  const _TvUserMediaCardContent({
    required this.coverUrl,
    required this.title,
    required this.subtitle,
    required this.badgeText,
    required this.durationSeconds,
    required this.progress,
    required this.aspectRatio,
  });

  final String coverUrl;
  final String title;
  final String subtitle;
  final String? badgeText;
  final int durationSeconds;
  final double progress;
  final double aspectRatio;

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final normalizedProgress = progress.clamp(0.0, 1.0);
    final titleColor = TvInteractiveContent.color(
      context,
      idle: tokens.textPrimary,
      focused: tokens.canvas,
      selected: tokens.textPrimary,
    );
    final supportingColor = TvInteractiveContent.color(
      context,
      idle: tokens.textSecondary,
      focused: Color.alphaBlend(
        tokens.textMuted.withValues(alpha: 0.56),
        tokens.canvas,
      ),
      selected: tokens.textSecondary,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AspectRatio(
          aspectRatio: aspectRatio,
          child: Stack(
            fit: StackFit.expand,
            children: [
              TvImage(imageUrl: coverUrl, fit: BoxFit.cover),
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        tokens.canvas.withValues(alpha: 0.76),
                      ],
                      stops: const [0.58, 1.0],
                    ),
                  ),
                ),
              ),
              if (badgeText != null && badgeText!.isNotEmpty)
                Positioned(
                  top: 8,
                  right: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: tokens.canvas.withValues(alpha: 0.78),
                      borderRadius: tokens.pillRadius,
                    ),
                    child: Text(
                      badgeText!,
                      style: TextStyle(
                        color: tokens.warning,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              if (durationSeconds > 0)
                Positioned(
                  right: 10,
                  bottom: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: tokens.canvas.withValues(alpha: 0.78),
                      borderRadius: tokens.pillRadius,
                    ),
                    child: Text(
                      Formatters.formatDuration(durationSeconds),
                      style: TextStyle(
                        color: tokens.textPrimary,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              if (normalizedProgress > 0)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(
                    height: 3.5,
                    color: tokens.hairline,
                    child: FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: normalizedProgress,
                      child: DecoratedBox(
                        decoration: BoxDecoration(gradient: tokens.brandGlow),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: titleColor,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      height: 1.3,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  maxLines: 1,
                  style: TextStyle(color: supportingColor, fontSize: 12),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
