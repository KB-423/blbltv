import 'package:flutter/widgets.dart';

import 'tv_focus_coordinator.dart';
import 'tv_focus_id.dart';
import 'tv_focus_requester.dart';
import 'tv_focus_runtime.dart';
import 'tv_focus_scope.dart';
import 'tv_focus_types.dart';

/// 声明式复合焦点区域。
///
/// Group 本身是一个逻辑候选；父层只选择 Group，真正进入后再由 Runtime
/// 按 restore/entry/nearest 策略解析直接子 Target 或子 Group。
class TvFocusGroup extends StatefulWidget {
  final TvFocusId? id;
  final String? stableKey;
  final String? memoryKey;
  final double? focusOrder;
  final TvEnterBehavior enter;
  final TvEdgeBehavior horizontalEdge;
  final TvEdgeBehavior verticalEdge;
  final TvEdgeBehavior? leftEdge;
  final TvEdgeBehavior? rightEdge;
  final TvEdgeBehavior? upEdge;
  final TvEdgeBehavior? downEdge;
  final Map<TraversalDirection, TvFocusRedirect> directionalExits;
  final TvFocusEnterCallback? onEnter;
  final TvFocusRequester? entryRequester;
  final ValueChanged<TraversalDirection>? onEdge;
  final ValueChanged<bool>? onFocusChange;
  final TvFocusId? Function(TraversalDirection direction)? onExit;
  final bool enabled;
  final double? pivotAlignment;
  final TvFocusMaterializeItemCallback? onMaterializeItem;
  final String? debugLabel;
  final Widget child;

  const TvFocusGroup({
    super.key,
    this.id,
    this.stableKey,
    this.memoryKey,
    this.focusOrder,
    this.enter = TvEnterBehavior.restore,
    this.horizontalEdge = TvEdgeBehavior.leave,
    this.verticalEdge = TvEdgeBehavior.leave,
    this.leftEdge,
    this.rightEdge,
    this.upEdge,
    this.downEdge,
    this.directionalExits = const {},
    this.onEnter,
    this.entryRequester,
    this.onEdge,
    this.onFocusChange,
    this.onExit,
    this.enabled = true,
    this.pivotAlignment,
    this.onMaterializeItem,
    this.debugLabel,
    required this.child,
  });

  static TvFocusGroupController? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<_TvFocusGroupInherited>()
        ?.group;
  }

  @override
  State<TvFocusGroup> createState() => _TvFocusGroupState();
}

class _TvFocusGroupState extends State<TvFocusGroup>
    implements TvFocusGroupHandle, TvFocusGroupController {
  late final FocusNode _groupNode;
  late final TvFocusRequester _groupRequester;
  final Object _token = Object();
  bool _hasFocus = false;
  bool _registered = false;
  String _stableKey = '';
  TvFocusGroupController? _parentGroup;
  TvFocusScopeController? _ownerScope;

  @override
  FocusNode? get scopeNode => _groupNode;

  @override
  String get focusStableKey => _stableKey;

  @override
  double? get focusOrder => widget.focusOrder;

  @override
  FocusNode get focusGroupNode => _groupNode;

  @override
  bool get focusEnabled => widget.enabled;

  @override
  double? get focusPivotAlignment => widget.pivotAlignment;

  @override
  TvEnterBehavior get focusEnterBehavior => widget.enter;

  @override
  Object? get focusEntryRequester => widget.entryRequester;

  @override
  TvFocusMaterializeItemCallback? get focusMaterializeItem =>
      widget.onMaterializeItem;

  @override
  void initState() {
    super.initState();
    _stableKey =
        widget.stableKey ??
        widget.memoryKey ??
        widget.id?.key ??
        'group:${identityHashCode(_token)}';
    _groupNode = FocusNode(
      debugLabel: widget.debugLabel ?? _stableKey,
      skipTraversal: true,
      canRequestFocus: false,
    );
    _groupRequester = TvFocusRequester()
      ..attachGroup(this, token: _token, stableKey: _stableKey);
    _scheduleRegistration();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final parentGroup = TvFocusGroup.maybeOf(context);
    final ownerScope = TvFocusScope.maybeOf(context);
    if (!identical(parentGroup, _parentGroup) ||
        !identical(ownerScope, _ownerScope)) {
      _parentGroup = parentGroup;
      _ownerScope = ownerScope;
      _scheduleRegistration();
    }
  }

  @override
  void didUpdateWidget(TvFocusGroup oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextStableKey =
        widget.stableKey ?? widget.memoryKey ?? widget.id?.key ?? _stableKey;
    final stableKeyChanged = nextStableKey != _stableKey;
    final idChanged = widget.id != oldWidget.id;
    if (stableKeyChanged || idChanged) {
      if (oldWidget.id != null) {
        TvFocusCoordinator.instance.unregister(oldWidget.id!, _token);
      }
      if (stableKeyChanged) {
        _unregister();
        _stableKey = nextStableKey;
        _groupNode.debugLabel = _stableKey;
        _groupRequester.attachGroup(this, token: _token, stableKey: _stableKey);
      }
      _scheduleRegistration();
    }
  }

  void _scheduleRegistration() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_registered) _unregister();
      TvFocusRuntime.current?.registerGroup(
        this,
        _token,
        parentGroup: _parentGroup,
        ownerScope: _ownerScope,
      );
      if (widget.id != null) {
        TvFocusCoordinator.instance.registerGroup(widget.id!, this, _token);
      }
      _registered = true;
    });
  }

  void _unregister() {
    TvFocusRuntime.current?.unregisterGroup(_token);
    if (widget.id != null) {
      TvFocusCoordinator.instance.unregister(widget.id!, _token);
    }
    _registered = false;
  }

  @override
  void dispose() {
    _unregister();
    _groupRequester.detach(_token);
    _groupNode.dispose();
    super.dispose();
  }

  @override
  bool focusRestoredOrEntry() {
    return _groupRequester.requestFocusNow(reason: TvFocusReason.programmatic);
  }

  @override
  TvFocusRedirect focusOnEnter(TraversalDirection direction) {
    return widget.onEnter?.call(direction) ??
        const TvFocusRedirect.defaultTraversal();
  }

  @override
  TvFocusRedirect focusOnExit(TraversalDirection direction) {
    final explicit = widget.directionalExits[direction];
    if (explicit != null && !explicit.isDefault) {
      return explicit;
    }
    final legacyTarget = widget.onExit?.call(direction);
    if (legacyTarget != null) {
      return TvFocusRedirect.to(legacyTarget.key);
    }
    return const TvFocusRedirect.defaultTraversal();
  }

  @override
  TvEdgeBehavior focusEdgeFor(TraversalDirection direction) {
    switch (direction) {
      case TraversalDirection.left:
        return widget.leftEdge ?? widget.horizontalEdge;
      case TraversalDirection.right:
        return widget.rightEdge ?? widget.horizontalEdge;
      case TraversalDirection.up:
        return widget.upEdge ?? widget.verticalEdge;
      case TraversalDirection.down:
        return widget.downEdge ?? widget.verticalEdge;
    }
  }

  @override
  void focusNotifyEdge(TraversalDirection direction) {
    widget.onEdge?.call(direction);
  }

  void _handleFocusChange(bool focused) {
    if (_hasFocus == focused) return;
    _hasFocus = focused;
    widget.onFocusChange?.call(focused);
  }

  @override
  Widget build(BuildContext context) {
    return _TvFocusGroupInherited(
      group: this,
      child: Focus(
        focusNode: _groupNode,
        skipTraversal: true,
        canRequestFocus: false,
        descendantsAreFocusable: widget.enabled,
        onFocusChange: _handleFocusChange,
        child: FocusTraversalGroup(
          policy: TvFocusTraversalPolicy(),
          child: widget.child,
        ),
      ),
    );
  }
}

class _TvFocusGroupInherited extends InheritedWidget {
  final TvFocusGroupController group;

  const _TvFocusGroupInherited({required this.group, required super.child});

  @override
  bool updateShouldNotify(_TvFocusGroupInherited oldWidget) {
    return !identical(group, oldWidget.group);
  }
}

/// 由懒加载列表（TvLazyRow/TvLazyColumn/TvLazyGrid）为子项注入的逻辑索引，
/// 供 [TvFocusable] 与 [TvFocusRuntime] 在子项被视口回收后通过状态对象按需复原焦点。
class TvLazyItemIndexScope extends InheritedWidget {
  final int index;

  const TvLazyItemIndexScope({
    super.key,
    required this.index,
    required super.child,
  });

  static int? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<TvLazyItemIndexScope>()
        ?.index;
  }

  @override
  bool updateShouldNotify(TvLazyItemIndexScope oldWidget) {
    return index != oldWidget.index;
  }
}
