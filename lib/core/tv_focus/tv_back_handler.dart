import 'package:flutter/widgets.dart';

import 'tv_focus_runtime.dart';
import 'tv_focus_scope.dart';

enum TvBackResolution { handledByHandler, nativePop, routeRoot, blocked }

@immutable
class TvBackPrediction {
  final TvBackResolution resolution;
  final String? ownerScopeKey;
  final int enabledHandlerCount;

  const TvBackPrediction({
    required this.resolution,
    required this.ownerScopeKey,
    required this.enabledHandlerCount,
  });

  bool get willHandle =>
      resolution == TvBackResolution.handledByHandler ||
      resolution == TvBackResolution.routeRoot;
}

/// 按活动 Scope 和组件层级派发的返回处理器。
class TvBackDispatcher extends ChangeNotifier {
  TvBackDispatcher._();

  static final TvBackDispatcher instance = TvBackDispatcher._();

  final List<_BackHandlerEntry> _entries = [];
  int _registrationOrder = 0;
  DateTime? _suppressTrailingSystemBackUntil;

  /// 当模态路由在 KeyDownEvent(goBack) 已消费本次返回并弹栈时，
  /// 抑制紧随其后的 Android KEYCODE_BACK ACTION_UP 触发的系统级重复 popRoute，
  /// 避免按一次遥控器返回键同时关闭右侧浮层和底层控制浮层。
  void suppressTrailingSystemBack([
    Duration window = const Duration(milliseconds: 280),
  ]) {
    _suppressTrailingSystemBackUntil = DateTime.now().add(window);
  }

  /// 若当前处于刚刚由模态按键屏障消费后的系统返回抑制窗口内，则消费并返回 true。
  bool consumeSuppressedSystemBack() {
    final until = _suppressTrailingSystemBackUntil;
    if (until == null) return false;
    _suppressTrailingSystemBackUntil = null;
    return DateTime.now().isBefore(until);
  }

  String? get activeScopeKey => TvFocusRuntime.current?.activeScopeKey;

  bool get hasEnabledHandler {
    return _entries.any(_entryIsActive);
  }

  bool hasEnabledHandlerFor(String? ownerScopeKey) {
    return _entries.any(
      (entry) =>
          entry.enabled &&
          _entryIsActive(entry) &&
          _matchesOwnerScope(entry, ownerScopeKey),
    );
  }

  bool _matchesOwnerScope(_BackHandlerEntry entry, String? ownerScopeKey) {
    if (ownerScopeKey == null) return true;
    if (entry.ownerScopeKey == ownerScopeKey) return true;
    final entryScope = entry.ownerScopeKey;
    if (entryScope == null) return false;
    final runtime = TvFocusRuntime.current;
    if (runtime == null) return false;
    if (!runtime.isScopeInActiveChain(ownerScopeKey) ||
        !runtime.isScopeInActiveChain(entryScope)) {
      return false;
    }
    return runtime.scopeDepthForKey(entryScope) >=
        runtime.scopeDepthForKey(ownerScopeKey);
  }

  @visibleForTesting
  void resetDebounceForTest() {
    _suppressTrailingSystemBackUntil = null;
  }

  void _register(_BackHandlerEntry entry) {
    _entries.removeWhere((existing) => identical(existing.token, entry.token));
    _entries.add(entry);
    _notifySafe();
  }

  void _update(
    Object token, {
    required String? ownerScopeKey,
    required int depth,
    required bool enabled,
    required VoidCallback onBack,
  }) {
    final index = _entries.indexWhere((entry) => identical(entry.token, token));
    if (index < 0) {
      _register(
        _BackHandlerEntry(
          token: token,
          ownerScopeKey: ownerScopeKey,
          depth: depth,
          enabled: enabled,
          onBack: onBack,
          order: ++_registrationOrder,
        ),
      );
      return;
    }

    final old = _entries[index];
    if (old.ownerScopeKey == ownerScopeKey &&
        old.depth == depth &&
        old.enabled == enabled &&
        old.onBack == onBack) {
      return;
    }
    _entries[index] = _BackHandlerEntry(
      token: token,
      ownerScopeKey: ownerScopeKey,
      depth: depth,
      enabled: enabled,
      onBack: onBack,
      order: old.order,
    );
    _notifySafe();
  }

  void _unregister(Object token) {
    final before = _entries.length;
    _entries.removeWhere((entry) => identical(entry.token, token));
    if (before != _entries.length) _notifySafe();
  }

  void _notifySafe() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (hasListeners) notifyListeners();
    });
  }

  bool _entryIsActive(_BackHandlerEntry entry) {
    final runtime = TvFocusRuntime.current;
    if (runtime == null) return true;
    final ownerScopeKey = entry.ownerScopeKey;
    if (ownerScopeKey == null) return runtime.activeScopeKey == null;
    return runtime.isScopeInActiveChain(ownerScopeKey);
  }

  /// 触发当前活动 Scope 内最深层、最晚注册的启用处理器。
  bool handleTopBack({String? ownerScopeKey}) {
    final candidates =
        _entries
            .where(
              (entry) =>
                  entry.enabled &&
                  _entryIsActive(entry) &&
                  _matchesOwnerScope(entry, ownerScopeKey),
            )
            .toList(growable: false)
          ..sort((a, b) {
            final runtime = TvFocusRuntime.current;
            final aScopeDepth = a.ownerScopeKey == null
                ? 0
                : runtime?.scopeDepthForKey(a.ownerScopeKey!) ?? 0;
            final bScopeDepth = b.ownerScopeKey == null
                ? 0
                : runtime?.scopeDepthForKey(b.ownerScopeKey!) ?? 0;
            final scopeCompare = bScopeDepth.compareTo(aScopeDepth);
            if (scopeCompare != 0) return scopeCompare;
            final depthCompare = b.depth.compareTo(a.depth);
            if (depthCompare != 0) return depthCompare;
            return b.order.compareTo(a.order);
          });
    if (candidates.isEmpty) return false;
    candidates.first.onBack();
    return true;
  }

  TvBackPrediction predictBack({
    String? ownerScopeKey,
    bool allowNativePopWhenUnhandled = true,
    bool hasUnhandledBack = false,
  }) {
    final enabledCount = _entries
        .where(
          (entry) =>
              entry.enabled &&
              _entryIsActive(entry) &&
              _matchesOwnerScope(entry, ownerScopeKey),
        )
        .length;
    if (enabledCount > 0) {
      return TvBackPrediction(
        resolution: TvBackResolution.handledByHandler,
        ownerScopeKey: ownerScopeKey,
        enabledHandlerCount: enabledCount,
      );
    }
    if (allowNativePopWhenUnhandled) {
      return TvBackPrediction(
        resolution: TvBackResolution.nativePop,
        ownerScopeKey: ownerScopeKey,
        enabledHandlerCount: 0,
      );
    }
    if (hasUnhandledBack) {
      return TvBackPrediction(
        resolution: TvBackResolution.routeRoot,
        ownerScopeKey: ownerScopeKey,
        enabledHandlerCount: 0,
      );
    }
    return TvBackPrediction(
      resolution: TvBackResolution.blocked,
      ownerScopeKey: ownerScopeKey,
      enabledHandlerCount: 0,
    );
  }
}

@immutable
class _BackHandlerEntry {
  final Object token;
  final String? ownerScopeKey;
  final int depth;
  final bool enabled;
  final VoidCallback onBack;
  final int order;

  const _BackHandlerEntry({
    required this.token,
    required this.ownerScopeKey,
    required this.depth,
    required this.enabled,
    required this.onBack,
    required this.order,
  });
}

/// 当前 Scope 内的声明式条件返回组件。
class TvBackHandler extends StatefulWidget {
  final bool enabled;
  final VoidCallback onBack;
  final Widget child;

  const TvBackHandler({
    super.key,
    required this.enabled,
    required this.onBack,
    required this.child,
  });

  @override
  State<TvBackHandler> createState() => _TvBackHandlerState();
}

class _TvBackHandlerState extends State<TvBackHandler> {
  final Object _token = Object();
  String? _ownerScopeKey;
  int _depth = 0;
  bool _registered = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final ownerScopeKey = TvFocusScope.maybeOf(context)?.focusStableKey;
    final depth = _componentDepth(context);
    if (!_registered || ownerScopeKey != _ownerScopeKey || depth != _depth) {
      _ownerScopeKey = ownerScopeKey;
      _depth = depth;
      _registerOrUpdate();
    }
  }

  int _componentDepth(BuildContext context) {
    var depth = 0;
    context.visitAncestorElements((_) {
      depth++;
      return true;
    });
    return depth;
  }

  void _registerOrUpdate() {
    TvBackDispatcher.instance._update(
      _token,
      ownerScopeKey: _ownerScopeKey,
      depth: _depth,
      enabled: widget.enabled,
      onBack: widget.onBack,
    );
    _registered = true;
  }

  @override
  void didUpdateWidget(TvBackHandler oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_registered) _registerOrUpdate();
  }

  @override
  void dispose() {
    TvBackDispatcher.instance._unregister(_token);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// 当前路由/Scope 的唯一根 PopScope。
class TvBackRoot extends StatefulWidget {
  final Widget child;
  final bool Function()? onUnhandledBack;
  final VoidCallback? onNativePop;
  final bool allowNativePopWhenUnhandled;

  const TvBackRoot({
    super.key,
    required this.child,
    this.onUnhandledBack,
    this.onNativePop,
    this.allowNativePopWhenUnhandled = true,
  });

  @override
  State<TvBackRoot> createState() => _TvBackRootState();
}

class _TvBackRootState extends State<TvBackRoot> {
  String? _ownerScopeKey;

  @override
  void initState() {
    super.initState();
    TvBackDispatcher.instance.addListener(_onDispatcherChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final ownerScopeKey = TvFocusScope.maybeOf(context)?.focusStableKey;
    if (ownerScopeKey != _ownerScopeKey) {
      _ownerScopeKey = ownerScopeKey;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    }
  }

  void _onDispatcherChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    TvBackDispatcher.instance.removeListener(_onDispatcherChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasHandler = TvBackDispatcher.instance.hasEnabledHandlerFor(
      _ownerScopeKey,
    );
    final canPop = !hasHandler && widget.allowNativePopWhenUnhandled;

    return PopScope(
      canPop: canPop,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          widget.onNativePop?.call();
          return;
        }
        if (TvBackDispatcher.instance.consumeSuppressedSystemBack()) {
          return;
        }
        if (TvBackDispatcher.instance.handleTopBack(
          ownerScopeKey: _ownerScopeKey,
        )) {
          return;
        }
        widget.onUnhandledBack?.call();
      },
      child: widget.child,
    );
  }
}
