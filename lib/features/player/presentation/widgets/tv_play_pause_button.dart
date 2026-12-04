import 'package:flutter/material.dart';

import '../../../../core/theme/tv_design_system.dart';
import '../../../../core/tv_ui/tv_ui.dart';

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
    final tokens = TvDesignSystem.of(context);
    return TvIconButton(
      stableKey: 'player.playPause',
      focusNode: focusNode,
      autofocus: autofocus,
      outlined: true,
      iconSize: size * 0.56,
      onClick: onTogglePlay,
      icon: AnimatedSwitcher(
        duration: resolveTvMotion(context, tokens.motionFast),
        transitionBuilder: (child, animation) =>
            ScaleTransition(scale: animation, child: child),
        child: Icon(
          isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
          key: ValueKey<bool>(isPlaying),
          size: size * 0.56,
        ),
      ),
    );
  }
}
