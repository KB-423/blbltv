import 'dart:math' as math;
import 'package:flutter/widgets.dart';

import 'tv_focus_coordinator.dart';
import 'tv_focus_id.dart';

/// 焦点进入区域时的落焦策略（对标 Compose `focusRestorer`）
enum TvEnterBehavior {
  /// 优先恢复上次离开时的子节点；若无记忆则落焦 `isEntry` 或首个节点
  restore,

  /// 每次均落焦 `isEntry`（或首部节点）
  entry,

  /// 交由几何最近策略
  nearest,
}

/// 焦点到达区域边缘时的行为策略
enum TvEdgeBehavior {
  /// 离开当前区域，交由外层区域或 `onExit` 处理
  leave,

  /// 阻断在边缘不动，并触发 `onEdge`
  stop,

  /// 循环回本区域对侧边缘
  wrap,
}

/// 供 [TvFocusable] 标记是否为区域入口项的轻量级 Expando
abstract final class TvFocusMarks {
  static final Expando<bool> isEntry = Expando<bool>('tv.focus.entry');
}

class _GroupMemoryEntry {
  WeakReference<FocusNode>? lastNode;
  Rect? lastRect;
}

/// 声明式焦点区域容器（对标 Jetpack Compose `focusGroup` + `focusRestorer` + `focusProperties`）。
///
/// 特性：
/// 1. 组内寻焦隔离：同方向寻焦严格限制在组内，杜绝顶部工具栏斜向串焦至下方网格；
/// 2. 记忆恢复 (`memoryKey` / `enter: TvEnterBehavior.restore`)：离开再回来精准回到上次卡片；
/// 3. 声明式边缘控制与命名出口 (`onExit`)：支持直接跳转到指定 `TvFocusId`。
class TvFocusGroup extends StatefulWidget {
  final TvFocusId? id;
  final String? memoryKey;
  final TvEnterBehavior enter;
  final TvEdgeBehavior horizontalEdge;
  final TvEdgeBehavior verticalEdge;
  final TvEdgeBehavior? leftEdge;
  final TvEdgeBehavior? rightEdge;
  final TvEdgeBehavior? upEdge;
  final TvEdgeBehavior? downEdge;
  final ValueChanged<TraversalDirection>? onEdge;
  final ValueChanged<bool>? onFocusChange;
  final TvFocusId? Function(TraversalDirection direction)? onExit;
  final String? debugLabel;
  final Widget child;

  const TvFocusGroup({
    super.key,
    this.id,
    this.memoryKey,
    this.enter = TvEnterBehavior.restore,
    this.horizontalEdge = TvEdgeBehavior.leave,
    this.verticalEdge = TvEdgeBehavior.leave,
    this.leftEdge,
    this.rightEdge,
    this.upEdge,
    this.downEdge,
    this.onEdge,
    this.onFocusChange,
    this.onExit,
    this.debugLabel,
    required this.child,
  });

  @override
  State<TvFocusGroup> createState() => _TvFocusGroupState();
}

class _TvFocusGroupState extends State<TvFocusGroup> implements TvFocusGroupHandle {
  static final Map<String, _GroupMemoryEntry> _persistentMemory = {};

  late final FocusNode _groupNode;
  final Object _token = Object();
  _GroupMemoryEntry _localMemory = _GroupMemoryEntry();
  bool _hasFocus = false;

  @override
  FocusNode? get scopeNode => _groupNode;

  _GroupMemoryEntry get _memory {
    final key = widget.memoryKey ?? widget.id?.key;
    if (key == null) return _localMemory;
    return _persistentMemory.putIfAbsent(key, _GroupMemoryEntry.new);
  }

  @override
  void initState() {
    super.initState();
    _groupNode = FocusNode(
      debugLabel: widget.debugLabel ?? widget.id?.key ?? 'TvFocusGroup',
      skipTraversal: true,
      canRequestFocus: false,
    );
    if (widget.id != null) {
      TvFocusCoordinator.instance.registerGroup(widget.id!, this, _token);
    }
    FocusManager.instance.addListener(_onPrimaryFocusChanged);
  }

  void _onPrimaryFocusChanged() {
    if (!mounted || !_groupNode.hasFocus) return;
    final primary = FocusManager.instance.primaryFocus;
    if (primary != null && !identical(primary, _groupNode)) {
      _memory.lastNode = WeakReference(primary);
      _memory.lastRect = _rectOf(primary);
    }
  }

  @override
  void didUpdateWidget(TvFocusGroup oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id) {
      if (oldWidget.id != null) {
        TvFocusCoordinator.instance.unregister(oldWidget.id!, _token);
      }
      if (widget.id != null) {
        TvFocusCoordinator.instance.registerGroup(widget.id!, this, _token);
      }
    }
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_onPrimaryFocusChanged);
    if (widget.id != null) {
      TvFocusCoordinator.instance.unregister(widget.id!, _token);
    }
    _groupNode.dispose();
    super.dispose();
  }

  void _handleFocusChange(bool focused) {
    if (focused) {
      final primary = FocusManager.instance.primaryFocus;
      if (primary != null && !identical(primary, _groupNode)) {
        _memory.lastNode = WeakReference(primary);
        _memory.lastRect = _rectOf(primary);
      }
    }
    if (_hasFocus != focused) {
      _hasFocus = focused;
      widget.onFocusChange?.call(focused);
    }
  }

  @override
  bool focusRestoredOrEntry() {
    final candidates = _collectUsableDescendants();
    if (candidates.isEmpty) return false;

    if (widget.enter == TvEnterBehavior.restore) {
      final remembered = _memory.lastNode?.target;
      if (remembered != null &&
          candidates.any((n) => identical(n, remembered)) &&
          remembered.canRequestFocus) {
        remembered.requestFocus();
        return true;
      }
      final lastRect = _memory.lastRect;
      if (lastRect != null) {
        final nearest = _nearestByRect(candidates, lastRect.center);
        if (nearest != null) {
          nearest.requestFocus();
          return true;
        }
      }
    }

    for (final node in candidates) {
      if (TvFocusMarks.isEntry[node] ?? false) {
        node.requestFocus();
        return true;
      }
    }

    // 默认取阅读顺序最左上节点
    final first = _topLeftMost(candidates);
    if (first != null) {
      first.requestFocus();
      return true;
    }
    return false;
  }

  List<FocusNode> _collectUsableDescendants() {
    final result = <FocusNode>[];
    void visit(FocusNode node) {
      for (final child in node.children) {
        if (child.canRequestFocus &&
            !child.skipTraversal &&
            child.context != null &&
            child.context!.mounted &&
            _rectOf(child) != null) {
          result.add(child);
        }
        visit(child);
      }
    }

    visit(_groupNode);
    return result;
  }

  TvEdgeBehavior _edgeFor(TraversalDirection direction) {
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
  Widget build(BuildContext context) {
    return Focus(
      focusNode: _groupNode,
      skipTraversal: true,
      canRequestFocus: false,
      onFocusChange: _handleFocusChange,
      child: FocusTraversalGroup(
        policy: _TvGroupTraversalPolicy(state: this),
        child: widget.child,
      ),
    );
  }
}

class _TvGroupTraversalPolicy extends ReadingOrderTraversalPolicy {
  final _TvFocusGroupState state;

  _TvGroupTraversalPolicy({required this.state});

  @override
  // ignore: must_call_super
  bool inDirection(FocusNode currentNode, TraversalDirection direction) {
    final candidates = state._collectUsableDescendants();
    final currentRect = _rectOf(currentNode);

    if (currentRect != null && candidates.isNotEmpty) {
      final best = _findBestInDirection(
        currentNode: currentNode,
        currentRect: currentRect,
        candidates: candidates,
        direction: direction,
      );
      if (best != null) {
        best.requestFocus();
        _ensureNodeVisible(best);
        return true;
      }
    }

    // 若组内当前已构建节点在目标方向已无候选，检查最近的可滚动容器是否仍有未滚动到的区域
    if (currentRect != null &&
        _tryScrollAndFocusNext(currentNode, currentRect, direction)) {
      return true;
    }

    // 组内该方向已达边缘
    final edge = state._edgeFor(direction);
    if (edge == TvEdgeBehavior.stop) {
      state.widget.onEdge?.call(direction);
      return true;
    }

    if (edge == TvEdgeBehavior.wrap && currentRect != null && candidates.isNotEmpty) {
      final wrapped = _findWrapTarget(
        currentNode: currentNode,
        currentRect: currentRect,
        candidates: candidates,
        direction: direction,
      );
      if (wrapped != null) {
        wrapped.requestFocus();
        _ensureNodeVisible(wrapped);
        return true;
      }
      state.widget.onEdge?.call(direction);
      return true;
    }

    // edge == TvEdgeBehavior.leave
    final exitTarget = state.widget.onExit?.call(direction);
    if (exitTarget != null) {
      if (TvFocusCoordinator.instance.focusTo(exitTarget)) {
        return true;
      }
    }

    state.widget.onEdge?.call(direction);
    // 显式向上冒泡委托给父级 FocusTraversalGroup（Flutter 原生 focusInDirection 返回 false 不会自动上溯）
    final groupContext = state.context;
    if (groupContext.mounted) {
      final parentPolicy = FocusTraversalGroup.maybeOf(groupContext);
      if (parentPolicy != null && parentPolicy != this) {
        return parentPolicy.inDirection(currentNode, direction);
      }
    }
    return false;
  }

  /// 确保获得焦点的节点平顺滚动进入其所属 Scrollable 的安全可视区。
  void _ensureNodeVisible(FocusNode node) {
    final ctx = node.context;
    if (ctx == null || !ctx.mounted) return;
    final scrollable = Scrollable.maybeOf(ctx);
    if (scrollable == null) return;
    final scrollableBox = scrollable.context.findRenderObject();
    final nodeBox = ctx.findRenderObject();
    if (scrollableBox is! RenderBox ||
        nodeBox is! RenderBox ||
        !scrollableBox.attached ||
        !nodeBox.attached ||
        !scrollableBox.hasSize ||
        !nodeBox.hasSize) {
      return;
    }
    final viewportRect = MatrixUtils.transformRect(
      scrollableBox.getTransformTo(null),
      Offset.zero & scrollableBox.size,
    );
    final nodeRect = MatrixUtils.transformRect(
      nodeBox.getTransformTo(null),
      Offset.zero & nodeBox.size,
    );
    final isVertical = scrollable.axisDirection == AxisDirection.down ||
        scrollable.axisDirection == AxisDirection.up;
    final needsScroll = isVertical
        ? (nodeRect.top < viewportRect.top + 12.0 ||
            nodeRect.bottom > viewportRect.bottom - 12.0)
        : (nodeRect.left < viewportRect.left + 12.0 ||
            nodeRect.right > viewportRect.right - 12.0);
    if (!needsScroll) return;

    Scrollable.ensureVisible(
      ctx,
      alignment: 0.38,
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
    );
  }

  /// 当懒加载列表/网格（如 GridView.builder）下游节点尚未构建时，
  /// 先推动对应的 Scrollable 步进滚动以触发构建，并在下一帧自动落焦。
  bool _tryScrollAndFocusNext(
    FocusNode currentNode,
    Rect currentRect,
    TraversalDirection direction,
  ) {
    final ctx = currentNode.context;
    if (ctx == null || !ctx.mounted) return false;
    final scrollable = Scrollable.maybeOf(ctx);
    if (scrollable == null) return false;

    final isVerticalScroll = scrollable.axisDirection == AxisDirection.down ||
        scrollable.axisDirection == AxisDirection.up;
    final isVerticalDir = direction == TraversalDirection.up ||
        direction == TraversalDirection.down;
    if (isVerticalScroll != isVerticalDir) return false;

    final position = scrollable.position;
    if (!position.hasPixels || !position.hasContentDimensions) return false;

    final forward = (direction == TraversalDirection.down ||
        direction == TraversalDirection.right);
    final canScroll = forward
        ? position.pixels < position.maxScrollExtent - 1.0
        : position.pixels > position.minScrollExtent + 1.0;
    if (!canScroll) return false;

    final step = ((isVerticalDir ? currentRect.height : currentRect.width) * 0.9)
        .clamp(120.0, position.viewportDimension * 0.65);
    final targetPixels = (position.pixels + (forward ? step : -step))
        .clamp(position.minScrollExtent, position.maxScrollExtent);

    position.jumpTo(targetPixels);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!state.mounted) return;
      final refreshed = state._collectUsableDescendants();
      if (refreshed.isEmpty) return;
      final refreshedRect = _rectOf(currentNode) ?? currentRect;
      final next = _findBestInDirection(
        currentNode: currentNode,
        currentRect: refreshedRect,
        candidates: refreshed,
        direction: direction,
      );
      if (next != null) {
        next.requestFocus();
        _ensureNodeVisible(next);
      }
    });
    return true;
  }
}

Rect? _rectOf(FocusNode node) {
  final ctx = node.context;
  if (ctx == null || !ctx.mounted) return null;
  final ro = ctx.findRenderObject();
  if (ro is! RenderBox || !ro.attached || !ro.hasSize) return null;
  return MatrixUtils.transformRect(
    ro.getTransformTo(null),
    Offset.zero & ro.size,
  );
}

FocusNode? _topLeftMost(List<FocusNode> nodes) {
  FocusNode? best;
  Rect? bestRect;
  for (final n in nodes) {
    final r = _rectOf(n);
    if (r == null) continue;
    if (bestRect == null ||
        r.top < bestRect.top - 4.0 ||
        (r.top <= bestRect.top + 4.0 && r.left < bestRect.left)) {
      best = n;
      bestRect = r;
    }
  }
  return best;
}

FocusNode? _nearestByRect(List<FocusNode> nodes, Offset targetCenter) {
  FocusNode? best;
  double bestDist = double.infinity;
  for (final n in nodes) {
    final r = _rectOf(n);
    if (r == null) continue;
    final d = (r.center - targetCenter).distanceSquared;
    if (d < bestDist) {
      bestDist = d;
      best = n;
    }
  }
  return best;
}

FocusNode? _findBestInDirection({
  required FocusNode currentNode,
  required Rect currentRect,
  required List<FocusNode> candidates,
  required TraversalDirection direction,
}) {
  FocusNode? best;
  double bestScore = double.infinity;

  for (final candidate in candidates) {
    if (identical(candidate, currentNode)) continue;
    final rect = _rectOf(candidate);
    if (rect == null) continue;

    final double primaryDist;
    final double secondaryDist;
    final bool hasOverlap;

    switch (direction) {
      case TraversalDirection.right:
        if (rect.center.dx <= currentRect.center.dx + 1.0) continue;
        primaryDist = math.max(0.0, rect.left - currentRect.right) +
            (rect.center.dx - currentRect.center.dx) * 0.1;
        hasOverlap =
            rect.bottom > currentRect.top && rect.top < currentRect.bottom;
        secondaryDist = hasOverlap
            ? (currentRect.center.dy -
                    currentRect.center.dy.clamp(rect.top, rect.bottom))
                .abs()
            : (rect.center.dy - currentRect.center.dy).abs();
        break;
      case TraversalDirection.left:
        if (rect.center.dx >= currentRect.center.dx - 1.0) continue;
        primaryDist = math.max(0.0, currentRect.left - rect.right) +
            (currentRect.center.dx - rect.center.dx) * 0.1;
        hasOverlap =
            rect.bottom > currentRect.top && rect.top < currentRect.bottom;
        secondaryDist = hasOverlap
            ? (currentRect.center.dy -
                    currentRect.center.dy.clamp(rect.top, rect.bottom))
                .abs()
            : (rect.center.dy - currentRect.center.dy).abs();
        break;
      case TraversalDirection.down:
        if (rect.center.dy <= currentRect.center.dy + 1.0) continue;
        primaryDist = math.max(0.0, rect.top - currentRect.bottom) +
            (rect.center.dy - currentRect.center.dy) * 0.1;
        hasOverlap =
            rect.right > currentRect.left && rect.left < currentRect.right;
        secondaryDist = hasOverlap
            ? (currentRect.center.dx -
                    currentRect.center.dx.clamp(rect.left, rect.right))
                .abs()
            : (rect.center.dx - currentRect.center.dx).abs();
        break;
      case TraversalDirection.up:
        if (rect.center.dy >= currentRect.center.dy - 1.0) continue;
        primaryDist = math.max(0.0, currentRect.top - rect.bottom) +
            (currentRect.center.dy - rect.center.dy) * 0.1;
        hasOverlap =
            rect.right > currentRect.left && rect.left < currentRect.right;
        secondaryDist = hasOverlap
            ? (currentRect.center.dx -
                    currentRect.center.dx.clamp(rect.left, rect.right))
                .abs()
            : (rect.center.dx - currentRect.center.dx).abs();
        break;
    }

    // TV 寻焦评分：同轴重叠项强优先，主轴距离权重高于次轴偏移
    final double score =
        (hasOverlap ? 0.0 : 10000.0) + primaryDist + secondaryDist * 2.5;
    if (score < bestScore) {
      bestScore = score;
      best = candidate;
    }
  }

  return best;
}

FocusNode? _findWrapTarget({
  required FocusNode currentNode,
  required Rect currentRect,
  required List<FocusNode> candidates,
  required TraversalDirection direction,
}) {
  FocusNode? best;
  double bestScore = double.infinity;

  for (final candidate in candidates) {
    if (identical(candidate, currentNode)) continue;
    final rect = _rectOf(candidate);
    if (rect == null) continue;

    final double edgePos;
    final double secondaryDist;
    switch (direction) {
      case TraversalDirection.right:
        edgePos = rect.left;
        secondaryDist = (rect.center.dy - currentRect.center.dy).abs();
        break;
      case TraversalDirection.left:
        edgePos = -rect.right;
        secondaryDist = (rect.center.dy - currentRect.center.dy).abs();
        break;
      case TraversalDirection.down:
        edgePos = rect.top;
        secondaryDist = (rect.center.dx - currentRect.center.dx).abs();
        break;
      case TraversalDirection.up:
        edgePos = -rect.bottom;
        secondaryDist = (rect.center.dx - currentRect.center.dx).abs();
        break;
    }

    final score = secondaryDist * 3.0 + edgePos;
    if (score < bestScore) {
      bestScore = score;
      best = candidate;
    }
  }

  return best;
}
