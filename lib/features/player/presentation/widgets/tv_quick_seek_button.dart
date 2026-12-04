import 'package:flutter/material.dart';

import '../../../../core/tv_ui/tv_ui.dart';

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
        : (seconds == 10 ? Icons.replay_10_rounded : Icons.fast_rewind_rounded);

    return TvIconButton(
      stableKey: isForward ? 'player.seek.forward' : 'player.seek.backward',
      focusNode: focusNode,
      outlined: true,
      iconSize: size * 0.52,
      onClick: onSeek,
      onLongClick: onLongSeek,
      icon: Icon(icon, size: size * 0.52),
    );
  }
}
