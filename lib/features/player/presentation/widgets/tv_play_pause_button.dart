import 'package:flutter/material.dart';

import '../../../../core/theme/tv_theme.dart';
import '../../../../core/tv_focus/tv_focus.dart';

/// TV 播放器专用的播放/暂停控制按钮（Cinema Liquid Glass v2）
class TvPlayPauseButton extends StatelessWidget {
  final bool isPlaying;
  final VoidCallback onTogglePlay;
  final FocusNode? focusNode;
  final bool autofocus;
  final double size;

  const TvPlayPauseButton({
    super.key,
    required this.isPlaying,
    required this.onTogglePlay,
    this.focusNode,
    this.autofocus = false,
    this.size = 46.0,
  });

  @override
  Widget build(BuildContext context) {
    return TvFocusable(
      focusNode: focusNode,
      autofocus: autofocus,
      enableEffects: false,
      onSelect: onTogglePlay,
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
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                transitionBuilder: (child, animation) =>
                    ScaleTransition(scale: animation, child: child),
                child: Icon(
                  isPlaying
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded,
                  key: ValueKey<bool>(isPlaying),
                  size: size * 0.56,
                  color: isFocused ? TvTheme.tvFocusOnLight : Colors.white,
                ),
              ),
            ),
          ),
        );
      },
      child: const SizedBox.shrink(),
    );
  }
}
