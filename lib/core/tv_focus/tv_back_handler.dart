import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// 声明式条件返回拦截器（对标 Jetpack Compose `BackHandler(enabled, onBack)`）。
///
/// 仅在根部由单一 [TvBackRoot] 挂载 `PopScope`；各页面、浮层、抽屉只需声明自身条件作用域：
/// - `enabled == true` 时入栈参与 LIFO 拦截；
/// - `enabled == false` 或组件卸载时自动退栈；
/// - 栈中无启用拦截器时，`PopScope.canPop` 自动为 `true`，原生顺滑出栈或退出应用。
class TvBackDispatcher extends ChangeNotifier {
  TvBackDispatcher._();

  static final TvBackDispatcher instance = TvBackDispatcher._();

  final List<_BackHandlerEntry> _entries = [];
  DateTime? _lastHandledAt;

  bool get hasEnabledHandler => _entries.any((e) => e.enabled);

  @visibleForTesting
  void resetDebounceForTest() => _lastHandledAt = null;

  void _register(_BackHandlerEntry entry) {
    _entries.removeWhere((e) => identical(e.token, entry.token));
    _entries.add(entry);
    _notifySafe();
  }

  void _update(Object token, bool enabled, VoidCallback onBack) {
    final idx = _entries.indexWhere((e) => identical(e.token, token));
    if (idx >= 0) {
      final old = _entries[idx];
      if (old.enabled == enabled && old.onBack == onBack) return;
      _entries[idx] = _BackHandlerEntry(token, enabled, onBack);
      _notifySafe();
    }
  }

  void _unregister(Object token) {
    final before = _entries.length;
    _entries.removeWhere((e) => identical(e.token, token));
    if (_entries.length != before) {
      _notifySafe();
    }
  }

  void _notifySafe() {
    // 避免在 build / unmount 同步阶段直接触发监听重建
    WidgetsBinding.instance.addPostFrameCallback((_) {
      notifyListeners();
    });
  }

  /// 触发栈顶最内层已启用的返回处理器
  bool handleTopBack() {
    final now = DateTime.now();
    if (_lastHandledAt != null &&
        now.difference(_lastHandledAt!).inMilliseconds < 220) {
      return true;
    }
    for (int i = _entries.length - 1; i >= 0; i--) {
      if (_entries[i].enabled) {
        _lastHandledAt = now;
        _entries[i].onBack();
        return true;
      }
    }
    return false;
  }
}

class _BackHandlerEntry {
  final Object token;
  final bool enabled;
  final VoidCallback onBack;

  const _BackHandlerEntry(this.token, this.enabled, this.onBack);
}

/// 声明式条件返回处理组件（对标 Compose `BackHandler`）。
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

  @override
  void initState() {
    super.initState();
    TvBackDispatcher.instance._register(
      _BackHandlerEntry(_token, widget.enabled, widget.onBack),
    );
  }

  @override
  void didUpdateWidget(TvBackHandler oldWidget) {
    super.didUpdateWidget(oldWidget);
    TvBackDispatcher.instance._update(_token, widget.enabled, widget.onBack);
  }

  @override
  void dispose() {
    TvBackDispatcher.instance._unregister(_token);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// 全局/路由级唯一返回根容器（封装单一 `PopScope`）。
class TvBackRoot extends StatefulWidget {
  final Widget child;

  /// 当栈内没有任何启用的 [TvBackHandler] 时调用（例如首页顶栏双击退出判断）。
  /// 若返回 `false`，则继续允许系统原生出栈/退出。
  final bool Function()? onUnhandledBack;

  /// 当 `canPop == true` 且系统原生出栈实际发生时回调（例如播放器退出时立即静音）。
  final VoidCallback? onNativePop;

  /// 是否允许直接原生出栈/退出（为 `true` 且无启用处理器时，`PopScope.canPop` 为 `true`）。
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
  @override
  void initState() {
    super.initState();
    TvBackDispatcher.instance.addListener(_onDispatcherChanged);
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
    final hasHandler = TvBackDispatcher.instance.hasEnabledHandler;
    final canPop = !hasHandler && widget.allowNativePopWhenUnhandled;

    return PopScope(
      canPop: canPop,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          widget.onNativePop?.call();
          return;
        }
        if (TvBackDispatcher.instance.handleTopBack()) return;
        widget.onUnhandledBack?.call();
      },
      child: widget.child,
    );
  }
}
