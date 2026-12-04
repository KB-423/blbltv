import 'package:flutter/material.dart';

import '../core/theme/tv_design_system.dart';

/// Full-bleed ambient canvas used behind secondary TV pages.
class TvAmbientBackground extends StatelessWidget {
  final Widget? child;

  const TvAmbientBackground({super.key, this.child});

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(gradient: tokens.ambientBackdrop),
        ),
        Positioned(
          top: -280,
          left: -160,
          child: IgnorePointer(
            child: _AmbientOrb(
              size: 720,
              color: tokens.accent.withValues(alpha: 0.07),
            ),
          ),
        ),
        Positioned(
          right: -220,
          bottom: -320,
          child: IgnorePointer(
            child: _AmbientOrb(
              size: 820,
              color: tokens.accentCool.withValues(alpha: 0.05),
            ),
          ),
        ),
        ?child,
      ],
    );
  }
}

class _AmbientOrb extends StatelessWidget {
  final double size;
  final Color color;

  const _AmbientOrb({required this.size, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
      ),
    );
  }
}
