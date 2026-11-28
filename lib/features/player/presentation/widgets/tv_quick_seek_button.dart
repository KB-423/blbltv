import 'package:flutter/material.dart';

import '../../../../core/theme/tv_theme.dart';
import '../../../../core/tv_focus/tv_focus.dart';

/// TV 播放器快进/快退按钮 (-10s 或 +10s，Cinema Liquid Glass v2)
class TvQuickSeekButton extends StatelessWidget {
  final bool isForward;
  final int seconds;
  final VoidCallback onSeek;
  final VoidCallback? onLongSeek;
  final FocusNode? focusNode;
  final double size;

  const TvQuickSeekButton({
    super.key,
    required this.isForward,
    this.seconds = 10,
    required this.onSeek,
    this.onLongSeek,
    this.focusNode,
    this.size = 42.0,
  });

  @override
  Widget build(BuildContext context) {
    final icon = isForward
        ? (seconds == 10
            ? Icons.forward_10_rounded
            : Icons.fast_forward_rounded)
        : (seconds == 10
            ? Icons.replay_10_rounded
            : Icons.fast_rewind_rounded);

    return TvFocusable(
      focusNode: focusNode,
      enableEffects: false,
      onSelect: onSeek,
      onLongSelect: onLongSeek,
      builder: (context, isFocused, child) {
        return AnimatedScale(
          scale: isFocused ? 1.06 : 1.0,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            width: size,
            height: size,
            decoration: TvTheme.cinemaPillDecoration(isFocused: isFocused),
            child: Center(
              child: Icon(
                icon,
                size: size * 0.52,
                color: isFocused ? TvTheme.tvFocusOnLight : Colors.white,
              ),
            ),
          ),
        );
      },
      child: const SizedBox.shrink(),
    );
  }
}
