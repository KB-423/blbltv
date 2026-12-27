import 'package:flutter/widgets.dart';

import '../../theme/tv_design_system.dart';
import '../../tv_focus/tv_focus.dart';
import 'tv_animation.dart';

/// 交互型浮层容器，统一组合：
/// 1. [TvAnimatedOverlaySwitcher] 平滑进出场动效（自动尊重系统减少动画设置）
/// 2. 内部同步 [ValueNotifier<bool>]：在 `visible` 变为 `false` 的第 0 帧立刻失活，
///    避免淡出动画期间旧节点继续抢占焦点或吞掉返回键。
/// 3. [TvFocusScope] 强隔离焦点域与可选 [TvBackHandler]。
///
/// 若浮层内部存在多段返回逻辑（例如先滚回主控区再关闭浮层），可不传 [onBack]，
/// 改在子组件内通过 [TvOverlaySurface.isActiveOf] 同步绑定自身的 [TvBackHandler]。
class TvOverlaySurface extends StatefulWidget {
  final bool visible;
  final String scopeKey;
  final Widget child;
  final bool modal;
  final bool capturesFocus;
  final VoidCallback? onBack;
  final Duration? duration;
  final Offset slideOffset;
  final String? debugKey;

  const TvOverlaySurface({
    super.key,
    required this.visible,
    required this.scopeKey,
    required this.child,
    this.modal = true,
    this.capturesFocus = true,
    this.onBack,
    this.duration,
    this.slideOffset = const Offset(0, 0.03),
    this.debugKey,
  });

  /// 读取最近的 [TvOverlaySurface] 当前是否处于活跃交互态。
  /// 当祖先不存在 [TvOverlaySurface] 时返回 `null`。
  static bool? maybeIsActiveOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<_TvOverlayActiveInherited>()
        ?.active;
  }

  /// 读取最近的 [TvOverlaySurface] 当前活跃态；若不存在则默认为 `true`。
  static bool isActiveOf(BuildContext context) {
    return maybeIsActiveOf(context) ?? true;
  }

  @override
  State<TvOverlaySurface> createState() => _TvOverlaySurfaceState();
}

class _TvOverlaySurfaceState extends State<TvOverlaySurface> {
  late final ValueNotifier<bool> _activeNotifier;

  @override
  void initState() {
    super.initState();
    _activeNotifier = ValueNotifier<bool>(widget.visible);
  }

  @override
  void didUpdateWidget(TvOverlaySurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.visible != widget.visible) {
      // 第 0 帧同步翻转活跃态，不等 AnimatedSwitcher 退场动画结束。
      _activeNotifier.value = widget.visible;
    }
  }

  @override
  void dispose() {
    _activeNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    return TvAnimatedOverlaySwitcher(
      visible: widget.visible,
      debugKey: widget.debugKey ?? widget.scopeKey,
      duration: widget.duration ?? tokens.motionFast,
      slideOffset: widget.slideOffset,
      child: ValueListenableBuilder<bool>(
        valueListenable: _activeNotifier,
        builder: (context, isActive, child) {
          Widget content = _TvOverlayActiveInherited(
            active: isActive,
            child: child!,
          );
          final onBack = widget.onBack;
          if (onBack != null) {
            content = TvBackHandler(
              enabled: isActive,
              onBack: onBack,
              child: content,
            );
          }
          return TvFocusScope(
            stableKey: widget.scopeKey,
            active: isActive,
            modal: widget.modal,
            capturesFocus: widget.capturesFocus,
            child: content,
          );
        },
        child: widget.child,
      ),
    );
  }
}

class _TvOverlayActiveInherited extends InheritedWidget {
  final bool active;

  const _TvOverlayActiveInherited({
    required this.active,
    required super.child,
  });

  @override
  bool updateShouldNotify(_TvOverlayActiveInherited oldWidget) {
    return oldWidget.active != active;
  }
}

/// 被动提示型浮层（HUD、状态角标、切换遮罩、微提示、背景暗角遮罩等）。
///
/// 强制隔离指针命中（[IgnorePointer]）、焦点遍历（[ExcludeFocus]），并在隐藏时
/// 屏蔽无障碍语义（[ExcludeSemantics]），彻底杜绝透明浮层吞点击或抢焦。
class TvPassiveOverlay extends StatelessWidget {
  final bool visible;
  final Widget child;
  final Duration? duration;
  final Curve? curve;
  final Offset? hiddenSlideOffset;

  const TvPassiveOverlay({
    super.key,
    required this.visible,
    required this.child,
    this.duration,
    this.curve,
    this.hiddenSlideOffset,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    final resolvedDuration = resolveTvMotion(
      context,
      duration ?? tokens.motionMedium,
    );
    final resolvedCurve = curve ?? tokens.enterCurve;

    Widget content = AnimatedOpacity(
      opacity: visible ? 1.0 : 0.0,
      duration: resolvedDuration,
      curve: resolvedCurve,
      child: child,
    );

    final slideOffset = hiddenSlideOffset;
    if (slideOffset != null) {
      content = AnimatedSlide(
        offset: visible ? Offset.zero : slideOffset,
        duration: resolvedDuration,
        curve: resolvedCurve,
        child: content,
      );
    }

    return IgnorePointer(
      ignoring: true,
      child: ExcludeFocus(
        excluding: true,
        child: ExcludeSemantics(
          excluding: !visible,
          child: content,
        ),
      ),
    );
  }
}
