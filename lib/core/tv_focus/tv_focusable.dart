import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'tv_focus_coordinator.dart';
import 'tv_focus_group.dart';
import 'tv_focus_id.dart';

typedef TvDirectionCallback = bool Function(TraversalDirection direction);
typedef TvFocusBuilder = Widget Function(
  BuildContext context,
  bool isFocused,
  Widget child,
);

/// TV 通用可聚焦交互单元（对标 Compose for TV `Modifier.focusable()` + `TvClickable`）。
///
/// 统一处理：
/// - 遥控器确认键 (`Select` / `Enter` / `NumpadEnter` / `GameButtonA`) 短按 `onSelect` 与长按 `onLongSelect`
/// - 方向键前置拦截 `onDirection`
/// - 命名焦点自动注册 (`id`) 与区域入口标记 (`isEntry`)
/// - 10-foot UI 焦点缩放/边框/微光动效（也可通过 `builder` 完全自定义）
class TvFocusable extends StatefulWidget {
  final TvFocusId? id;
  final FocusNode? focusNode;
  final bool autofocus;
  final bool isEntry;
  final bool excludeChildFocus;
  final bool enableEffects;
  final double focusScale;
  final BorderRadius borderRadius;
  final VoidCallback? onSelect;
  final VoidCallback? onLongSelect;
  final ValueChanged<bool>? onFocusChange;
  final TvDirectionCallback? onDirection;
  final TvFocusBuilder? builder;
  final Widget child;

  const TvFocusable({
    super.key,
    this.id,
    this.focusNode,
    this.autofocus = false,
    this.isEntry = false,
    this.excludeChildFocus = true,
    this.enableEffects = true,
    this.focusScale = 1.04,
    this.borderRadius = const BorderRadius.all(Radius.circular(12)),
    this.onSelect,
    this.onLongSelect,
    this.onFocusChange,
    this.onDirection,
    this.builder,
    required this.child,
  });

  @override
  State<TvFocusable> createState() => _TvFocusableState();
}

class _TvFocusableState extends State<TvFocusable> {
  FocusNode? _ownedNode;
  final Object _token = Object();
  bool _isFocused = false;
  Timer? _longPressTimer;
  bool _longPressTriggered = false;

  FocusNode get _effectiveNode => widget.focusNode ?? _ownedNode!;

  @override
  void initState() {
    super.initState();
    if (widget.focusNode == null) {
      _ownedNode = FocusNode(debugLabel: widget.id?.key);
    }
    TvFocusMarks.isEntry[_effectiveNode] = widget.isEntry;
    if (widget.id != null) {
      TvFocusCoordinator.instance.registerNode(widget.id!, _effectiveNode, _token);
    }
  }

  @override
  void didUpdateWidget(TvFocusable oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      if (oldWidget.id != null) {
        TvFocusCoordinator.instance.unregister(oldWidget.id!, _token);
      }
      if (widget.focusNode == null && _ownedNode == null) {
        _ownedNode = FocusNode(debugLabel: widget.id?.key);
      } else if (widget.focusNode != null && _ownedNode != null) {
        _ownedNode!.dispose();
        _ownedNode = null;
      }
      if (widget.id != null) {
        TvFocusCoordinator.instance.registerNode(widget.id!, _effectiveNode, _token);
      }
    } else if (oldWidget.id != widget.id) {
      if (oldWidget.id != null) {
        TvFocusCoordinator.instance.unregister(oldWidget.id!, _token);
      }
      if (widget.id != null) {
        TvFocusCoordinator.instance.registerNode(widget.id!, _effectiveNode, _token);
      }
    }
    TvFocusMarks.isEntry[_effectiveNode] = widget.isEntry;
  }

  @override
  void dispose() {
    _longPressTimer?.cancel();
    if (widget.id != null) {
      TvFocusCoordinator.instance.unregister(widget.id!, _token);
    }
    _ownedNode?.dispose();
    super.dispose();
  }

  bool _isSelectKey(LogicalKeyboardKey key) {
    return key == LogicalKeyboardKey.select ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.gameButtonA;
  }

  TraversalDirection? _directionForKey(LogicalKeyboardKey key) {
    if (key == LogicalKeyboardKey.arrowUp) return TraversalDirection.up;
    if (key == LogicalKeyboardKey.arrowDown) return TraversalDirection.down;
    if (key == LogicalKeyboardKey.arrowLeft) return TraversalDirection.left;
    if (key == LogicalKeyboardKey.arrowRight) return TraversalDirection.right;
    return null;
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    final key = event.logicalKey;

    if (event is KeyDownEvent) {
      final dir = _directionForKey(key);
      if (dir != null && widget.onDirection != null) {
        if (widget.onDirection!(dir)) {
          return KeyEventResult.handled;
        }
      }

      if (_isSelectKey(key)) {
        if (widget.onLongSelect != null) {
          _longPressTriggered = false;
          _longPressTimer?.cancel();
          _longPressTimer = Timer(const Duration(milliseconds: 500), () {
            _longPressTriggered = true;
            widget.onLongSelect?.call();
          });
          return KeyEventResult.handled;
        } else if (widget.onSelect != null) {
          widget.onSelect!();
          return KeyEventResult.handled;
        }
      }
    } else if (event is KeyUpEvent) {
      if (_isSelectKey(key) && widget.onLongSelect != null) {
        _longPressTimer?.cancel();
        _longPressTimer = null;
        if (!_longPressTriggered) {
          widget.onSelect?.call();
        }
        _longPressTriggered = false;
        return KeyEventResult.handled;
      }
    }

    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    Widget content = widget.builder != null
        ? widget.builder!(context, _isFocused, widget.child)
        : (widget.enableEffects
            ? AnimatedScale(
                scale: _isFocused ? widget.focusScale : 1.0,
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                  decoration: BoxDecoration(
                    borderRadius: widget.borderRadius,
                    border: _isFocused
                        ? Border.all(color: Colors.white, width: 2.0)
                        : null,
                    boxShadow: _isFocused
                        ? [
                            BoxShadow(
                              color: Colors.white.withValues(alpha: 0.22),
                              blurRadius: 16,
                              spreadRadius: 1,
                            ),
                          ]
                        : null,
                  ),
                  child: widget.child,
                ),
              )
            : widget.child);

    if (widget.onSelect != null || widget.onLongSelect != null) {
      content = GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () {
          if (!_effectiveNode.hasFocus && _effectiveNode.canRequestFocus) {
            _effectiveNode.requestFocus();
          }
          widget.onSelect?.call();
        },
        onLongPress: () {
          if (!_effectiveNode.hasFocus && _effectiveNode.canRequestFocus) {
            _effectiveNode.requestFocus();
          }
          widget.onLongSelect?.call();
        },
        child: content,
      );
    }

    return Focus(
      focusNode: _effectiveNode,
      autofocus: widget.autofocus,
      descendantsAreFocusable: !widget.excludeChildFocus,
      onFocusChange: (focused) {
        if (_isFocused != focused) {
          setState(() => _isFocused = focused);
        }
        widget.onFocusChange?.call(focused);
      },
      onKeyEvent: _handleKeyEvent,
      child: content,
    );
  }
}
