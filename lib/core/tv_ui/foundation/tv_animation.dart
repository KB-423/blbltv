import 'package:flutter/widgets.dart';

class TvAnimatedVisibility extends StatelessWidget {
  final bool visible;
  final Widget child;
  final Duration duration;
  final Curve curve;
  final AlignmentGeometry alignment;

  const TvAnimatedVisibility({
    super.key,
    required this.visible,
    required this.child,
    this.duration = const Duration(milliseconds: 240),
    this.curve = Curves.easeOutCubic,
    this.alignment = Alignment.topCenter,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: duration,
      curve: curve,
      alignment: alignment,
      child: AnimatedSwitcher(
        duration: duration,
        switchInCurve: curve,
        switchOutCurve: Curves.easeInCubic,
        child: visible
            ? child
            : const SizedBox.shrink(key: ValueKey('tv.animated.hidden')),
      ),
    );
  }
}

class TvCrossfade extends StatelessWidget {
  final Widget child;
  final Duration duration;
  final Duration reverseDuration;

  const TvCrossfade({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 240),
    this.reverseDuration = const Duration(milliseconds: 200),
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: duration,
      reverseDuration: reverseDuration,
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: child,
    );
  }
}
