import 'package:flutter/material.dart';

import '../../../../core/theme/tv_theme.dart';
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
    final normalizedProgress = progress.clamp(0.0, 1.0);
    return TvCard(
      stableKey: stableKey,
      focusNode: focusNode,
      autofocus: autofocus,
      onClick: onClick,
      onFocusChange: onFocusChange,
      semanticLabel: title,
      child: Column(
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
                          Colors.black.withValues(alpha: 0.7),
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
                        color: Colors.black.withValues(alpha: 0.66),
                        borderRadius: BorderRadius.circular(TvTheme.radiusPill),
                      ),
                      child: Text(
                        badgeText!,
                        style: const TextStyle(
                          color: TvTheme.vipGold,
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
                        color: Colors.black.withValues(alpha: 0.58),
                        borderRadius: BorderRadius.circular(TvTheme.radiusPill),
                      ),
                      child: Text(
                        Formatters.formatDuration(durationSeconds),
                        style: const TextStyle(
                          color: Colors.white,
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
                      color: Colors.white.withValues(alpha: 0.22),
                      child: FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: normalizedProgress,
                        child: Container(color: Colors.white),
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
                      style: const TextStyle(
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
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: TvTheme.tvTextSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
