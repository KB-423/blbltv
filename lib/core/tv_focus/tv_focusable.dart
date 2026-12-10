import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../theme/tv_design_system.dart';
import 'tv_focus_coordinator.dart';
import 'tv_focus_group.dart';
import 'tv_focus_id.dart';
import 'tv_focus_requester.dart';
import 'tv_focus_runtime.dart';
import 'tv_focus_scope.dart';
import 'tv_focus_types.dart';

typedef TvDirectionCallback = bool Function(TraversalDirection direction);
typedef TvFocusBuilder = Widget Function(BuildContext context, bool isFocused, Widget child);

/// TV 通用可聚焦交互单元。
///
/// FocusNode 身份在 Element 生命周期内保持稳定；播放/选中状态变化不得替换
/// 节点。需要动态重建时，由上层使用稳定 ValueKey 重建整个 Item。
class TvFocusable extends StatefulWidget {
  final TvFocusId? id;
  final String? stableKey;
  final FocusNode? focusNode;
  final TvFocusRequester? requester;
  final double? focusOrder;
  final bool autofocus;
  final bool isEntry;
  final bool enabled;
  final bool excludeChildFocus;
  final bool enableEffects;
  final bool includeSemantics;
  final String? semanticLabel;
  final double focusScale;
  final BorderRadius borderRadius;
  final TvFocusScrollPolicy scrollPolicy;
  final Map<TraversalDirection, TvFocusRedirect> focusProperties;
  final VoidCallback? onSelect;
  final VoidCallback? onLongSelect;
  final ValueChanged<bool>? onFocusChange;
  final ValueChanged<TvFocusEvent>? onFocusEvent;
  final ValueChanged<bool>? onPressedChange;
  final TvDirectionCallback? onDirection;
  final TvFocusBuilder? builder;
  final Widget child;

  const TvFocusable({
    super.key,
    this.id,
    this.stableKey,
    this.focusNode,
    this.requester,
    this.focusOrder,
    this.autofocus = false,
    this.isEntry = false,
    this.enabled = true,
    this.excludeChildFocus = true,
    this.enableEffects = true,
    this.includeSemantics = true,
    this.semanticLabel,
    this.focusScale = 1.04,
    this.borderRadius = const BorderRadius.all(Radius.circular(12)),
    this.scrollPolicy = TvFocusScrollPolicy.ensureVisible,
    this.focusProperties = const {},
    this.onSelect,
    this.onLongSelect,
    this.onFocusChange,
    this.onFocusEvent,
    this.onPressedChange,
    this.onDirection,
    this.builder,
    required this.child,
  });

  @override
  State<TvFocusable> createState() => _TvFocusableState();
}

class _TvFocusableState extends State<TvFocusable> {
  late final FocusNode _node;
  late final bool _ownsNode;
  final Object _token = Object();
  final Object _requesterToken = Object();
  bool _isFocused = false;
  bool _registered = false;
  String _stableKey = '';
  Timer? _longPressTimer;
  bool _selectKeyDown = false;
  bool _longPressTriggered = false;
  bool _isPressed = false;
  StreamSubscription<TvFocusEvent>? _eventSubscription;
  TvFocusRequester? _attachedRequester;
  TvFocusGroupController? _parentGroup;
  TvFocusScopeController? _ownerScope;

  @override
  void initState() {
    super.initState();
    _ownsNode = widget.focusNode == null;
    _node = widget.focusNode ?? FocusNode(debugLabel: widget.stableKey ?? widget.id?.key);
    _stableKey =
        widget.stableKey ??
        widget.id?.key ??
        _node.debugLabel ??
        'target:${identityHashCode(_node)}';
    _attachRequester();
    TvFocusMarks.isEntry[_node] = widget.isEntry;
    _scheduleRegistration();
    _subscribeToRuntimeEvents();
  }

  @override
  void didUpdateWidget(TvFocusable oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.focusNode, widget.focusNode)) {
      assert(
        false,
        'TvFocusable 不允许在 Element 生命周期内更换 FocusNode。'
        '请使用稳定 ValueKey 重建整个列表项。',
      );
    }
    if (!identical(oldWidget.requester, widget.requester)) {
      _detachRequester();
      _attachRequester();
    }

    final nextStableKey = widget.stableKey ?? widget.id?.key ?? _node.debugLabel ?? _stableKey;
    if (nextStableKey != _stableKey) {
      _unregister();
      _stableKey = nextStableKey;
      _attachRequester();
    }
    TvFocusMarks.isEntry[_node] = widget.isEntry;
    _scheduleRegistration();
  }

  int? _lazyItemIndex;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final parentGroup = TvFocusGroup.maybeOf(context);
    final ownerScope = TvFocusScope.maybeOf(context);
    final inheritedIndex = TvLazyItemIndexScope.maybeOf(context);
    if (!identical(parentGroup, _parentGroup) ||
        !identical(ownerScope, _ownerScope) ||
        inheritedIndex != _lazyItemIndex) {
      _parentGroup = parentGroup;
      _ownerScope = ownerScope;
      _lazyItemIndex = inheritedIndex;
      _scheduleRegistration();
    }
  }

  void _attachRequester() {
    final requester = widget.requester;
    if (requester == null) return;
    requester.attachNode(_node, token: _requesterToken, stableKey: _stableKey);
    _attachedRequester = requester;
  }

  void _detachRequester() {
    _attachedRequester?.detach(_requesterToken);
    _attachedRequester = null;
  }

  void _scheduleRegistration() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final runtime = TvFocusRuntime.current;
      if (runtime == null) return;
      if (!_registered) {
        runtime.registerTarget(
          token: _token,
          node: _node,
          stableKey: _stableKey,
          focusOrder: widget.focusOrder,
          lazyIndex: _lazyItemIndex,
          requester: _attachedRequester,
          parentGroup: _parentGroup,
          ownerScope: _ownerScope,
          focusProperties: widget.focusProperties,
          scrollPolicy: widget.scrollPolicy,
          enabled: () => mounted && widget.enabled,
        );
        _registered = true;
      } else {
        runtime.updateTarget(
          _token,
          focusProperties: widget.focusProperties,
          focusOrder: widget.focusOrder,
          lazyIndex: _lazyItemIndex,
          scrollPolicy: widget.scrollPolicy,
          enabled: () => mounted && widget.enabled,
        );
      }
      if (widget.id != null) {
        TvFocusCoordinator.instance.registerNode(widget.id!, _node, _token);
      }
    });
  }

  void _unregister() {
    TvFocusRuntime.current?.unregisterTarget(_token);
    if (widget.id != null) {
      TvFocusCoordinator.instance.unregister(widget.id!, _token);
    }
    _registered = false;
  }

  void _subscribeToRuntimeEvents() {
    final runtime = TvFocusRuntime.current;
    if (runtime == null) return;
    _eventSubscription = runtime.events.listen((event) {
      if (!mounted) return;
      final current = event.current;
      if (current == null || !_isNodeWithinTarget(current)) return;
      widget.onFocusEvent?.call(event);
    });
  }

  bool _isNodeWithinTarget(FocusNode node) {
    FocusNode? cursor = node;
    while (cursor != null) {
      if (identical(cursor, _node)) return true;
      cursor = cursor.parent;
    }
    return false;
  }

  @override
  void dispose() {
    _longPressTimer?.cancel();
    _eventSubscription?.cancel();
    _unregister();
    _detachRequester();
    if (_ownsNode) _node.dispose();
    super.dispose();
  }

  bool _isSelectKey(LogicalKeyboardKey key) {
    return key == LogicalKeyboardKey.select ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.gameButtonA;
  }

  void _setPressed(bool pressed) {
    if (_isPressed == pressed) return;
    _isPressed = pressed;
    widget.onPressedChange?.call(pressed);
  }

  TraversalDirection? _directionForKey(LogicalKeyboardKey key) {
    if (key == LogicalKeyboardKey.arrowUp) return TraversalDirection.up;
    if (key == LogicalKeyboardKey.arrowDown) return TraversalDirection.down;
    if (key == LogicalKeyboardKey.arrowLeft) return TraversalDirection.left;
    if (key == LogicalKeyboardKey.arrowRight) return TraversalDirection.right;
    return null;
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (!widget.enabled) return KeyEventResult.ignored;
    final key = event.logicalKey;

    if (event is KeyDownEvent) {
      final direction = _directionForKey(key);
      if (direction != null && widget.onDirection != null && widget.onDirection!(direction)) {
        return KeyEventResult.handled;
      }

      if (_isSelectKey(key)) {
        if (_selectKeyDown) return KeyEventResult.handled;
        _selectKeyDown = true;
        _longPressTriggered = false;
        _setPressed(true);
        _longPressTimer?.cancel();
        if (widget.onLongSelect != null) {
          _longPressTimer = Timer(const Duration(milliseconds: 500), () {
            if (!mounted || !_selectKeyDown) return;
            _longPressTriggered = true;
            widget.onLongSelect?.call();
          });
        }
        return KeyEventResult.handled;
      }
    } else if (event is KeyUpEvent) {
      if (_isSelectKey(key) && _selectKeyDown) {
        _selectKeyDown = false;
        _longPressTimer?.cancel();
        _longPressTimer = null;
        _setPressed(false);
        if (!_longPressTriggered) {
          widget.onSelect?.call();
        }
        _longPressTriggered = false;
        return KeyEventResult.handled;
      }
    } else if (event is KeyRepeatEvent && _isSelectKey(key)) {
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final motionDuration = resolveTvMotion(context, TvDesignSystem.dark.motionFast);
    Widget content = widget.builder != null
        ? widget.builder!(context, _isFocused, widget.child)
        : (widget.enableEffects
              ? AnimatedScale(
                  scale: _isFocused ? widget.focusScale : 1.0,
                  duration: motionDuration,
                  curve: Curves.easeOutCubic,
                  child: AnimatedContainer(
                    duration: motionDuration,
                    curve: Curves.easeOutCubic,
                    decoration: BoxDecoration(
                      borderRadius: widget.borderRadius,
                      border: _isFocused ? Border.all(color: scheme.primary, width: 2.0) : null,
                      boxShadow: _isFocused
                          ? [
                              BoxShadow(
                                color: scheme.primary.withValues(alpha: 0.28),
                                blurRadius: 28,
                                spreadRadius: 2,
                              ),
                            ]
                          : null,
                    ),
                    child: widget.child,
                  ),
                )
              : widget.child);

    if (widget.enabled && (widget.onSelect != null || widget.onLongSelect != null)) {
      content = GestureDetector(
        behavior: HitTestBehavior.translucent,
        excludeFromSemantics: true,
        onTapDown: (_) => _setPressed(true),
        onTapCancel: () => _setPressed(false),
        onTapUp: (_) => _setPressed(false),
        onTap: () {
          if (!_node.hasFocus && _node.canRequestFocus) {
            _node.requestFocus();
          }
          widget.onSelect?.call();
        },
        onLongPress: () {
          _setPressed(false);
          if (!_node.hasFocus && _node.canRequestFocus) {
            _node.requestFocus();
          }
          widget.onLongSelect?.call();
        },
        child: content,
      );
    }

    if (widget.includeSemantics) {
      content = Semantics(
        container: true,
        focusable: widget.enabled,
        focused: _isFocused,
        enabled: widget.enabled,
        button: widget.onSelect != null || widget.onLongSelect != null,
        label: widget.semanticLabel,
        onTap: widget.enabled ? widget.onSelect : null,
        onLongPress: widget.enabled ? widget.onLongSelect : null,
        child: content,
      );
    }

    return Focus(
      focusNode: _node,
      includeSemantics: !widget.includeSemantics,
      autofocus: widget.enabled && widget.autofocus,
      canRequestFocus: widget.enabled,
      descendantsAreFocusable: widget.enabled && !widget.excludeChildFocus,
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
