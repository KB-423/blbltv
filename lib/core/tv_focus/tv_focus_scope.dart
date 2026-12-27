import 'package:flutter/widgets.dart';

import 'tv_focus_types.dart';

/// 路由或模态浮层的焦点域。
class TvFocusScope extends StatefulWidget {
  final String stableKey;
  final bool active;
  final bool modal;
  final bool capturesFocus;
  final bool isRoot;
  final Widget child;

  const TvFocusScope({
    super.key,
    required this.stableKey,
    required this.child,
    this.active = true,
    this.modal = false,
    this.capturesFocus = false,
    this.isRoot = false,
  });

  static TvFocusScopeController? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<_TvFocusScopeInherited>()
        ?.scope;
  }

  static TvFocusScopeController of(BuildContext context) {
    final scope = maybeOf(context);
    assert(scope != null, '当前 BuildContext 不在 TvFocusScope 内');
    return scope!;
  }

  @override
  State<TvFocusScope> createState() => _TvFocusScopeState();
}

class _TvFocusScopeState extends State<TvFocusScope>
    implements TvFocusScopeController {
  late final FocusNode _scopeNode;
  final Object _token = Object();
  bool _registered = false;
  TvFocusScopeController? _parentScope;

  @override
  String get focusStableKey => widget.stableKey;

  @override
  FocusNode get focusScopeNode => _scopeNode;

  @override
  bool get focusActive => widget.active;

  @override
  bool get focusIsModal => widget.modal;

  @override
  bool get focusCapturesFocus => widget.capturesFocus;

  @override
  bool get focusIsRoot => widget.isRoot;

  @override
  void initState() {
    super.initState();
    _scopeNode = FocusNode(
      debugLabel: 'TvFocusScope(${widget.stableKey})',
      skipTraversal: true,
      canRequestFocus: false,
    );
    _scheduleRegistration();
  }

  @override
  void didUpdateWidget(TvFocusScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    final becameActive = !oldWidget.active && widget.active;
    if (oldWidget.stableKey != widget.stableKey ||
        oldWidget.active != widget.active ||
        oldWidget.modal != widget.modal ||
        oldWidget.capturesFocus != widget.capturesFocus ||
        oldWidget.isRoot != widget.isRoot) {
      _scheduleRegistration();
    }
    if (becameActive) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          TvFocusScopeRuntimeRegistration.instance.ensureFocus(this);
        }
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final parentScope = TvFocusScope.maybeOf(context);
    if (!identical(parentScope, _parentScope)) {
      _parentScope = parentScope;
      _scheduleRegistration();
    }
  }

  void _scheduleRegistration() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      TvFocusScopeRuntimeRegistration.instance.register(
        this,
        _token,
        parentScope: _parentScope,
      );
      _registered = true;
    });
  }

  @override
  void dispose() {
    if (_registered) {
      TvFocusScopeRuntimeRegistration.instance.unregister(_token);
    }
    _scopeNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _TvFocusScopeInherited(
      scope: this,
      child: Focus(
        focusNode: _scopeNode,
        skipTraversal: true,
        canRequestFocus: false,
        descendantsAreFocusable: widget.active,
        child: widget.child,
      ),
    );
  }
}

class _TvFocusScopeInherited extends InheritedWidget {
  final TvFocusScopeController scope;

  const _TvFocusScopeInherited({required this.scope, required super.child});

  @override
  bool updateShouldNotify(_TvFocusScopeInherited oldWidget) {
    return !identical(scope, oldWidget.scope);
  }
}

/// Runtime 注册桥。具体 Runtime 在安装时接管，Scope 不直接持有内核。
abstract interface class TvFocusScopeRegistrar {
  void register(
    TvFocusScopeController scope,
    Object token, {
    required TvFocusScopeController? parentScope,
  });
  void unregister(Object token);
  void ensureFocus(TvFocusScopeController scope);
}

class TvFocusScopeRuntimeRegistration {
  TvFocusScopeRuntimeRegistration._();

  static final TvFocusScopeRuntimeRegistration instance =
      TvFocusScopeRuntimeRegistration._();

  TvFocusScopeRegistrar? _registrar;

  void install(TvFocusScopeRegistrar registrar) {
    _registrar = registrar;
  }

  void uninstall(TvFocusScopeRegistrar registrar) {
    if (identical(_registrar, registrar)) {
      _registrar = null;
    }
  }

  void register(
    TvFocusScopeController scope,
    Object token, {
    required TvFocusScopeController? parentScope,
  }) {
    _registrar?.register(scope, token, parentScope: parentScope);
  }

  void unregister(Object token) {
    _registrar?.unregister(token);
  }

  void ensureFocus(TvFocusScopeController scope) {
    _registrar?.ensureFocus(scope);
  }
}

/// 跟随 Flutter [ModalRoute] 当前状态自动启停的路由 Scope。
/// 检查当前路由及外层 [TvRouteFocusScope]（含嵌套 `ShellRoute`）是否均处于栈顶活跃态。
///
/// 当 `listen == true` 时在当前 [BuildContext] 上注册 `InheritedWidget` 依赖，
/// 外层路由被覆盖或恢复时会自动触发 `didChangeDependencies`。
bool isTvRouteCurrentInHierarchy(BuildContext context, {bool listen = true}) {
  final nearestCurrent = ModalRoute.of(context)?.isCurrent ?? true;
  final routeScopeCurrent = TvRouteFocusScope.isCurrentOf(
    context,
    listen: listen,
  );
  return nearestCurrent && routeScopeCurrent;
}

/// 路由级焦点作用域。
///
/// Shell 被根播放器覆盖时，Shell Scope 自动失活；根播放器出栈后恢复。
class TvRouteFocusScope extends StatefulWidget {
  final String stableKey;
  final Widget child;

  const TvRouteFocusScope({
    super.key,
    required this.stableKey,
    required this.child,
  });

  /// 订阅或读取外层（含嵌套 `ShellRoute`）路由是否处于栈顶活跃态。
  static bool isCurrentOf(BuildContext context, {bool listen = true}) {
    final inherited = listen
        ? context.dependOnInheritedWidgetOfExactType<_TvRouteActiveInherited>()
        : context.getInheritedWidgetOfExactType<_TvRouteActiveInherited>();
    return inherited?.active ?? true;
  }

  @override
  State<TvRouteFocusScope> createState() => _TvRouteFocusScopeState();
}

class _TvRouteActiveInherited extends InheritedWidget {
  final bool active;

  const _TvRouteActiveInherited({
    required this.active,
    required super.child,
  });

  @override
  bool updateShouldNotify(_TvRouteActiveInherited oldWidget) {
    return active != oldWidget.active;
  }
}

class _TvRouteFocusScopeState extends State<TvRouteFocusScope> {
  ModalRoute<dynamic>? _route;
  Animation<double>? _routeAnimation;
  Animation<double>? _secondaryAnimation;
  bool _active = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (!identical(route, _route)) {
      _routeAnimation?.removeListener(_syncRouteState);
      _secondaryAnimation?.removeListener(_syncRouteState);
      _route = route;
      _routeAnimation = route?.animation;
      _secondaryAnimation = route?.secondaryAnimation;
      _routeAnimation?.addListener(_syncRouteState);
      _secondaryAnimation?.addListener(_syncRouteState);
    }
    _syncRouteState();
  }

  void _syncRouteState() {
    final active = _route?.isCurrent ?? true;
    if (active != _active && mounted) {
      setState(() => _active = active);
    }
  }

  @override
  void dispose() {
    _routeAnimation?.removeListener(_syncRouteState);
    _secondaryAnimation?.removeListener(_syncRouteState);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final parentActive = TvRouteFocusScope.isCurrentOf(context);
    final effectiveActive = parentActive && _active;
    return _TvRouteActiveInherited(
      active: effectiveActive,
      child: TvFocusScope(
        stableKey: widget.stableKey,
        active: effectiveActive,
        child: widget.child,
      ),
    );
  }
}
