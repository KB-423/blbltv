import 'package:flutter/widgets.dart';

import '../../theme/tv_design_system.dart';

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

/// Animates full-screen overlays while keeping exiting content out of the
/// focus tree and pointer hit-test tree.
class TvAnimatedOverlaySwitcher extends StatelessWidget {
  final bool visible;
  final Widget child;
  final String debugKey;
  final Duration duration;
  final Curve curve;
  final Offset slideOffset;

  const TvAnimatedOverlaySwitcher({
    super.key,
    required this.visible,
    required this.child,
    required this.debugKey,
    this.duration = const Duration(milliseconds: 240),
    this.curve = Curves.easeOutCubic,
    this.slideOffset = Offset.zero,
  });

  @override
  Widget build(BuildContext context) {
    final resolvedDuration = resolveTvMotion(context, duration);
    return AnimatedSwitcher(
      duration: resolvedDuration,
      reverseDuration: resolvedDuration,
      switchInCurve: curve,
      switchOutCurve: Curves.easeInCubic,
      layoutBuilder: (currentChild, previousChildren) {
        return Stack(
          fit: StackFit.expand,
          children: [
            for (final previous in previousChildren)
              ExcludeFocus(
                excluding: true,
                child: ExcludeSemantics(
                  excluding: true,
                  child: IgnorePointer(ignoring: true, child: previous),
                ),
              ),
            ?currentChild,
          ],
        );
      },
      transitionBuilder: (overlay, animation) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: curve,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: slideOffset,
              end: Offset.zero,
            ).animate(curved),
            child: overlay,
          ),
        );
      },
      child: visible
          ? KeyedSubtree(key: ValueKey('$debugKey.visible'), child: child)
          : SizedBox.shrink(key: ValueKey('$debugKey.hidden')),
    );
  }
}
