import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'tv_back_handler.dart';
import 'tv_focus_scope.dart';

/// 面向 TV 播放器和弹层的透明模态覆盖路由（`opaque: false`）。
///
/// 核心能力：
/// 1. 作为真正的 [ModalRoute] 入栈，使底层页面 `ModalRoute.of(context)?.isCurrent`
///    立即变为 `false`，从根源阻断底层页面的 `HardwareKeyboard` 监听与抢焦。
/// 2. 自动创建 `modal: true, capturesFocus: true` 的独立 [TvFocusScope]，
///    与 `TvFocusRuntime` 的模态遮挡守卫联动，阻止任何背景节点抢夺焦点。
/// 3. 内置 [TvBackRoot] 与路由级按键隔离屏障：
///    - 方向键 / 确认键 / 媒体键若未被子节点消费，由路由屏障直接吞掉，绝不外泄；
///    - 菜单键（`contextMenu` / `keyF`）在路由内部直接消费并执行关闭回调（不交给外部）；
///    - 返回键（`goBack` / `escape` / `browserBack`）由当前路由的返回栈逐级处理；
///    - 系统音量键透传给系统。
class TvModalOverlayRoute<T> extends PageRoute<T> {
  final String scopeKey;
  final WidgetBuilder builder;
  final Color? overlayBarrierColor;
  final Duration enterDuration;
  final Duration exitDuration;
  final bool closeOnMenuKey;
  final VoidCallback? onMenuClose;
  final Offset slideBeginOffset;
  final ValueNotifier<bool> _routeActiveNotifier = ValueNotifier<bool>(true);

  TvModalOverlayRoute({
    required this.scopeKey,
    required this.builder,
    this.overlayBarrierColor,
    this.enterDuration = const Duration(milliseconds: 160),
    this.exitDuration = const Duration(milliseconds: 120),
    this.closeOnMenuKey = true,
    this.onMenuClose,
    this.slideBeginOffset = const Offset(0.04, 0),
    super.settings,
  });

  /// 当前透明模态路由是否处于活动态（`didPop` 时立即转为 `false`，避免退场动画期间阻塞下层返焦）。
  ValueListenable<bool> get routeActiveListenable => _routeActiveNotifier;

  @override
  bool didPop(T? result) {
    _routeActiveNotifier.value = false;
    return super.didPop(result);
  }

  @override
  void dispose() {
    _routeActiveNotifier.dispose();
    super.dispose();
  }

  @override
  bool get opaque => false;

  @override
  bool get barrierDismissible => false;

  @override
  Color? get barrierColor => overlayBarrierColor;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration => enterDuration;

  @override
  Duration get reverseTransitionDuration => exitDuration;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final routeCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    return ValueListenableBuilder<bool>(
      valueListenable: _routeActiveNotifier,
      builder: (context, notPopped, _) {
        final scopeActive = routeCurrent && notPopped;
        return TvFocusScope(
          stableKey: scopeKey,
          active: scopeActive,
          modal: true,
          capturesFocus: true,
          child: TvBackRoot(
            allowNativePopWhenUnhandled: true,
            child: Focus(
              debugLabel: 'TvModalOverlayRouteBarrier($scopeKey)',
              skipTraversal: true,
              canRequestFocus: false,
              onKeyEvent: (node, event) =>
                  _handleRouteKeyBarrier(context, event),
              child: Material(
                type: MaterialType.transparency,
                child: builder(context),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return FadeTransition(
      opacity: curved,
      child: slideBeginOffset == Offset.zero
          ? child
          : SlideTransition(
              position: Tween<Offset>(
                begin: slideBeginOffset,
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
    );
  }

  KeyEventResult _handleRouteKeyBarrier(BuildContext context, KeyEvent event) {
    final key = event.logicalKey;

    // 系统音量键始终透传给系统处理
    if (key == LogicalKeyboardKey.audioVolumeUp ||
        key == LogicalKeyboardKey.audioVolumeDown ||
        key == LogicalKeyboardKey.audioVolumeMute) {
      return KeyEventResult.ignored;
    }

    // 菜单键：在当前路由内部直接消费并关闭右侧弹层（绝不泄漏给外部监听器）
    if (key == LogicalKeyboardKey.contextMenu ||
        key == LogicalKeyboardKey.keyF) {
      if (event is KeyDownEvent && closeOnMenuKey) {
        if (onMenuClose != null) {
          onMenuClose!();
        } else if (isActive && navigator != null) {
          navigator!.pop();
        }
      }
      return KeyEventResult.handled;
    }

    // 返回键：优先由当前路由 Scope 内的 TvBackHandler（如二级子路由）消费，否则直接关闭本路由
    if (key == LogicalKeyboardKey.goBack ||
        key == LogicalKeyboardKey.escape ||
        key == LogicalKeyboardKey.browserBack) {
      if (event is KeyDownEvent) {
        // 标记抑制紧随 KEYCODE_BACK ACTION_UP 而来的系统级重复 popRoute，
        // 确保一次返回键只退一层（不穿透关闭底层控制浮层）。
        TvBackDispatcher.instance.suppressTrailingSystemBack();
        if (!TvBackDispatcher.instance.handleTopBack(ownerScopeKey: scopeKey)) {
          if (isActive && navigator != null) {
            navigator!.maybePop();
          }
        }
      }
      return KeyEventResult.handled;
    }

    // 方向键交由 WidgetsApp Shortcuts -> TvFocusTraversalPolicy 处理；
    // 本路由已开启 modal: true + capturesFocus: true，且 TvFocusTraversalPolicy
    // 已启用原地锁死，方向键不会越出当前路由 Scope。
    if (key == LogicalKeyboardKey.arrowUp ||
        key == LogicalKeyboardKey.arrowDown ||
        key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.arrowRight) {
      return KeyEventResult.ignored;
    }

    // 其余未被子节点消费的确认/媒体键在当前路由内直接吸收，禁止泄漏到下层页面
    if (key == LogicalKeyboardKey.select ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.gameButtonA ||
        key == LogicalKeyboardKey.gameButtonB ||
        key == LogicalKeyboardKey.mediaPlayPause ||
        key == LogicalKeyboardKey.mediaPlay ||
        key == LogicalKeyboardKey.mediaPause ||
        key == LogicalKeyboardKey.mediaFastForward ||
        key == LogicalKeyboardKey.mediaRewind) {
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }
}
