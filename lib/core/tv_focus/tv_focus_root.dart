import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'tv_focus_coordinator.dart';
import 'tv_focus_runtime.dart';
import 'tv_focus_scope.dart';

/// 全局 TV 焦点根容器（替代第三方 `Dpad.wrap()`）。
///
/// 职责：
/// 1. 挂载根级方向键意图映射（方向键 + 调试 WASD，文本编辑态自动放行）；
/// 2. 统一监听菜单键 (`contextMenu` / `keyF`)；
/// 3. 安装 [TvFocusRuntime]，由活动 Scope、复合 Group 与空间寻焦共同完成方向解析。
class TvFocusRoot extends StatefulWidget {
  final Widget child;
  final VoidCallback? onMenu;
  final ValueChanged<FocusNode?>? onFocusChange;

  const TvFocusRoot({
    super.key,
    required this.child,
    this.onMenu,
    this.onFocusChange,
  });

  /// 便捷构建 `MaterialApp.builder` / `MaterialApp.router(builder: ...)` 回调。
  static Widget Function(BuildContext, Widget?) wrap({
    VoidCallback? onMenu,
    ValueChanged<FocusNode?>? onFocusChange,
    Widget Function(BuildContext, Widget?)? childBuilder,
  }) {
    return (context, child) {
      final resolvedChild = childBuilder != null
          ? childBuilder(context, child)
          : (child ?? const SizedBox.shrink());
      return TvFocusRoot(
        onMenu: onMenu,
        onFocusChange: onFocusChange,
        child: resolvedChild,
      );
    };
  }

  @override
  State<TvFocusRoot> createState() => _TvFocusRootState();
}

class _TvFocusRootState extends State<TvFocusRoot> {
  late final TvFocusRuntime _runtime;

  @override
  void initState() {
    super.initState();
    _runtime = TvFocusRuntime.install();
    FocusManager.instance.addListener(_onGlobalFocusChanged);
    HardwareKeyboard.instance.addHandler(_onHardwareKey);
  }

  void _onGlobalFocusChanged() {
    widget.onFocusChange?.call(FocusManager.instance.primaryFocus);
  }

  bool _isEditingText() {
    final primary = FocusManager.instance.primaryFocus;
    final ctx = primary?.context;
    if (ctx == null) return false;
    return ctx.widget is EditableText ||
        ctx.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  bool _onHardwareKey(KeyEvent event) {
    if (event is! KeyDownEvent) return false;
    if (_isEditingText()) return false;

    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.contextMenu ||
        key == LogicalKeyboardKey.keyF) {
      widget.onMenu?.call();
      return widget.onMenu != null;
    }

    // 调试快捷键 WASD 映射至方向焦点
    final primary = FocusManager.instance.primaryFocus;
    if (primary == null) return false;
    if (key == LogicalKeyboardKey.keyW) {
      _runtime.moveFocus(primary, TraversalDirection.up);
      return true;
    }
    if (key == LogicalKeyboardKey.keyS) {
      _runtime.moveFocus(primary, TraversalDirection.down);
      return true;
    }
    if (key == LogicalKeyboardKey.keyA) {
      _runtime.moveFocus(primary, TraversalDirection.left);
      return true;
    }
    if (key == LogicalKeyboardKey.keyD) {
      _runtime.moveFocus(primary, TraversalDirection.right);
      return true;
    }
    return false;
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_onGlobalFocusChanged);
    HardwareKeyboard.instance.removeHandler(_onHardwareKey);
    _runtime.disposeRuntime();
    TvFocusCoordinator.instance.clearAll();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TvFocusScope(
      stableKey: '__tv_focus_root__',
      isRoot: true,
      child: FocusTraversalGroup(
        policy: TvFocusTraversalPolicy(),
        child: widget.child,
      ),
    );
  }
}
