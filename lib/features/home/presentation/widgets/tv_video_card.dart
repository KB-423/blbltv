import 'package:flutter/material.dart';

import '../../../../core/theme/tv_design_system.dart';
import '../../../../core/tv_focus/tv_focus.dart';
import '../../../../core/tv_ui/tv_ui.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../models/video/video_item_model.dart';
import '../../../../widgets/tv_image.dart';

/// TV editorial video card.
///
/// The default state stays visually transparent over video. Focus resolves to
/// the shared warm-paper surface so every grid uses one focus language.
class TvVideoCard extends StatelessWidget {
  final VideoItemModel video;
  final VoidCallback? onPlay;
  final ValueChanged<bool>? onFocusChange;
  final TvDirectionCallback? onDirection;
  final bool autofocus;
  final bool ensureVisibleOnFocus;
  final FocusNode? focusNode;
  final String? stableKey;

  const TvVideoCard({
    super.key,
    required this.video,
    this.onPlay,
    this.onFocusChange,
    this.onDirection,
    this.autofocus = false,
    this.ensureVisibleOnFocus = true,
    this.focusNode,
    this.stableKey,
  });

  @override
  Widget build(BuildContext context) {
    final theme = TvMaterialTheme.of(context);
    return TvMaterialInteractiveSurface(
      stableKey: stableKey ?? 'video.card.${video.bvid}',
      focusNode: focusNode,
      autofocus: autofocus,
      ensureVisibleOnFocus: ensureVisibleOnFocus,
      onClick: onPlay,
      onFocusChange: onFocusChange,
      onDirection: onDirection,
      semanticLabel: video.title,
      padding: const EdgeInsets.all(6),
      style: TvCardDefaults.style(theme),
      child: _TvVideoCardContent(video: video),
    );
  }
}

class _TvVideoCardContent extends StatelessWidget {
  const _TvVideoCardContent({required this.video});

  final VideoItemModel video;

  @override
  Widget build(BuildContext context) {
    final theme = TvMaterialTheme.of(context);
    final tokens = TvDesignSystem.of(context);
    final primaryColor = TvInteractiveContent.color(
      context,
      idle: tokens.textPrimary,
      focused: tokens.canvas,
      selected: tokens.textPrimary,
    );
    final secondaryColor = TvInteractiveContent.color(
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
          aspectRatio: 16 / 9,
          child: Container(
            decoration: BoxDecoration(borderRadius: theme.shapes.small),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              fit: StackFit.expand,
              children: [
                TvNetworkImage(imageUrl: video.pic),
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          tokens.canvas.withValues(alpha: 0.64),
                        ],
                        stops: const [0.66, 1.0],
                      ),
                    ),
                  ),
                ),
                // 底部极简信息浮标（播放量 + 时长）
                Positioned(
                  left: 10,
                  right: 10,
                  bottom: 8,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (video.stat != null)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.play_arrow_rounded,
                              size: 14,
                              color: tokens.textPrimary,
                            ),
                            const SizedBox(width: 2),
                            Text(
                              Formatters.formatCount(video.stat!.view),
                              style: TextStyle(
                                color: tokens.textPrimary,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        )
                      else
                        const SizedBox.shrink(),
                      if (video.duration > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2.5,
                          ),
                          decoration: BoxDecoration(
                            color: tokens.canvas.withValues(alpha: 0.82),
                            borderRadius: tokens.pillRadius,
                          ),
                          child: Text(
                            Formatters.formatDuration(video.duration),
                            style: TextStyle(
                              color: tokens.textPrimary,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 8),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Flexible(
                  child: DefaultTextStyle(
                    style: TextStyle(
                      color: primaryColor,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      height: 1.32,
                    ),
                    child: Text(
                      video.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                DefaultTextStyle(
                  style: TextStyle(
                    color: secondaryColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                  child: Text(
                    video.owner?.name ?? 'Bilibili UP主',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
