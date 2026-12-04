import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'tv_focus_id.dart';
import 'tv_focus_runtime.dart';
import 'tv_focus_types.dart';

/// 旧 Group 控制兼容接口。
abstract interface class TvFocusGroupHandle {
  bool focusRestoredOrEntry();
  FocusNode? get scopeNode;
}

class _RegisteredNode {
  final TvFocusId id;
  final FocusNode node;
  final Object token;
  final int order;

  const _RegisteredNode({
    required this.id,
    required this.node,
    required this.token,
    required this.order,
  });
}

class _RegisteredGroup {
  final TvFocusId id;
  final TvFocusGroupHandle handle;
  final Object token;
  final int order;

  const _RegisteredGroup({
    required this.id,
    required this.handle,
    required this.token,
    required this.order,
  });
}

/// 命名焦点兼容层。
///
/// v2 中真正的 Scope/Group/Target 调度由 [TvFocusRuntime] 负责；该协调器只
/// 保留现存业务的 [TvFocusId] 路由入口，并按活动 Scope 选择注册项。
class TvFocusCoordinator {
  TvFocusCoordinator._();

  static final TvFocusCoordinator instance = TvFocusCoordinator._();

  final List<_RegisteredNode> _nodes = [];
  final List<_RegisteredGroup> _groups = [];
  final List<TvFocusId> _originStack = [];
  int _registrationOrder = 0;

  void registerNode(TvFocusId id, FocusNode node, Object token) {
    _nodes.removeWhere((entry) => identical(entry.token, token));
    _nodes.add(
      _RegisteredNode(
        id: id,
        node: node,
        token: token,
        order: ++_registrationOrder,
      ),
    );
  }

  void registerGroup(TvFocusId id, TvFocusGroupHandle handle, Object token) {
    _groups.removeWhere((entry) => identical(entry.token, token));
    _groups.add(
      _RegisteredGroup(
        id: id,
        handle: handle,
        token: token,
        order: ++_registrationOrder,
      ),
    );
  }

  void unregister(TvFocusId id, Object token) {
    _nodes.removeWhere(
      (entry) => identical(entry.token, token) && entry.id == id,
    );
    _groups.removeWhere(
      (entry) => identical(entry.token, token) && entry.id == id,
    );
  }

  /// 执行命名焦点转移。
  ///
  /// `waitNextFrame` 兼容旧调用，但同步返回值只表示已找到可调度注册项。
  /// 需要 definite result 时使用 [requestFocusTo]。
  bool focusTo(
    TvFocusId targetId, {
    bool waitNextFrame = false,
    VoidCallback? beforeFocus,
  }) {
    beforeFocus?.call();
    if (waitNextFrame) {
      final canSchedule = _hasRegisteredTarget(targetId);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _focusSync(targetId);
      });
      return canSchedule;
    }
    return _focusSync(targetId);
  }

  /// 返回真实焦点请求结果。
  Future<TvFocusResult> requestFocusTo(
    TvFocusId targetId, {
    bool waitNextFrame = false,
    VoidCallback? beforeFocus,
    TvFocusReason reason = TvFocusReason.programmatic,
  }) async {
    beforeFocus?.call();
    if (waitNextFrame) {
      await WidgetsBinding.instance.endOfFrame;
    }
    final accepted = _focusSync(targetId, reason: reason);
    if (!accepted) {
      return const TvFocusResult(TvFocusResultStatus.targetUnavailable);
    }
    final node = _matchingNodes(targetId).isEmpty
        ? null
        : _matchingNodes(targetId).first.node;
    return TvFocusResult(
      TvFocusResultStatus.success,
      node: node ?? FocusManager.instance.primaryFocus,
    );
  }

  bool _hasRegisteredTarget(TvFocusId targetId) {
    return _matchingNodes(targetId).isNotEmpty ||
        _matchingGroups(targetId).isNotEmpty;
  }

  bool _focusSync(
    TvFocusId targetId, {
    TvFocusReason reason = TvFocusReason.programmatic,
  }) {
    final runtime = TvFocusRuntime.current;
    for (final entry in _matchingNodes(targetId)) {
      if (runtime != null && !runtime.canRequestNode(entry.node)) continue;
      if (!_nodeIsMounted(entry.node)) continue;
      entry.node.requestFocus();
      return true;
    }
    for (final entry in _matchingGroups(targetId)) {
      if (runtime != null && entry.handle is TvFocusGroupController) {
        if (!runtime.canRequestGroup(entry.handle as TvFocusGroupController)) {
          continue;
        }
      }
      if (entry.handle.focusRestoredOrEntry()) return true;
    }
    return false;
  }

  List<_RegisteredNode> _matchingNodes(TvFocusId targetId) {
    final matches = _nodes
        .where((entry) => entry.id == targetId && _nodeIsMounted(entry.node))
        .toList(growable: false);
    final activeScope = TvFocusRuntime.current?.activeScopeKey;
    matches.sort((a, b) {
      final aScope = TvFocusRuntime.current?.scopeKeyForNode(a.node);
      final bScope = TvFocusRuntime.current?.scopeKeyForNode(b.node);
      final aActive = activeScope == null || aScope == activeScope;
      final bActive = activeScope == null || bScope == activeScope;
      if (aActive != bActive) return aActive ? -1 : 1;
      return b.order.compareTo(a.order);
    });
    return matches;
  }

  List<_RegisteredGroup> _matchingGroups(TvFocusId targetId) {
    final matches = _groups
        .where(
          (entry) =>
              entry.id == targetId && entry.handle.scopeNode?.context != null,
        )
        .toList(growable: false);
    final activeScope = TvFocusRuntime.current?.activeScopeKey;
    matches.sort((a, b) {
      final aScope = a.handle.scopeNode == null
          ? null
          : TvFocusRuntime.current?.scopeKeyForNode(a.handle.scopeNode!);
      final bScope = b.handle.scopeNode == null
          ? null
          : TvFocusRuntime.current?.scopeKeyForNode(b.handle.scopeNode!);
      final aActive = activeScope == null || aScope == activeScope;
      final bActive = activeScope == null || bScope == activeScope;
      if (aActive != bActive) return aActive ? -1 : 1;
      return b.order.compareTo(a.order);
    });
    return matches;
  }

  bool _nodeIsMounted(FocusNode node) {
    final context = node.context;
    return context != null && context.mounted;
  }

  TvFocusId? get currentFocusId {
    final primary = FocusManager.instance.primaryFocus;
    if (primary == null) return null;

    FocusNode? cursor = primary;
    while (cursor != null) {
      for (final entry in _nodes) {
        if (identical(entry.node, cursor)) return entry.id;
      }
      for (final entry in _groups) {
        if (identical(entry.handle.scopeNode, cursor)) return entry.id;
      }
      cursor = cursor.parent;
    }
    return null;
  }

  bool get isTopNavFocused => currentFocusId?.isTopNav ?? false;

  void pushOrigin([TvFocusId? explicitOrigin]) {
    final origin = explicitOrigin ?? currentFocusId;
    if (origin != null) _originStack.add(origin);
  }

  bool popOrigin({TvFocusId? fallback, bool waitNextFrame = true}) {
    final target = _originStack.isNotEmpty
        ? _originStack.removeLast()
        : fallback;
    if (target == null) return false;
    return focusTo(target, waitNextFrame: waitNextFrame);
  }

  void clearAll() {
    _nodes.clear();
    _groups.clear();
    _originStack.clear();
    _registrationOrder = 0;
  }
}

final tvFocusCoordinatorProvider = Provider<TvFocusCoordinator>((ref) {
  return TvFocusCoordinator.instance;
});
