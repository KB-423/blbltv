import 'dart:async';
import 'dart:collection';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'tv_focus_geometry.dart';
import 'tv_focus_requester.dart';
import 'tv_focus_scope.dart';
import 'tv_focus_types.dart';

class _TvScopeRecord {
  final TvFocusScopeController handle;
  final TvFocusScopeController? parentScope;
  final Object token;
  int activationOrder;

  _TvScopeRecord({
    required this.handle,
    required this.parentScope,
    required this.token,
    required this.activationOrder,
  });
}

class _TvGroupRecord {
  final TvFocusGroupController handle;
  final TvFocusGroupController? parentGroup;
  final TvFocusScopeController? ownerScope;
  final Object token;

  _TvGroupRecord({
    required this.handle,
    required this.parentGroup,
    required this.ownerScope,
    required this.token,
  });

  String get stableKey => handle.focusStableKey;
  FocusNode get node => handle.focusGroupNode;
}

class _TvTargetRecord {
  final FocusNode node;
  final String stableKey;
  final double? focusOrder;
  final int? lazyIndex;
  final Object token;
  final TvFocusRequester? requester;
  final TvFocusGroupController? parentGroup;
  final TvFocusScopeController? ownerScope;
  final Map<TraversalDirection, TvFocusRedirect> focusProperties;
  final TvFocusScrollPolicy scrollPolicy;
  final bool Function() enabled;

  _TvTargetRecord({
    required this.node,
    required this.stableKey,
    required this.focusOrder,
    required this.lazyIndex,
    required this.token,
    required this.requester,
    required this.parentGroup,
    required this.ownerScope,
    required this.focusProperties,
    required this.scrollPolicy,
    required this.enabled,
  });

  bool get isEnabled => enabled();
}

class _TvFocusOrigin {
  final String? scopeKey;
  final String? groupKey;
  final String? targetKey;
  final Rect? rect;

  const _TvFocusOrigin({
    required this.scopeKey,
    required this.groupKey,
    required this.targetKey,
    required this.rect,
  });
}

class _TvCandidateMove {
  final TvFocusCandidate<_TvMoveTarget> candidate;
  final _TvMoveTarget moveTarget;

  const _TvCandidateMove(this.candidate, this.moveTarget);
}

sealed class _TvMoveTarget {
  const _TvMoveTarget();
}

class _TvTargetMove extends _TvMoveTarget {
  final _TvTargetRecord target;
  const _TvTargetMove(this.target);
}

class _TvGroupMove extends _TvMoveTarget {
  final _TvGroupRecord group;
  const _TvGroupMove(this.group);
}

/// Compose for TV 等价焦点运行时。
///
/// 该运行时负责逻辑 Scope/Group/Target 树、方向解析、请求事务与稳定 Key
/// 恢复；Flutter `FocusNode` 只作为实际焦点提交后端。
class TvFocusRuntime
    implements TvFocusRequesterScheduler, TvFocusScopeRegistrar {
  TvFocusRuntime._();

  static TvFocusRuntime? _current;

  static TvFocusRuntime? get current => _current;

  factory TvFocusRuntime.install() {
    final runtime = TvFocusRuntime._();
    runtime._activate();
    return runtime;
  }

  final Map<Object, _TvScopeRecord> _scopesByToken = {};
  final Map<FocusNode, _TvScopeRecord> _scopesByNode = {};
  final Map<Object, _TvGroupRecord> _groupsByToken = {};
  final Map<FocusNode, _TvGroupRecord> _groupsByNode = {};
  final Map<TvFocusGroupController, _TvGroupRecord> _groupsByHandle = {};
  final Map<Object, _TvTargetRecord> _targetsByToken = {};
  final Map<FocusNode, _TvTargetRecord> _targetsByNode = {};
  final Map<String, String> _memoryByGroup = {};
  final Map<String, int> _memoryIndexByGroup = {};
  final Map<String, Rect> _rectByGroup = {};
  final Map<Object, _TvFocusOrigin> _originByModalToken = {};
  final ListQueue<TvFocusEvent> _recentEvents = ListQueue<TvFocusEvent>();
  final List<TvFocusEligibilityInterceptor> _eligibilityInterceptors = [];
  final StreamController<TvFocusEvent> _events =
      StreamController<TvFocusEvent>.broadcast(sync: true);

  /// 强门禁开关：仅允许已注册 TV 组件（以及正在输入中的 EditableText）持有主焦点。
  bool enforceTvOnlyGate = true;
  bool _gateSnapBackScheduled = false;

  void addEligibilityInterceptor(TvFocusEligibilityInterceptor interceptor) {
    if (!_eligibilityInterceptors.contains(interceptor)) {
      _eligibilityInterceptors.add(interceptor);
    }
  }

  void removeEligibilityInterceptor(TvFocusEligibilityInterceptor interceptor) {
    _eligibilityInterceptors.remove(interceptor);
  }

  int _scopeOrder = 0;
  int _requestGeneration = 0;
  int _scrollGeneration = 0;
  TvFocusReason _pendingReason = TvFocusReason.programmatic;
  _TvTargetRecord? _lastFocusedTarget;
  FocusNode? _lastEnsuredVisibleNode;
  bool _recoveryScheduled = false;
  bool _scopeEntryScheduled = false;
  bool _active = false;

  Stream<TvFocusEvent> get events => _events.stream;

  TvFocusReason get lastFocusReason => _pendingReason;

  void _activate() {
    _current = this;
    _active = true;
    TvFocusRequesterDispatcher.instance.install(this);
    TvFocusScopeRuntimeRegistration.instance.install(this);
    FocusManager.instance.addListener(_onPrimaryFocusChanged);
  }

  void disposeRuntime() {
    if (!_active) return;
    _active = false;
    FocusManager.instance.removeListener(_onPrimaryFocusChanged);
    TvFocusRequesterDispatcher.instance.uninstall(this);
    TvFocusScopeRuntimeRegistration.instance.uninstall(this);
    if (identical(_current, this)) {
      _current = null;
    }
    _scopesByToken.clear();
    _scopesByNode.clear();
    _groupsByToken.clear();
    _groupsByNode.clear();
    _groupsByHandle.clear();
    _targetsByToken.clear();
    _targetsByNode.clear();
    _memoryByGroup.clear();
    _memoryIndexByGroup.clear();
    _rectByGroup.clear();
    _originByModalToken.clear();
    _eligibilityInterceptors.clear();
    _recentEvents.clear();
    _events.close();
  }

  @override
  void register(
    TvFocusScopeController scope,
    Object token, {
    required TvFocusScopeController? parentScope,
  }) {
    if (!_active || !_nodeMounted(scope.focusScopeNode)) return;
    final old = _scopesByToken[token];
    _scopesByNode.remove(old?.handle.focusScopeNode);
    TvFocusScopeController? effectiveParent = parentScope;
    if (effectiveParent == null && !scope.focusIsRoot) {
      for (final existing in _scopesByToken.values) {
        if (existing.handle.focusIsRoot) {
          effectiveParent = existing.handle;
          break;
        }
      }
    }
    final record = _TvScopeRecord(
      handle: scope,
      parentScope: effectiveParent,
      token: token,
      activationOrder: scope.focusActive ? ++_scopeOrder : _scopeOrder,
    );
    _scopesByToken[token] = record;
    _scopesByNode[scope.focusScopeNode] = record;
    if (scope.focusActive && (scope.focusCapturesFocus || !scope.focusIsRoot)) {
      _originByModalToken.putIfAbsent(token, _captureOrigin);
    }
    _scheduleEnsureScopeFocus();
  }

  @override
  void unregister(Object token) {
    final scope = _scopesByToken.remove(token);
    if (scope != null) {
      final origin = _originByModalToken.remove(token);
      _scopesByNode.remove(scope.handle.focusScopeNode);
      _memoryByGroup.removeWhere(
        (key, _) => key.startsWith('${scope.handle.focusStableKey}/'),
      );
      _memoryIndexByGroup.removeWhere(
        (key, _) => key.startsWith('${scope.handle.focusStableKey}/'),
      );
      _rectByGroup.removeWhere(
        (key, _) => key.startsWith('${scope.handle.focusStableKey}/'),
      );
      if (origin != null) {
        _scheduleOriginRestore(origin);
      } else {
        _scheduleEnsureScopeFocus();
      }
    }
  }

  @override
  void ensureFocus(TvFocusScopeController scope) {
    final record = _scopeRecordForHandle(scope);
    if (record == null || !record.handle.focusActive) return;
    final primary = FocusManager.instance.primaryFocus;
    if (primary != null) {
      final primaryScope = _scopeForNode(primary);
      if (primaryScope != null && identical(primaryScope, record)) return;
    }
    _focusScopeEntry(record, reason: TvFocusReason.routeReturn);
  }

  void registerGroup(
    TvFocusGroupController group,
    Object token, {
    required TvFocusGroupController? parentGroup,
    required TvFocusScopeController? ownerScope,
  }) {
    if (!_active || !_nodeMounted(group.focusGroupNode)) return;
    final record = _TvGroupRecord(
      handle: group,
      parentGroup: parentGroup,
      ownerScope: ownerScope,
      token: token,
    );
    _groupsByToken[token] = record;
    _groupsByNode[group.focusGroupNode] = record;
    _groupsByHandle[group] = record;
    _debugCheckGroupKey(record);
  }

  void unregisterGroup(Object token) {
    final group = _groupsByToken.remove(token);
    if (group == null) return;
    _groupsByNode.remove(group.node);
    _groupsByHandle.remove(group.handle);
  }

  void registerTarget({
    required Object token,
    required FocusNode node,
    required String stableKey,
    required double? focusOrder,
    int? lazyIndex,
    required TvFocusRequester? requester,
    required TvFocusGroupController? parentGroup,
    required TvFocusScopeController? ownerScope,
    required Map<TraversalDirection, TvFocusRedirect> focusProperties,
    required TvFocusScrollPolicy scrollPolicy,
    required bool Function() enabled,
  }) {
    if (!_active || !_nodeMounted(node)) return;
    final record = _TvTargetRecord(
      node: node,
      stableKey: stableKey,
      focusOrder: focusOrder,
      lazyIndex: lazyIndex,
      token: token,
      requester: requester,
      parentGroup: parentGroup,
      ownerScope: ownerScope,
      focusProperties: Map.unmodifiable(focusProperties),
      scrollPolicy: scrollPolicy,
      enabled: enabled,
    );
    _targetsByToken[token] = record;
    _targetsByNode[node] = record;
    _debugCheckTargetKey(record);
    _scheduleEnsureScopeFocus();
  }

  void unregisterTarget(Object token) {
    final target = _targetsByToken.remove(token);
    if (target == null) return;
    _targetsByNode.remove(target.node);
    if (identical(_lastFocusedTarget, target)) {
      final group = _groupForNode(target.node);
      final scope = _scopeForNode(target.node);
      _scheduleRecovery(group, scope);
    }
  }

  void updateTarget(
    Object token, {
    Map<TraversalDirection, TvFocusRedirect>? focusProperties,
    double? focusOrder,
    int? lazyIndex,
    TvFocusScrollPolicy? scrollPolicy,
    bool Function()? enabled,
  }) {
    final old = _targetsByToken[token];
    if (old == null) return;
    final record = _TvTargetRecord(
      node: old.node,
      stableKey: old.stableKey,
      focusOrder: focusOrder ?? old.focusOrder,
      lazyIndex: lazyIndex ?? old.lazyIndex,
      token: old.token,
      requester: old.requester,
      parentGroup: old.parentGroup,
      ownerScope: old.ownerScope,
      focusProperties: Map.unmodifiable(focusProperties ?? old.focusProperties),
      scrollPolicy: scrollPolicy ?? old.scrollPolicy,
      enabled: enabled ?? old.enabled,
    );
    _targetsByToken[token] = record;
    _targetsByNode[old.node] = record;
    if (identical(_lastFocusedTarget, old) && !record.isEnabled) {
      _scheduleRecovery(_groupForNode(record.node), _scopeForNode(record.node));
    }
  }

  String? get activeScopeKey => _activeScope?.handle.focusStableKey;

  List<String> get activeScopeChainKeys {
    final result = <String>[];
    TvFocusScopeController? cursor = _activeScope?.handle;
    while (cursor != null) {
      result.add(cursor.focusStableKey);
      cursor = _scopeRecordForHandle(cursor)?.parentScope;
    }
    return result;
  }

  bool isScopeInActiveChain(String stableKey) {
    return activeScopeChainKeys.contains(stableKey);
  }

  int scopeDepthForKey(String stableKey) {
    final activeChain = activeScopeChainKeys;
    final index = activeChain.indexOf(stableKey);
    if (index < 0) return -1;
    return activeChain.length - index;
  }

  String? get currentScopeKey {
    final primary = FocusManager.instance.primaryFocus;
    final scope = primary == null ? null : _scopeForNode(primary);
    return scope?.handle.focusStableKey;
  }

  String? get currentGroupKey {
    final primary = FocusManager.instance.primaryFocus;
    final group = primary == null ? null : _groupForNode(primary);
    return group?.stableKey;
  }

  String? get currentTargetKey {
    final primary = FocusManager.instance.primaryFocus;
    final target = primary == null ? null : _targetForNode(primary);
    return target?.stableKey;
  }

  /// 当前主焦 Target 的声明式排序值；Lazy 容器可用它解析获焦项索引。
  double? get currentTargetFocusOrder {
    final primary = FocusManager.instance.primaryFocus;
    return primary == null ? null : _targetForNode(primary)?.focusOrder;
  }

  String? scopeKeyForNode(FocusNode node) {
    return _scopeForNode(node)?.handle.focusStableKey;
  }

  bool canRequestNode(FocusNode node) {
    final target = _targetForNode(node);
    if (target != null && !target.isEnabled) return false;
    final scope = _scopeForNode(target?.node ?? node);
    return scope == null || _scopeAllowsTargets(scope);
  }

  bool canRequestGroup(TvFocusGroupController group) {
    if (!group.focusEnabled) return false;
    final record = _groupsByHandle[group];
    if (record == null) return false;
    final scope = _scopeForGroup(record);
    return scope == null || _scopeAllowsTargets(scope);
  }

  bool isScopeActive(String stableKey) {
    return _scopesByToken.values.any(
      (scope) =>
          scope.handle.focusActive && scope.handle.focusStableKey == stableKey,
    );
  }

  bool moveFocus(FocusNode currentNode, TraversalDirection direction) {
    _pendingReason = TvFocusReason.directional;
    final currentTarget = _targetForNode(currentNode);
    final scope = _scopeForNode(currentNode);
    if (scope != null && !_scopeAllowsTargets(scope)) {
      return false;
    }

    if (currentTarget != null) {
      final redirect =
          currentTarget.focusProperties[direction] ??
          const TvFocusRedirect.defaultTraversal();
      final redirected = _applyRedirect(
        redirect,
        direction,
        originNode: currentNode,
      );
      if (redirected != null) return redirected;
    }

    final group = currentTarget == null
        ? _groupForNode(currentNode)
        : _groupForNode(currentTarget.node);
    final currentRect = _rectOf(currentNode);

    final withinGroup = _moveWithinGroup(
      group: group,
      scope: scope,
      currentNode: currentNode,
      currentRect: currentRect,
      direction: direction,
    );
    if (withinGroup != null) return withinGroup;

    if (currentRect != null &&
        _tryScrollAndFocusNext(
          currentNode,
          currentRect,
          direction,
          ownerGroup: group,
        )) {
      return true;
    }

    if (group != null) {
      return _handleGroupBoundary(
        group: group,
        scope: scope,
        currentNode: currentNode,
        currentRect: currentRect,
        direction: direction,
      );
    }

    return _moveWithinScope(
          scope: scope,
          currentNode: currentNode,
          currentRect: currentRect,
          direction: direction,
        ) ??
        false;
  }

  bool _handleGroupBoundary({
    required _TvGroupRecord group,
    required _TvScopeRecord? scope,
    required FocusNode currentNode,
    required Rect? currentRect,
    required TraversalDirection direction,
  }) {
    final exitRedirect = group.handle.focusOnExit(direction);
    final redirected = _applyRedirect(
      exitRedirect,
      direction,
      originNode: currentNode,
    );
    if (redirected != null) return redirected;

    final edge = group.handle.focusEdgeFor(direction);
    switch (edge) {
      case TvEdgeBehavior.stop:
        group.handle.focusNotifyEdge(direction);
        return true;
      case TvEdgeBehavior.wrap:
        final wrapped = _wrapWithinGroup(
          group,
          currentNode,
          currentRect,
          direction,
        );
        if (wrapped != null) return wrapped;
        group.handle.focusNotifyEdge(direction);
        return true;
      case TvEdgeBehavior.leave:
        group.handle.focusNotifyEdge(direction);
        final parent = _parentGroup(group);
        if (parent == null) {
          return _moveWithinScope(
                scope: scope,
                currentNode: currentNode,
                currentRect: currentRect,
                direction: direction,
                excludedStableKey: group.stableKey,
              ) ??
              false;
        }
        final parentMove = _moveWithinGroup(
          group: parent,
          scope: scope,
          currentNode: currentNode,
          currentRect: currentRect,
          direction: direction,
          excludedStableKey: group.stableKey,
        );
        if (parentMove != null) return parentMove;
        if (currentRect != null &&
            _tryScrollAndFocusNext(
              currentNode,
              currentRect,
              direction,
              ownerGroup: parent,
            )) {
          return true;
        }
        return _handleGroupBoundary(
          group: parent,
          scope: scope,
          currentNode: currentNode,
          currentRect: currentRect,
          direction: direction,
        );
    }
  }

  bool? _moveWithinGroup({
    required _TvGroupRecord? group,
    required _TvScopeRecord? scope,
    required FocusNode currentNode,
    required Rect? currentRect,
    required TraversalDirection direction,
    String? excludedStableKey,
  }) {
    if (group == null || currentRect == null) return null;
    if (!group.handle.focusEnabled) return false;

    final candidates = _candidatesForGroup(
      group,
      originNode: currentNode,
      direction: direction,
    );
    final best = TvFocusSpatialResolver.findInDirection(
      currentRect: currentRect,
      direction: direction,
      candidates: candidates.map((candidate) => candidate.candidate),
      excludedStableKey: excludedStableKey,
    );
    if (best == null) return null;

    final move = candidates.firstWhere(
      (candidate) => candidate.candidate.stableKey == best.stableKey,
    );
    return _commitMove(move.moveTarget, direction, currentNode);
  }

  bool? _moveWithinScope({
    required _TvScopeRecord? scope,
    required FocusNode currentNode,
    required Rect? currentRect,
    required TraversalDirection direction,
    String? excludedStableKey,
  }) {
    if (scope == null || currentRect == null) return null;
    if (!_scopeAllowsTargets(scope)) return false;

    final candidates = _candidatesForScope(
      scope,
      originNode: currentNode,
      direction: direction,
    );
    final best = TvFocusSpatialResolver.findInDirection(
      currentRect: currentRect,
      direction: direction,
      candidates: candidates.map((candidate) => candidate.candidate),
      excludedStableKey: excludedStableKey,
    );
    if (best == null) return null;

    final move = candidates.firstWhere(
      (candidate) => candidate.candidate.stableKey == best.stableKey,
    );
    return _commitMove(move.moveTarget, direction, currentNode);
  }

  bool? _wrapWithinGroup(
    _TvGroupRecord group,
    FocusNode currentNode,
    Rect? currentRect,
    TraversalDirection direction,
  ) {
    if (currentRect == null) return null;
    final currentTarget = _targetForNode(currentNode);
    final candidates = _candidatesForGroup(
      group,
      originNode: currentNode,
      direction: direction,
    );
    final wrapped = TvFocusSpatialResolver.wrapTarget(
      currentRect: currentRect,
      direction: direction,
      candidates: candidates.map((candidate) => candidate.candidate),
      excludedStableKey: currentTarget?.stableKey,
    );
    if (wrapped == null) return null;
    final move = candidates.firstWhere(
      (candidate) => candidate.candidate.stableKey == wrapped.stableKey,
    );
    return _commitMove(move.moveTarget, direction, currentNode);
  }

  bool _commitMove(
    _TvMoveTarget moveTarget,
    TraversalDirection direction,
    FocusNode origin,
  ) {
    switch (moveTarget) {
      case _TvTargetMove(:final target):
        return _requestTargetNode(target, reason: TvFocusReason.directional);
      case _TvGroupMove(:final group):
        return _focusGroupEntry(
          group,
          direction: direction,
          origin: origin,
          reason: TvFocusReason.directional,
        );
    }
  }

  bool _isTargetEligible(
    _TvTargetRecord target, {
    FocusNode? originNode,
    TraversalDirection? direction,
  }) {
    if (!target.isEnabled || !_canRequest(target.node)) return false;
    final scope = _scopeForNode(target.node);
    if (scope != null && !_scopeAllowsTargets(scope)) return false;
    if (_eligibilityInterceptors.isEmpty) return true;
    final originTarget = originNode == null ? null : _targetForNode(originNode);
    final originGroup = originNode == null ? null : _groupForNode(originNode);
    final ctx = TvFocusEligibilityContext(
      originNode: originNode,
      originTargetKey: originTarget?.stableKey,
      originGroupKey: originGroup?.stableKey,
      direction: direction,
      candidateKey: target.stableKey,
      isGroup: false,
      candidateNode: target.node,
      candidateScopeKey: scope?.handle.focusStableKey,
    );
    for (final interceptor in List<TvFocusEligibilityInterceptor>.of(
      _eligibilityInterceptors,
    )) {
      if (!interceptor(ctx)) return false;
    }
    return true;
  }

  bool _isGroupEligible(
    _TvGroupRecord group, {
    FocusNode? originNode,
    TraversalDirection? direction,
  }) {
    if (!group.handle.focusEnabled) return false;
    final scope = _scopeForGroup(group);
    if (scope != null && !_scopeAllowsTargets(scope)) return false;
    if (_eligibilityInterceptors.isEmpty) return true;
    final originTarget = originNode == null ? null : _targetForNode(originNode);
    final originGroup = originNode == null ? null : _groupForNode(originNode);
    final ctx = TvFocusEligibilityContext(
      originNode: originNode,
      originTargetKey: originTarget?.stableKey,
      originGroupKey: originGroup?.stableKey,
      direction: direction,
      candidateKey: group.stableKey,
      isGroup: true,
      candidateNode: group.node,
      candidateScopeKey: scope?.handle.focusStableKey,
    );
    for (final interceptor in List<TvFocusEligibilityInterceptor>.of(
      _eligibilityInterceptors,
    )) {
      if (!interceptor(ctx)) return false;
    }
    return true;
  }

  List<_TvCandidateMove> _candidatesForGroup(
    _TvGroupRecord group, {
    FocusNode? originNode,
    TraversalDirection? direction,
  }) {
    final result = <_TvCandidateMove>[];
    for (final target in _targetsByToken.values) {
      if (!identical(_groupForNode(target.node), group)) continue;
      if (!_isTargetEligible(
        target,
        originNode: originNode,
        direction: direction,
      )) {
        continue;
      }
      final rect = _rectOf(target.node);
      if (rect == null) continue;
      result.add(
        _TvCandidateMove(
          TvFocusCandidate(
            stableKey: target.stableKey,
            rect: rect,
            sortOrder: target.focusOrder,
            payload: _TvTargetMove(target),
          ),
          _TvTargetMove(target),
        ),
      );
    }

    for (final child in _groupsByToken.values) {
      if (!identical(_parentGroup(child), group) ||
          !_isGroupEligible(
            child,
            originNode: originNode,
            direction: direction,
          )) {
        continue;
      }
      final entry = _previewGroupEntry(child, direction: null, origin: null);
      final canMaterialize = child.handle.focusMaterializeItem != null;
      // 组候选框必须优先使用组容器自身边界（例如整行 TvLazyRow 宽度），
      // 防止某行横向移动几张卡片后再按上/下时因单卡 X 轴错位导致跨行失焦。
      final rect = _rectOf(child.node) ?? (entry == null ? null : _rectOf(entry));
      if (rect == null) continue;
      if ((entry == null || !_canRequest(entry)) && !canMaterialize) continue;
      result.add(
        _TvCandidateMove(
          TvFocusCandidate(
            stableKey: child.stableKey,
            rect: rect,
            sortOrder: child.handle.focusOrder,
            payload: _TvGroupMove(child),
          ),
          _TvGroupMove(child),
        ),
      );
    }
    return result;
  }

  List<_TvCandidateMove> _candidatesForScope(
    _TvScopeRecord scope, {
    FocusNode? originNode,
    TraversalDirection? direction,
  }) {
    final result = <_TvCandidateMove>[];
    for (final target in _targetsByToken.values) {
      if (!identical(_scopeForNode(target.node), scope)) continue;
      if (_groupForNode(target.node) != null) continue;
      if (!_isTargetEligible(
        target,
        originNode: originNode,
        direction: direction,
      )) {
        continue;
      }
      final rect = _rectOf(target.node);
      if (rect == null) continue;
      result.add(
        _TvCandidateMove(
          TvFocusCandidate(
            stableKey: target.stableKey,
            rect: rect,
            sortOrder: target.focusOrder,
            payload: _TvTargetMove(target),
          ),
          _TvTargetMove(target),
        ),
      );
    }

    for (final group in _groupsByToken.values) {
      if (!identical(_scopeForGroup(group), scope) ||
          _parentGroup(group) != null ||
          !_isGroupEligible(
            group,
            originNode: originNode,
            direction: direction,
          )) {
        continue;
      }
      final entry = _previewGroupEntry(group, direction: null, origin: null);
      final canMaterialize = group.handle.focusMaterializeItem != null;
      final rect = _rectOf(group.node) ?? (entry == null ? null : _rectOf(entry));
      if (rect == null) continue;
      if ((entry == null || !_canRequest(entry)) && !canMaterialize) continue;
      result.add(
        _TvCandidateMove(
          TvFocusCandidate(
            stableKey: group.stableKey,
            rect: rect,
            sortOrder: group.handle.focusOrder,
            payload: _TvGroupMove(group),
          ),
          _TvGroupMove(group),
        ),
      );
    }
    return result;
  }

  FocusNode? _previewGroupEntry(
    _TvGroupRecord group, {
    required TraversalDirection? direction,
    required FocusNode? origin,
    Set<_TvGroupRecord>? visiting,
  }) {
    if (!group.handle.focusEnabled) return null;
    final activeVisits = visiting ?? <_TvGroupRecord>{};
    if (!activeVisits.add(group)) return null;
    try {
      final memoryKey = _memoryKey(group);
      final rememberedKey = _memoryByGroup[memoryKey];
      final directTargets = _directTargets(group);
      final childGroups = _directChildGroups(group);

      if (group.handle.focusEnterBehavior == TvEnterBehavior.restore &&
          rememberedKey != null) {
        for (final target in directTargets) {
          if (target.stableKey == rememberedKey && target.isEnabled) {
            return target.node;
          }
        }
        for (final child in childGroups) {
          if (child.stableKey == rememberedKey) {
            final childEntry = _previewGroupEntry(
              child,
              direction: direction,
              origin: origin,
              visiting: activeVisits,
            );
            if (childEntry != null) return childEntry;
          }
        }

        final lastRect = _rectByGroup[memoryKey];
        if (lastRect != null) {
          final nearest = _nearestDirectCandidate(group, lastRect.center);
          if (nearest != null) return nearest;
        }
      }

      if (group.handle.focusEnterBehavior == TvEnterBehavior.entry) {
        final requester = group.handle.focusEntryRequester;
        if (requester is TvFocusRequester && requester.attachedNode != null) {
          return requester.attachedNode;
        }
        for (final target in directTargets) {
          if ((TvFocusMarks.isEntry[target.node] ?? false) &&
              target.isEnabled) {
            return target.node;
          }
        }
      }

      if (group.handle.focusEnterBehavior == TvEnterBehavior.nearest &&
          origin != null) {
        final originRect = _rectOf(origin);
        if (originRect != null) {
          final nearest = _nearestDirectCandidate(group, originRect.center);
          if (nearest != null) return nearest;
        }
      }

      final candidates = <TvFocusCandidate<FocusNode>>[];
      for (final target in directTargets) {
        if (!target.isEnabled) continue;
        final rect = _rectOf(target.node);
        if (rect != null && _canRequest(target.node)) {
          candidates.add(
            TvFocusCandidate(
              stableKey: target.stableKey,
              rect: rect,
              sortOrder: target.focusOrder,
              payload: target.node,
            ),
          );
        }
      }
      for (final child in childGroups) {
        final entry = _previewGroupEntry(
          child,
          direction: direction,
          origin: origin,
          visiting: activeVisits,
        );
        final rect = entry == null ? null : _rectOf(entry);
        if (entry != null && rect != null) {
          candidates.add(
            TvFocusCandidate(
              stableKey: child.stableKey,
              rect: rect,
              sortOrder: child.handle.focusOrder,
              payload: entry,
            ),
          );
        }
      }
      return TvFocusSpatialResolver.topLeftMost(candidates)?.payload;
    } finally {
      activeVisits.remove(group);
    }
  }

  FocusNode? _nearestDirectCandidate(_TvGroupRecord group, Offset anchor) {
    final candidates = <TvFocusCandidate<FocusNode>>[];
    for (final target in _directTargets(group)) {
      if (!target.isEnabled) continue;
      final rect = _rectOf(target.node);
      if (rect != null && _canRequest(target.node)) {
        candidates.add(
          TvFocusCandidate(
            stableKey: target.stableKey,
            rect: rect,
            sortOrder: target.focusOrder,
            payload: target.node,
          ),
        );
      }
    }
    for (final child in _directChildGroups(group)) {
      final entry = _previewGroupEntry(child, direction: null, origin: null);
      final rect = entry == null ? null : _rectOf(entry);
      if (entry != null && rect != null) {
        candidates.add(
          TvFocusCandidate(
            stableKey: child.stableKey,
            rect: rect,
            sortOrder: child.handle.focusOrder,
            payload: entry,
          ),
        );
      }
    }
    return TvFocusSpatialResolver.nearestTo(
      anchor: anchor,
      candidates: candidates,
    )?.payload;
  }

  bool focusTargetByKey(
    String stableKey, {
    TvFocusReason reason = TvFocusReason.programmatic,
  }) {
    final active = _activeScope;
    for (final record in _targetsByToken.values) {
      if (record.stableKey == stableKey &&
          (active == null || identical(_scopeForNode(record.node), active)) &&
          _isTargetEligible(record)) {
        return _requestTargetNode(record, reason: reason);
      }
    }
    return false;
  }

  bool focusGroupByKey(
    String stableKey, {
    TraversalDirection direction = TraversalDirection.down,
    TvFocusReason reason = TvFocusReason.programmatic,
  }) {
    final active = _activeScope;
    for (final group in _groupsByToken.values) {
      if (group.stableKey == stableKey &&
          (active == null || identical(_scopeForGroup(group), active))) {
        final origin = FocusManager.instance.primaryFocus;
        if (origin == null) return _requestGroup(group, reason: reason);
        return _focusGroupEntry(
          group,
          direction: direction,
          origin: origin,
          reason: reason,
        );
      }
    }
    return false;
  }

  void clearGroupMemory(String memoryKey) {
    bool matches(String key) =>
        key == memoryKey || key.endsWith('/$memoryKey');
    _memoryByGroup.removeWhere((key, _) => matches(key));
    _memoryIndexByGroup.removeWhere((key, _) => matches(key));
    _rectByGroup.removeWhere((key, _) => matches(key));
  }

  bool _focusGroupEntry(
    _TvGroupRecord group, {
    required TraversalDirection direction,
    required FocusNode origin,
    required TvFocusReason reason,
  }) {
    if (!group.handle.focusEnabled) return false;
    final enterRedirect = group.handle.focusOnEnter(direction);
    if (enterRedirect.isCancel) return false;
    if (enterRedirect.isTarget) {
      return _resolveAndRequestTarget(enterRedirect.target, reason: reason);
    }

    // 对齐 Compose for TV focusRestorer + LazyListState：
    // 若记忆的目标项已被懒加载列表回收，优先通过常驻的 LazyListState 驱动滚动复原。
    final materialize = group.handle.focusMaterializeItem;
    if (materialize != null &&
        group.handle.focusEnterBehavior == TvEnterBehavior.restore) {
      final memoryKey = _memoryKey(group);
      final rememberedKey = _memoryByGroup[memoryKey];
      final rememberedIndex = _memoryIndexByGroup[memoryKey];
      if (rememberedKey != null && rememberedIndex != null) {
        final mountedRemembered = _findMountedTargetInGroup(
          group,
          rememberedKey,
        );
        if (mountedRemembered != null) {
          return _requestNode(mountedRemembered, reason: reason);
        }
        final generation = ++_scrollGeneration;
        materialize(rememberedIndex);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!_active || generation != _scrollGeneration) return;
          final restored = _findMountedTargetInGroup(group, rememberedKey);
          if (restored != null) {
            _requestNode(restored, reason: reason);
            return;
          }
          final fallback = _previewGroupEntry(
            group,
            direction: direction,
            origin: origin,
          );
          if (fallback != null) {
            _requestNode(fallback, reason: reason);
          }
        });
        return true;
      }
    }

    final entry = _previewGroupEntry(
      group,
      direction: direction,
      origin: origin,
    );
    if (entry != null) {
      return _requestNode(entry, reason: reason);
    }

    // 无任何已挂载入口但具备懒加载驱动时，兜底滚回第 0 项并于下一帧落焦
    if (materialize != null) {
      final generation = ++_scrollGeneration;
      materialize(0);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_active || generation != _scrollGeneration) return;
        final fallback = _previewGroupEntry(
          group,
          direction: direction,
          origin: origin,
        );
        if (fallback != null) {
          _requestNode(fallback, reason: reason);
        }
      });
      return true;
    }
    return false;
  }

  FocusNode? _findMountedTargetInGroup(
    _TvGroupRecord group,
    String targetKey,
  ) {
    for (final target in _directTargets(group)) {
      if (target.stableKey == targetKey &&
          target.isEnabled &&
          _canRequest(target.node)) {
        return target.node;
      }
    }
    return null;
  }

  bool? _applyRedirect(
    TvFocusRedirect redirect,
    TraversalDirection direction, {
    FocusNode? originNode,
  }) {
    if (redirect.isDefault) return null;
    if (redirect.isCancel) return true;
    return _resolveAndRequestTarget(
      redirect.target,
      reason: TvFocusReason.programmatic,
      originNode: originNode,
      direction: direction,
    );
  }

  bool _resolveAndRequestTarget(
    Object? target, {
    required TvFocusReason reason,
    FocusNode? originNode,
    TraversalDirection? direction,
  }) {
    if (target is List<String>) {
      for (final label in target) {
        if (_resolveAndRequestTarget(
          label,
          reason: reason,
          originNode: originNode,
          direction: direction,
        )) {
          return true;
        }
      }
      return false;
    }
    if (target is TvFocusRequester) {
      return requestNow(target, reason: reason);
    }
    if (target is TvFocusGroupController) {
      final group = _groupsByHandle[target];
      if (group == null ||
          !_isGroupEligible(
            group,
            originNode: originNode,
            direction: direction,
          )) {
        return false;
      }
      final origin = originNode ?? FocusManager.instance.primaryFocus;
      if (origin == null) return _requestGroup(group, reason: reason);
      return _focusGroupEntry(
        group,
        direction: direction ?? TraversalDirection.down,
        origin: origin,
        reason: reason,
      );
    }
    if (target is FocusNode) {
      return _requestNode(target, reason: reason);
    }
    if (target is String) {
      final active = _activeScope;
      final originScope = originNode == null ? null : _scopeForNode(originNode);
      bool scopeMatches(_TvScopeRecord? candidateScope) {
        if (candidateScope == null) return true;
        if (!_scopeAllowsTargets(candidateScope)) return false;
        if (originScope != null && identical(candidateScope, originScope)) {
          return true;
        }
        return active == null || identical(candidateScope, active);
      }

      for (final record in _targetsByToken.values) {
        if (record.stableKey == target &&
            scopeMatches(_scopeForNode(record.node)) &&
            _isTargetEligible(
              record,
              originNode: originNode,
              direction: direction,
            )) {
          return _requestTargetNode(record, reason: reason);
        }
      }
      for (final group in _groupsByToken.values) {
        if (group.stableKey == target &&
            scopeMatches(_scopeForGroup(group)) &&
            _isGroupEligible(
              group,
              originNode: originNode,
              direction: direction,
            )) {
          return _requestGroup(group, reason: reason);
        }
      }
    }
    return false;
  }

  bool _requestGroup(_TvGroupRecord group, {required TvFocusReason reason}) {
    final origin = FocusManager.instance.primaryFocus;
    if (origin == null) {
      final entry = _previewGroupEntry(group, direction: null, origin: null);
      return entry != null && _requestNode(entry, reason: reason);
    }
    return _focusGroupEntry(
      group,
      direction: TraversalDirection.down,
      origin: origin,
      reason: reason,
    );
  }

  bool _requestTargetNode(
    _TvTargetRecord target, {
    required TvFocusReason reason,
  }) {
    return _requestNode(target.node, reason: reason);
  }

  bool _requestNode(FocusNode node, {required TvFocusReason reason}) {
    final target = _targetForNode(node);
    if (target == null) {
      if (!_canRequest(node)) return false;
      final scope = _scopeForNode(node);
      if (scope != null && !_scopeAllowsTargets(scope)) return false;
      _pendingReason = reason;
      node.requestFocus();
      _ensureNodeVisible(node);
      return true;
    }
    if (!target.isEnabled) return false;
    final scope = _scopeForNode(target.node);
    if (scope != null && !_scopeAllowsTargets(scope)) return false;
    if (!_canRequest(target.node)) return false;
    _pendingReason = reason;
    target.node.requestFocus();
    if (target.scrollPolicy == TvFocusScrollPolicy.ensureVisible) {
      _lastEnsuredVisibleNode = target.node;
      _ensureNodeVisible(target.node);
    }
    return true;
  }

  @override
  bool requestNow(TvFocusRequester requester, {required TvFocusReason reason}) {
    _requestGeneration++;
    final node = requester.attachedNode;
    if (node != null) return _requestNode(node, reason: reason);
    final group = requester.attachedGroup;
    if (group != null) {
      final record = _groupsByHandle[group];
      return record != null && _requestGroup(record, reason: reason);
    }
    return false;
  }

  @override
  Future<TvFocusResult> request(
    TvFocusRequester requester, {
    required TvFocusRequestTiming timing,
    required TvFocusReason reason,
  }) async {
    final requestGeneration = ++_requestGeneration;
    if (timing == TvFocusRequestTiming.afterFrame ||
        timing == TvFocusRequestTiming.whenAvailable) {
      await WidgetsBinding.instance.endOfFrame;
      if (requestGeneration != _requestGeneration) {
        return const TvFocusResult(TvFocusResultStatus.coalesced);
      }
    }

    if (timing == TvFocusRequestTiming.whenAvailable && !requester.isAttached) {
      for (var frame = 0; frame < 2 && !requester.isAttached; frame++) {
        await WidgetsBinding.instance.endOfFrame;
        if (requestGeneration != _requestGeneration) {
          return const TvFocusResult(TvFocusResultStatus.coalesced);
        }
      }
      if (!requester.isAttached) {
        return const TvFocusResult(
          TvFocusResultStatus.timeout,
          message: '请求目标在允许的挂载窗口内未出现',
        );
      }
    }

    final node = requester.attachedNode;
    final group = requester.attachedGroup;
    final accepted = node != null
        ? _requestNode(node, reason: reason)
        : group != null
        ? (_groupsByHandle[group] != null &&
              _requestGroup(_groupsByHandle[group]!, reason: reason))
        : false;
    if (!accepted) {
      final status = requester.isAttached
          ? TvFocusResultStatus.blocked
          : TvFocusResultStatus.targetUnavailable;
      return TvFocusResult(status);
    }

    await Future<void>.value();
    if (requestGeneration != _requestGeneration) {
      return const TvFocusResult(TvFocusResultStatus.coalesced);
    }
    if (node != null && node.hasPrimaryFocus) {
      return TvFocusResult(TvFocusResultStatus.success, node: node);
    }
    if (requester.attachedGroup != null) {
      final primary = FocusManager.instance.primaryFocus;
      final group = _groupsByHandle[requester.attachedGroup];
      if (primary != null &&
          group != null &&
          _descendsFromGroup(primary, group)) {
        return TvFocusResult(TvFocusResultStatus.success, node: primary);
      }
    }
    return const TvFocusResult(
      TvFocusResultStatus.targetUnavailable,
      message: '焦点请求已提交，但目标未取得主焦点',
    );
  }

  bool _tryScrollAndFocusNext(
    FocusNode currentNode,
    Rect currentRect,
    TraversalDirection direction, {
    _TvGroupRecord? ownerGroup,
  }) {
    final context = currentNode.context;
    if (context == null || !context.mounted) return false;
    final verticalDirection =
        direction == TraversalDirection.up ||
        direction == TraversalDirection.down;

    ScrollableState? scrollable;
    BuildContext? searchContext = context;
    while (searchContext != null && searchContext.mounted) {
      final candidate = Scrollable.maybeOf(searchContext);
      if (candidate == null) break;
      final isVertical =
          candidate.axisDirection == AxisDirection.down ||
          candidate.axisDirection == AxisDirection.up;
      final candidateGroup = _groupForScrollable(candidate);
      final matchesOwner =
          ownerGroup == null || identical(candidateGroup, ownerGroup);
      if (isVertical == verticalDirection && matchesOwner) {
        scrollable = candidate;
        break;
      }
      searchContext = candidate.context;
    }
    if (scrollable == null) return false;

    final position = scrollable.position;
    if (!position.hasPixels || !position.hasContentDimensions) return false;
    final forward =
        direction == TraversalDirection.down ||
        direction == TraversalDirection.right;
    final canScroll = forward
        ? position.pixels < position.maxScrollExtent - 1.0
        : position.pixels > position.minScrollExtent + 1.0;
    if (!canScroll) return false;

    final generation = ++_scrollGeneration;
    final step =
        ((verticalDirection ? currentRect.height : currentRect.width) * 0.9)
            .clamp(120.0, position.viewportDimension * 0.65);
    final targetPixels = (position.pixels + (forward ? step : -step)).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    position.jumpTo(targetPixels);

    final matchedScrollable = scrollable;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_active || generation != _scrollGeneration) return;
      final target = _targetForNode(currentNode);
      final currentGroup = target == null
          ? _groupForNode(currentNode)
          : _groupForNode(target.node);
      final scrollGroup =
          _groupForScrollable(matchedScrollable) ?? currentGroup;
      final scope = _scopeForNode(currentNode);
      final refreshedRect = _rectOf(currentNode) ?? currentRect;
      final candidates = scrollGroup != null
          ? _candidatesForGroup(scrollGroup)
          : scope != null
          ? _candidatesForScope(scope)
          : const <_TvCandidateMove>[];
      String? excludedKey = target?.stableKey;
      if (scrollGroup != null &&
          currentGroup != null &&
          !identical(scrollGroup, currentGroup)) {
        _TvGroupRecord? cursor = currentGroup;
        while (cursor != null &&
            !identical(cursor.parentGroup, scrollGroup.handle)) {
          cursor = cursor.parentGroup == null
              ? null
              : _groupsByHandle[cursor.parentGroup];
        }
        if (cursor != null) {
          excludedKey = cursor.stableKey;
        }
      }
      final best = TvFocusSpatialResolver.findInDirection(
        currentRect: refreshedRect,
        direction: direction,
        candidates: candidates.map((candidate) => candidate.candidate),
        excludedStableKey: excludedKey,
      );
      if (best == null) return;
      final move = candidates.firstWhere(
        (candidate) => candidate.candidate.stableKey == best.stableKey,
      );
      _commitMove(move.moveTarget, direction, currentNode);
    });
    return true;
  }

  void _ensureNodeVisible(FocusNode node) {
    final context = node.context;
    if (context == null || !context.mounted) return;
    final nodeBox = context.findRenderObject();
    if (nodeBox is! RenderBox || !nodeBox.attached || !nodeBox.hasSize) {
      return;
    }

    BuildContext? searchContext = context;
    RenderBox targetBox = nodeBox;
    while (searchContext != null && searchContext.mounted) {
      final scrollable = Scrollable.maybeOf(searchContext);
      if (scrollable == null) break;
      final scrollableBox = scrollable.context.findRenderObject();
      if (scrollableBox is RenderBox &&
          scrollableBox.attached &&
          scrollableBox.hasSize) {
        final viewportRect = MatrixUtils.transformRect(
          scrollableBox.getTransformTo(null),
          Offset.zero & scrollableBox.size,
        );
        final targetRect = MatrixUtils.transformRect(
          targetBox.getTransformTo(null),
          Offset.zero & targetBox.size,
        );
        final vertical =
            scrollable.axisDirection == AxisDirection.down ||
            scrollable.axisDirection == AxisDirection.up;
        final groupHandle = _groupForScrollable(scrollable)?.handle;
        final pivotAlignment = groupHandle?.focusPivotAlignment;
        final pivotLeadingPadding = groupHandle?.focusPivotLeadingPadding ?? 0.0;
        if (pivotAlignment != null) {
          if (pivotAlignment == 0.0) {
            final revealBox = _resolveDirectSliverItemBox(
              targetBox,
              scrollableBox,
            );
            final viewport = RenderAbstractViewport.maybeOf(revealBox);
            if (viewport != null) {
              final revealed = viewport.getOffsetToReveal(revealBox, 0.0).offset;
              final targetOffset = (revealed - pivotLeadingPadding)
                  .clamp(
                    scrollable.position.minScrollExtent,
                    scrollable.position.maxScrollExtent,
                  )
                  .toDouble();
              if ((scrollable.position.pixels - targetOffset).abs() >= 1.0) {
                scrollable.position.animateTo(
                  targetOffset,
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                );
              }
            } else {
              scrollable.position.ensureVisible(
                revealBox,
                alignment: 0.0,
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
              );
            }
          } else {
            scrollable.position.ensureVisible(
              targetBox,
              alignment: pivotAlignment.clamp(0.0, 1.0),
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
            );
          }
        } else {
          final needsScroll = vertical
              ? targetRect.top < viewportRect.top + 12.0 ||
                    targetRect.bottom > viewportRect.bottom - 12.0
              : targetRect.left < viewportRect.left + 12.0 ||
                    targetRect.right > viewportRect.right - 12.0;
          if (needsScroll) {
            scrollable.position.ensureVisible(
              targetBox,
              alignment: 0.38,
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
            );
          }
        }
        targetBox = scrollableBox;
      }
      searchContext = scrollable.context;
    }
  }

  /// 向上查找当前 Scrollable 内部 `RenderSliverMultiBoxAdaptor` 的直接子项 RenderBox，
  /// 确保嵌套横向列表（如影视楼层：标题 + 横向行）在顶对齐滚动时以整层顶部（含标题）为锚点，
  /// 而不是仅对齐内层横向行。
  RenderBox _resolveDirectSliverItemBox(
    RenderBox targetBox,
    RenderBox scrollableBox,
  ) {
    RenderObject? current = targetBox;
    while (current != null && !identical(current, scrollableBox)) {
      final parent = current.parent;
      if (parent is RenderSliverMultiBoxAdaptor && current is RenderBox) {
        return current;
      }
      current = parent;
    }
    return targetBox;
  }

  _TvGroupRecord? _groupForScrollable(ScrollableState scrollable) {
    final ctx = scrollable.context;
    if (!ctx.mounted) return null;
    final inherited = TvFocusGroupInherited.maybeOf(ctx);
    if (inherited != null) {
      final record = _groupsByNode[inherited.focusGroupNode];
      if (record != null) return record;
    }
    final focusNode = Focus.maybeOf(ctx);
    if (focusNode == null) return null;
    return _groupsByNode[focusNode] ?? _groupForNode(focusNode);
  }

  void _onPrimaryFocusChanged() {
    final primary = FocusManager.instance.primaryFocus;
    if (primary == null) {
      final previous = _lastFocusedTarget;
      if (previous != null) {
        _scheduleRecovery(
          _groupForNode(previous.node),
          _scopeForNode(previous.node),
        );
      }
      return;
    }

    final target = _targetForNode(primary);
    if (target == null) {
      if (enforceTvOnlyGate &&
          primary is! FocusScopeNode &&
          !_isWhitelistedEditableNode(primary)) {
        assert(() {
          debugPrint(
            '[TvFocusGate] 拦截非 TV 节点获焦: '
            '${primary.debugLabel ?? primary.runtimeType}',
          );
          return true;
        }());
        _scheduleGateSnapBack(primary);
      }
      return;
    }

    final targetScope = _scopeForNode(target.node);
    if (enforceTvOnlyGate &&
        targetScope != null &&
        !_scopeAllowsTargets(targetScope)) {
      assert(() {
        debugPrint(
          '[TvFocusGate] 拦截被遮挡 Scope 的背景 TV 节点抢焦: '
          '${target.stableKey} (scope=${targetScope.handle.focusStableKey}, '
          'active=$activeScopeKey)',
        );
        return true;
      }());
      _scheduleGateSnapBack(primary);
      return;
    }
    final previous = _lastFocusedTarget;
    if (identical(previous?.node, target.node)) return;
    _lastFocusedTarget = target;
    _updateMemory(target);
    if (target.scrollPolicy == TvFocusScrollPolicy.ensureVisible &&
        !identical(_lastEnsuredVisibleNode, target.node)) {
      _ensureNodeVisible(target.node);
    }
    _lastEnsuredVisibleNode = null;

    final group = _groupForNode(target.node);
    final scope = _scopeForNode(target.node);
    final event = TvFocusEvent(
      previous: previous?.node,
      current: target.node,
      reason: _pendingReason,
      scopeKey: scope?.handle.focusStableKey,
      groupPath: _groupPath(group),
      isCaptured: scope?.handle.focusCapturesFocus ?? false,
    );
    _events.add(event);
    if (_recentEvents.length >= 30) _recentEvents.removeFirst();
    _recentEvents.add(event);
    _pendingReason = TvFocusReason.programmatic;
  }

  bool _isWhitelistedEditableNode(FocusNode node) {
    final ctx = node.context;
    if (ctx == null || !ctx.mounted) return false;
    return ctx.widget is EditableText ||
        ctx.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  void _scheduleGateSnapBack(FocusNode blockedNode) {
    if (_gateSnapBackScheduled) return;
    _gateSnapBackScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _gateSnapBackScheduled = false;
      if (!_active) return;
      final current = FocusManager.instance.primaryFocus;
      if (!identical(current, blockedNode)) return;
      final previous = _lastFocusedTarget;
      if (previous != null && _isTargetEligible(previous)) {
        _requestTargetNode(previous, reason: TvFocusReason.recovery);
        return;
      }
      if (_focusScopeEntry(_activeScope, reason: TvFocusReason.recovery)) {
        return;
      }
      _scheduleRecovery(
        previous == null ? null : _groupForNode(previous.node),
        previous == null ? _activeScope : _scopeForNode(previous.node),
      );
    });
  }

  void _updateMemory(_TvTargetRecord target) {
    var group = _groupForNode(target.node);
    var childNode = target.node;
    while (group != null) {
      final memoryKey = _memoryKey(group);
      final childKey = _directChildKey(group, childNode);
      if (childKey != null) {
        _memoryByGroup[memoryKey] = childKey;
        final childTarget = _targetForNode(childNode);
        final rememberedIndex = childTarget?.lazyIndex ??
            ((childTarget?.focusOrder != null &&
                    childTarget!.focusOrder! >= 0 &&
                    childTarget.focusOrder! ==
                        childTarget.focusOrder!.roundToDouble())
                ? childTarget.focusOrder!.round()
                : null);
        if (rememberedIndex != null) {
          _memoryIndexByGroup[memoryKey] = rememberedIndex;
        }
        final rect = _rectOf(childNode);
        if (rect != null) _rectByGroup[memoryKey] = rect;
      }
      childNode = group.node;
      group = _parentGroup(group);
    }
  }

  void _scheduleRecovery(
    _TvGroupRecord? preferredGroup,
    _TvScopeRecord? scope,
  ) {
    if (_recoveryScheduled) return;
    _recoveryScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _recoveryScheduled = false;
      if (!_active) return;
      final primary = FocusManager.instance.primaryFocus;
      if (primary != null) return;

      var group = preferredGroup;
      while (group != null) {
        final entry = _previewGroupEntry(group, direction: null, origin: null);
        if (entry != null &&
            _requestNode(entry, reason: TvFocusReason.recovery)) {
          return;
        }
        group = _parentGroup(group);
      }
      _focusScopeEntry(scope, reason: TvFocusReason.recovery);
    });
  }

  _TvFocusOrigin _captureOrigin() {
    final primary = FocusManager.instance.primaryFocus;
    final target = primary == null ? null : _targetForNode(primary);
    final group = primary == null ? null : _groupForNode(primary);
    final scope = primary == null ? null : _scopeForNode(primary);
    return _TvFocusOrigin(
      scopeKey: scope?.handle.focusStableKey,
      groupKey: group?.stableKey,
      targetKey: target?.stableKey,
      rect: primary == null ? null : _rectOf(primary),
    );
  }

  void _scheduleOriginRestore(_TvFocusOrigin origin) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_active) return;
      if (origin.scopeKey != null) {
        for (final target in _targetsByToken.values) {
          if (target.stableKey == origin.targetKey &&
              _scopeForNode(target.node)?.handle.focusStableKey ==
                  origin.scopeKey &&
              _requestTargetNode(target, reason: TvFocusReason.modalClose)) {
            return;
          }
        }
        for (final group in _groupsByToken.values) {
          if (group.stableKey == origin.groupKey &&
              _scopeForGroup(group)?.handle.focusStableKey == origin.scopeKey) {
            _requestGroup(group, reason: TvFocusReason.modalClose);
            return;
          }
        }
      }
      _scheduleEnsureScopeFocus();
    });
  }

  void _scheduleEnsureScopeFocus() {
    if (_scopeEntryScheduled) return;
    _scopeEntryScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scopeEntryScheduled = false;
      if (!_active) return;
      final primary = FocusManager.instance.primaryFocus;
      final active = _activeScope;
      if (active == null) return;
      if (primary != null) {
        final primaryScope = _scopeForNode(primary);
        if (primaryScope != null && identical(primaryScope, active)) return;
        if (!active.handle.focusIsRoot) {
          if (!_focusScopeEntry(active, reason: TvFocusReason.routeEnter)) {
        // 新挂载的 modal Scope 的子 TvFocusable 可能在同帧稍晚注册，延迟一帧兜底落焦
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!_active) return;
          final latestActive = _activeScope;
          if (latestActive == null) return;
          final latestPrimary = FocusManager.instance.primaryFocus;
          if (latestPrimary != null) {
            final latestScope = _scopeForNode(latestPrimary);
            if (latestScope != null && _scopeAllowsTargets(latestScope)) return;
          }
          _focusScopeEntry(latestActive, reason: TvFocusReason.routeEnter);
        });
        WidgetsBinding.instance.ensureVisualUpdate();
      }
        }
        return;
      }
      if (!_focusScopeEntry(active, reason: TvFocusReason.routeEnter)) {
        // 新挂载的 modal Scope 的子 TvFocusable 可能在同帧稍晚注册，延迟一帧兜底落焦
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!_active) return;
          final latestActive = _activeScope;
          if (latestActive == null) return;
          final latestPrimary = FocusManager.instance.primaryFocus;
          if (latestPrimary != null) {
            final latestScope = _scopeForNode(latestPrimary);
            if (latestScope != null && _scopeAllowsTargets(latestScope)) return;
          }
          _focusScopeEntry(latestActive, reason: TvFocusReason.routeEnter);
        });
        WidgetsBinding.instance.ensureVisualUpdate();
      }
    });
  }

  bool _focusScopeEntry(
    _TvScopeRecord? scope, {
    required TvFocusReason reason,
  }) {
    if (scope == null || !_scopeAllowsTargets(scope)) return false;
    for (final group in _groupsByToken.values) {
      if (!identical(_scopeForGroup(group), scope)) continue;
      final rememberedKey = _memoryByGroup[_memoryKey(group)];
      if (rememberedKey == null) continue;
      for (final target in _targetsByToken.values) {
        if (target.stableKey == rememberedKey &&
            identical(_scopeForNode(target.node), scope) &&
            _isTargetEligible(target)) {
          return _requestTargetNode(target, reason: reason);
        }
      }
    }
    final candidates = _candidatesForScope(scope);
    if (candidates.isEmpty) return false;
    final chosen = TvFocusSpatialResolver.topLeftMost(
      candidates.map((candidate) => candidate.candidate),
    );
    if (chosen == null) return false;
    final move = candidates.firstWhere(
      (candidate) => candidate.candidate.stableKey == chosen.stableKey,
    );
    return _commitMove(
      move.moveTarget,
      TraversalDirection.down,
      scope.handle.focusScopeNode,
    );
  }

  _TvScopeRecord? get _activeScope {
    final active = _scopesByToken.values
        .where((scope) => _scopeNodeAttached(scope))
        .where((scope) => scope.handle.focusActive)
        .toList(growable: false);
    if (active.isEmpty) return null;
    active.sort((a, b) {
      final captureCompare =
          (b.handle.focusCapturesFocus ? 1 : 0) -
          (a.handle.focusCapturesFocus ? 1 : 0);
      if (captureCompare != 0) return captureCompare;
      final modalCompare =
          (b.handle.focusIsModal ? 1 : 0) - (a.handle.focusIsModal ? 1 : 0);
      if (modalCompare != 0) return modalCompare;
      final rootCompare =
          (a.handle.focusIsRoot ? 1 : 0) - (b.handle.focusIsRoot ? 1 : 0);
      if (rootCompare != 0) return rootCompare;
      final depthCompare = _scopeDepth(b).compareTo(_scopeDepth(a));
      if (depthCompare != 0) return depthCompare;
      return b.activationOrder.compareTo(a.activationOrder);
    });
    return active.first;
  }

  bool _scopeAllowsTargets(_TvScopeRecord scope) {
    final active = _activeScope;
    if (active == null) return scope.handle.focusActive;
    if (identical(scope, active)) return true;
    if (active.handle.focusCapturesFocus && _scopeDescendsFrom(scope, active)) {
      return true;
    }
    return false;
  }

  bool _scopeNodeAttached(_TvScopeRecord scope) {
    final context = scope.handle.focusScopeNode.context;
    return context != null && context.mounted;
  }

  bool _scopeDescendsFrom(_TvScopeRecord candidate, _TvScopeRecord ancestor) {
    TvFocusScopeController? cursor = candidate.handle;
    while (cursor != null) {
      if (identical(cursor, ancestor.handle)) return true;
      cursor = _scopeRecordForHandle(cursor)?.parentScope;
    }
    return false;
  }

  int _scopeDepth(_TvScopeRecord scope) {
    var depth = 0;
    TvFocusScopeController? cursor = scope.parentScope;
    while (cursor != null) {
      depth++;
      cursor = _scopeRecordForHandle(cursor)?.parentScope;
    }
    return depth;
  }

  _TvScopeRecord? _scopeForNode(FocusNode node) {
    final target = _targetForNode(node);
    if (target?.ownerScope != null) {
      return _scopeRecordForHandle(target!.ownerScope!);
    }
    final group = _groupForNode(node);
    if (group?.ownerScope != null) {
      return _scopeRecordForHandle(group!.ownerScope!);
    }
    return _scopesByNode[node];
  }

  _TvScopeRecord? _scopeForGroup(_TvGroupRecord group) {
    return group.ownerScope == null
        ? null
        : _scopeRecordForHandle(group.ownerScope!);
  }

  _TvGroupRecord? _groupForNode(FocusNode node) {
    final target = _targetForNode(node);
    if (target?.parentGroup != null) {
      return _groupsByHandle[target!.parentGroup!];
    }
    return _groupsByNode[node];
  }

  _TvGroupRecord? _parentGroup(_TvGroupRecord group) {
    return group.parentGroup == null
        ? null
        : _groupsByHandle[group.parentGroup];
  }

  _TvTargetRecord? _targetForNode(FocusNode node) {
    FocusNode? cursor = node;
    while (cursor != null) {
      final target = _targetsByNode[cursor];
      if (target != null) return target;
      cursor = cursor.parent;
    }
    return null;
  }

  List<_TvTargetRecord> _directTargets(_TvGroupRecord group) {
    return _targetsByToken.values
        .where((target) => identical(_groupForNode(target.node), group))
        .toList(growable: false);
  }

  List<_TvGroupRecord> _directChildGroups(_TvGroupRecord group) {
    return _groupsByToken.values
        .where((child) => identical(_parentGroup(child), group))
        .toList(growable: false);
  }

  String? _directChildKey(_TvGroupRecord group, FocusNode childNode) {
    final target = _targetForNode(childNode);
    if (target != null) {
      var childGroup = target.parentGroup == null
          ? null
          : _groupsByHandle[target.parentGroup!];
      if (identical(childGroup, group)) return target.stableKey;
      while (childGroup != null) {
        final parent = _parentGroup(childGroup);
        if (identical(parent, group)) return childGroup.stableKey;
        childGroup = parent;
      }
    }
    return null;
  }

  bool _descendsFromGroup(FocusNode node, _TvGroupRecord group) {
    FocusNode? cursor = node;
    while (cursor != null) {
      if (identical(cursor, group.node)) return true;
      cursor = cursor.parent;
    }
    return false;
  }

  List<String> _groupPath(_TvGroupRecord? group) {
    final path = <String>[];
    var cursor = group;
    while (cursor != null) {
      path.add(cursor.stableKey);
      cursor = _parentGroup(cursor);
    }
    return path.reversed.toList(growable: false);
  }

  String _memoryKey(_TvGroupRecord group) {
    final scope = _scopeForGroup(group);
    return '${scope?.handle.focusStableKey ?? '__root__'}/${group.stableKey}';
  }

  _TvScopeRecord? _scopeRecordForHandle(TvFocusScopeController handle) {
    for (final record in _scopesByToken.values) {
      if (identical(record.handle, handle)) return record;
    }
    return null;
  }

  bool _canRequest(FocusNode node) {
    final context = node.context;
    return context != null &&
        context.mounted &&
        node.canRequestFocus &&
        !node.skipTraversal;
  }

  bool _nodeMounted(FocusNode node) {
    final context = node.context;
    return context != null && context.mounted;
  }

  Rect? _rectOf(FocusNode node) {
    final context = node.context;
    if (context == null || !context.mounted) return null;
    final renderObject = context.findRenderObject();
    if (renderObject is! RenderBox ||
        !renderObject.attached ||
        !renderObject.hasSize) {
      return null;
    }
    return MatrixUtils.transformRect(
      renderObject.getTransformTo(null),
      Offset.zero & renderObject.size,
    );
  }

  void _debugCheckTargetKey(_TvTargetRecord target) {
    assert(() {
      final scope = _scopeForNode(target.node);
      final duplicates = _targetsByToken.values.where(
        (other) =>
            !identical(other.token, target.token) &&
            other.stableKey == target.stableKey &&
            identical(_scopeForNode(other.node), scope),
      );
      if (duplicates.isNotEmpty) {
        debugPrint(
          '[TvFocusRuntime] 同一 Scope 内出现重复 Target StableKey: '
          '${target.stableKey}',
        );
      }
      return true;
    }());
  }

  void _debugCheckGroupKey(_TvGroupRecord group) {
    assert(() {
      final scope = _scopeForGroup(group);
      final duplicates = _groupsByToken.values.where(
        (other) =>
            !identical(other.token, group.token) &&
            other.stableKey == group.stableKey &&
            identical(_scopeForGroup(other), scope),
      );
      if (duplicates.isNotEmpty) {
        debugPrint(
          '[TvFocusRuntime] 同一 Scope 内出现重复 Group StableKey: '
          '${group.stableKey}',
        );
      }
      return true;
    }());
  }

  @visibleForTesting
  Map<String, String> get memorySnapshot =>
      UnmodifiableMapView<String, String>(_memoryByGroup);

  @visibleForTesting
  int get registeredTargetCount => _targetsByToken.length;

  @visibleForTesting
  int get registeredGroupCount => _groupsByToken.length;

  TvFocusDiagnosticsSnapshot get diagnosticsSnapshot {
    final primary = FocusManager.instance.primaryFocus;
    return TvFocusDiagnosticsSnapshot(
      activeScopeKey: activeScopeKey,
      activeScopeChain: List.unmodifiable(activeScopeChainKeys),
      currentTargetKey: primary == null
          ? null
          : _targetForNode(primary)?.stableKey,
      currentGroupKey: primary == null
          ? null
          : _groupForNode(primary)?.stableKey,
      registeredScopeCount: _scopesByToken.length,
      registeredGroupCount: _groupsByToken.length,
      registeredTargetCount: _targetsByToken.length,
      recentEvents: List.unmodifiable(_recentEvents),
    );
  }
}

/// 根级以及所有 Group 共用的方向策略。
class TvFocusTraversalPolicy extends ReadingOrderTraversalPolicy {
  @override
  // ignore: must_call_super
  bool inDirection(FocusNode currentNode, TraversalDirection direction) {
    final runtime = TvFocusRuntime.current;
    if (runtime != null) {
      runtime.moveFocus(currentNode, direction);
      // 终态原地驻留锁：只要处于 TvFocusRuntime 接管下，始终消费方向事件；
      // 若责任链未找到任何合格的 TV 目标，焦点原地不动，绝不泄漏给 Flutter 默认遍历。
      return true;
    }
    return super.inDirection(currentNode, direction);
  }
}
