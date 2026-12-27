import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'tv_focus_runtime.dart';
import 'tv_focus_scope.dart';

typedef TvKeyEventHandler = bool Function(KeyEvent event);

/// 声明式、感知路由栈与焦点域的遥控器/键盘事件处理器。
///
/// 统一收口业务层原本散落的 `HardwareKeyboard.instance.addHandler`：
/// 1. 自动遵循 `enabled` 与组件生命周期，销毁时注销监听；
/// 2. 当 `requireCurrentRoute == true` 时，利用 [isTvRouteCurrentInHierarchy]
///    自动屏蔽被模态弹层或根路由（含嵌套 `ShellRoute`）覆盖的页面按键；
/// 3. 当 `requireActiveScope == true` 时，若当前存在活跃焦点域链，
///    仅在所属 [TvFocusScope] 位于活跃链上时响应；
/// 4. 默认放行系统音量键（`audioVolumeUp`/`audioVolumeDown`/`audioVolumeMute`）。
class TvKeyScope extends StatefulWidget {
  final bool enabled;
  final bool requireCurrentRoute;
  final bool requireActiveScope;
  final bool allowVolumeKeys;
  final TvKeyEventHandler onKeyEvent;
  final Widget child;

  const TvKeyScope({
    super.key,
    required this.onKeyEvent,
    required this.child,
    this.enabled = true,
    this.requireCurrentRoute = true,
    this.requireActiveScope = true,
    this.allowVolumeKeys = false,
  });

  @override
  State<TvKeyScope> createState() => _TvKeyScopeState();
}

class _TvKeyScopeState extends State<TvKeyScope> {
  bool _isRouteCurrent = true;
  String? _enclosingScopeKey;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handleKey);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _isRouteCurrent = isTvRouteCurrentInHierarchy(context);
    _enclosingScopeKey = TvFocusScope.maybeOf(context)?.focusStableKey;
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleKey);
    super.dispose();
  }

  bool _isSystemVolumeKey(LogicalKeyboardKey key) {
    return key == LogicalKeyboardKey.audioVolumeUp ||
        key == LogicalKeyboardKey.audioVolumeDown ||
        key == LogicalKeyboardKey.audioVolumeMute;
  }

  bool _handleKey(KeyEvent event) {
    if (!mounted || !widget.enabled) return false;
    if (!widget.allowVolumeKeys && _isSystemVolumeKey(event.logicalKey)) {
      return false;
    }
    if (widget.requireCurrentRoute) {
      if (!_isRouteCurrent) return false;
      if (!TvRouteFocusScope.isCurrentOf(context, listen: false)) {
        return false;
      }
    }
    if (widget.requireActiveScope && _enclosingScopeKey != null) {
      final runtime = TvFocusRuntime.current;
      if (runtime != null &&
          runtime.activeScopeChainKeys.isNotEmpty &&
          !runtime.isScopeInActiveChain(_enclosingScopeKey!)) {
        return false;
      }
    }
    return widget.onKeyEvent(event);
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}
