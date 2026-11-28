import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// 全局 TV 焦点根容器（替代第三方 `Dpad.wrap()`）。
///
/// 职责：
/// 1. 挂载根级方向键意图映射（方向键 + 调试 WASD，文本编辑态自动放行）；
/// 2. 统一监听菜单键 (`contextMenu` / `keyF`)；
/// 3. 将全局方向寻焦交由 [ReadingOrderTraversalPolicy] 与各子树 [TvFocusGroup] 协作完成。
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
  @override
  void initState() {
    super.initState();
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
    if (key == LogicalKeyboardKey.keyW) {
      FocusManager.instance.primaryFocus?.focusInDirection(TraversalDirection.up);
      return true;
    }
    if (key == LogicalKeyboardKey.keyS) {
      FocusManager.instance.primaryFocus
          ?.focusInDirection(TraversalDirection.down);
      return true;
    }
    if (key == LogicalKeyboardKey.keyA) {
      FocusManager.instance.primaryFocus
          ?.focusInDirection(TraversalDirection.left);
      return true;
    }
    if (key == LogicalKeyboardKey.keyD) {
      FocusManager.instance.primaryFocus
          ?.focusInDirection(TraversalDirection.right);
      return true;
    }
    return false;
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_onGlobalFocusChanged);
    HardwareKeyboard.instance.removeHandler(_onHardwareKey);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FocusTraversalGroup(
      policy: ReadingOrderTraversalPolicy(),
      child: widget.child,
    );
  }
}
