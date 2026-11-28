import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'tv_focus_id.dart';

/// 区域控制器句柄，供 [TvFocusCoordinator] 触发区域记忆恢复。
abstract interface class TvFocusGroupHandle {
  bool focusRestoredOrEntry();
  FocusNode? get scopeNode;
}

class _RegisteredNode {
  final FocusNode node;
  final Object token;
  const _RegisteredNode(this.node, this.token);
}

class _RegisteredGroup {
  final TvFocusGroupHandle handle;
  final Object token;
  const _RegisteredGroup(this.handle, this.token);
}

/// 命名焦点注册表与转移协调器（对标 Compose for TV `FocusRequester` 路由中心）。
///
/// 核心能力：
/// 1. 按 [TvFocusId] 注册单节点或区域（带 Token 身份校验，防止页面切换动画重叠期误注销）；
/// 2. `focusTo(id)` 实现跨区命名焦点转移；
/// 3. `pushOrigin` / `popOrigin` 维护弹窗/浮层打开前后的来源焦点归还栈；
/// 4. 实时基于 `FocusManager.instance.primaryFocus` 判定当前所属域（如 `isTopNavFocused`）。
class TvFocusCoordinator {
  TvFocusCoordinator._();

  static final TvFocusCoordinator instance = TvFocusCoordinator._();

  final Map<TvFocusId, _RegisteredNode> _nodes = {};
  final Map<TvFocusId, _RegisteredGroup> _groups = {};
  final List<TvFocusId> _originStack = [];

  void registerNode(TvFocusId id, FocusNode node, Object token) {
    _nodes[id] = _RegisteredNode(node, token);
  }

  void registerGroup(TvFocusId id, TvFocusGroupHandle handle, Object token) {
    _groups[id] = _RegisteredGroup(handle, token);
  }

  void unregister(TvFocusId id, Object token) {
    final n = _nodes[id];
    if (n != null && identical(n.token, token)) {
      _nodes.remove(id);
    }
    final g = _groups[id];
    if (g != null && identical(g.token, token)) {
      _groups.remove(id);
    }
  }

  /// 执行命名焦点转移。
  /// - [beforeFocus]：聚焦前的状态变更（如展开折叠顶栏）；
  /// - [waitNextFrame]：等待下一帧树挂载完成后再落焦。
  bool focusTo(
    TvFocusId targetId, {
    bool waitNextFrame = false,
    VoidCallback? beforeFocus,
  }) {
    beforeFocus?.call();
    if (waitNextFrame) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _focusSync(targetId);
      });
      return true;
    }
    return _focusSync(targetId);
  }

  bool _focusSync(TvFocusId targetId) {
    final regNode = _nodes[targetId];
    if (regNode != null &&
        regNode.node.context != null &&
        regNode.node.context!.mounted &&
        regNode.node.canRequestFocus) {
      regNode.node.requestFocus();
      return true;
    }

    final regGroup = _groups[targetId];
    if (regGroup != null) {
      return regGroup.handle.focusRestoredOrEntry();
    }
    return false;
  }

  /// 实时查询当前 `primaryFocus` 所属的命名焦点或命名区域 ID。
  TvFocusId? get currentFocusId {
    final primary = FocusManager.instance.primaryFocus;
    if (primary == null) return null;

    for (final entry in _nodes.entries) {
      if (identical(entry.value.node, primary)) {
        return entry.key;
      }
    }

    FocusNode? cursor = primary;
    while (cursor != null) {
      for (final entry in _nodes.entries) {
        if (identical(entry.value.node, cursor)) {
          return entry.key;
        }
      }
      for (final entry in _groups.entries) {
        if (identical(entry.value.handle.scopeNode, cursor)) {
          return entry.key;
        }
      }
      cursor = cursor.parent;
    }
    return null;
  }

  /// 当前焦点是否位于顶部功能栏或分类导航域
  bool get isTopNavFocused => currentFocusId?.isTopNav ?? false;

  /// 记录当前焦点来源至归还栈（用于打开浮层/抽屉前保存锚点）
  void pushOrigin([TvFocusId? explicitOrigin]) {
    final origin = explicitOrigin ?? currentFocusId;
    if (origin != null) {
      _originStack.add(origin);
    }
  }

  /// 弹出来源焦点并归还（若栈空或原节点不可达，则回退至 [fallback]）
  bool popOrigin({TvFocusId? fallback, bool waitNextFrame = true}) {
    final target = _originStack.isNotEmpty ? _originStack.removeLast() : fallback;
    if (target == null) return false;
    return focusTo(target, waitNextFrame: waitNextFrame);
  }

  void clearAll() {
    _nodes.clear();
    _groups.clear();
    _originStack.clear();
  }
}

final tvFocusCoordinatorProvider = Provider<TvFocusCoordinator>((ref) {
  return TvFocusCoordinator.instance;
});
