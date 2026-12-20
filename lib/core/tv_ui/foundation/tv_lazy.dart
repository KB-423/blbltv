import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../tv_focus/tv_focus.dart';
import '../../utils/tv_center_locked_scroll.dart';

typedef TvLazyItemBuilder = Widget Function(BuildContext context, int index);

/// Lazy 主滚动轴上的焦点对齐策略。
enum TvLazyFocusAlignment {
  /// 沿用 Flutter 与 TvFocusRuntime 的默认可见性处理。
  none,

  /// 获焦项固定在居中槽位，列表通过同步 offset 位移切到相邻项。
  center,

  /// Compose for TV 风格 Pivot 滚动：每次切换焦点平滑对齐到固定视觉锚点。
  pivot,

  /// 整行/整层顶对齐滚离：获焦行对齐视窗顶部安全区，上一行完整滚出视窗，不残留半截卡片或标题。
  start,
}

ScrollCacheExtent? _scrollCacheExtent(double? pixels) {
  return pixels == null ? null : ScrollCacheExtent.pixels(pixels);
}

class _TvLazyItemKey extends LocalKey {
  final Key inner;

  const _TvLazyItemKey(this.inner);

  @override
  bool operator ==(Object other) =>
      other is _TvLazyItemKey && other.inner == inner;

  @override
  int get hashCode => Object.hash(_TvLazyItemKey, inner);
}

ChildIndexGetter? _wrapFindItemIndexCallback(ChildIndexGetter? callback) {
  if (callback == null) return null;
  return (Key key) => callback(key is _TvLazyItemKey ? key.inner : key);
}

/// 包装懒加载子项以注入逻辑索引，同时使用私有 [_TvLazyItemKey] 代理原 Key，
/// 既保证 `findItemIndexCallback`（如头部裁剪防抖）能正确匹配到原 Element，
/// 又不会与业务子项自身的 Key 发生重复（避免 `find.byKey` 命中两个节点）。
Widget _wrapLazyItem(Widget child, int index) {
  final childKey = child.key;
  return TvLazyItemIndexScope(
    key: childKey == null || childKey is GlobalKey
        ? null
        : _TvLazyItemKey(childKey),
    index: index,
    child: child,
  );
}

class TvLazyListState {
  TvLazyListState({
    this.estimatedItemExtent = 64,
    ScrollController? controller,
    this.ownsController = true,
  }) : controller = controller ?? ScrollController();

  final ScrollController controller;
  final double estimatedItemExtent;
  final bool ownsController;
  int _requestGeneration = 0;
  bool _disposed = false;

  bool get isAttached => controller.hasClients;
  double get pixels => controller.hasClients ? controller.position.pixels : 0;
  double get maxScrollExtent =>
      controller.hasClients ? controller.position.maxScrollExtent : 0;
  double get viewportDimension =>
      controller.hasClients ? controller.position.viewportDimension : 0;
  bool get isScrollInProgress =>
      controller.hasClients && controller.position.isScrollingNotifier.value;

  Future<bool> scrollToItem(int index, {bool animate = false}) async {
    if (_disposed || index < 0) return false;
    final generation = ++_requestGeneration;
    await WidgetsBinding.instance.endOfFrame;
    if (_disposed ||
        generation != _requestGeneration ||
        !controller.hasClients) {
      return false;
    }
    final position = controller.position;
    final target = (index * estimatedItemExtent)
        .clamp(
          position.minScrollExtent,
          math.max(position.minScrollExtent, position.maxScrollExtent),
        )
        .toDouble();
    if (animate) {
      await controller.animateTo(
        target,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    } else {
      controller.jumpTo(target);
    }
    return !_disposed && generation == _requestGeneration;
  }

  Future<bool> bringIntoView(int index) {
    return scrollToItem(index, animate: true);
  }

  void cancelPendingRequests() {
    _requestGeneration++;
  }

  void dispose() {
    _disposed = true;
    cancelPendingRequests();
    if (ownsController) controller.dispose();
  }
}

class TvLazyColumn extends StatelessWidget {
  final TvLazyListState state;
  final int itemCount;
  final TvLazyItemBuilder itemBuilder;
  final String focusGroupKey;
  final String memoryKey;
  final EdgeInsets contentPadding;
  final double spacing;
  final bool reverse;
  final TvEdgeBehavior horizontalEdge;
  final TvEdgeBehavior verticalEdge;
  final Widget? header;
  final Widget? footer;
  final ScrollPhysics? physics;
  final double? cacheExtent;
  final int? Function(Key key)? findItemIndexCallback;
  final Widget? separator;
  final TvLazyFocusAlignment focusAlignment;
  final double pivotFraction;
  /// `TvLazyFocusAlignment.start` 模式下顶部安全预留偏移（默认等于 `contentPadding.top`）。
  final double? startLeadingInset;
  /// 顶部边缘羽化渐变高度（> 0 时启用顶部平滑渐隐，避免滚动卡片在全屏底图上产生突兀硬切边）
  final double topFadeExtent;

  const TvLazyColumn({
    super.key,
    required this.state,
    required this.itemCount,
    required this.itemBuilder,
    this.focusGroupKey = 'lazy.column',
    this.memoryKey = 'lazy.column',
    this.contentPadding = EdgeInsets.zero,
    this.spacing = 0,
    this.reverse = false,
    this.horizontalEdge = TvEdgeBehavior.stop,
    this.verticalEdge = TvEdgeBehavior.leave,
    this.header,
    this.footer,
    this.physics,
    this.cacheExtent,
    this.findItemIndexCallback,
    this.separator,
    this.focusAlignment = TvLazyFocusAlignment.none,
    this.pivotFraction = 0.28,
    this.startLeadingInset,
    this.topFadeExtent = 0,
  });

  @override
  Widget build(BuildContext context) {
    final hasHeaderOrFooter = header != null || footer != null;
    Widget list = hasHeaderOrFooter
        ? CustomScrollView(
            controller: state.controller,
            reverse: reverse,
            physics: physics,
            clipBehavior: Clip.none,
            scrollCacheExtent: _scrollCacheExtent(cacheExtent),
            slivers: [
              if (header != null)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.only(
                      left: contentPadding.left,
                      right: contentPadding.right,
                      top: contentPadding.top,
                    ),
                    child: header,
                  ),
                ),
              SliverPadding(
                padding: EdgeInsets.only(
                  left: contentPadding.left,
                  right: contentPadding.right,
                  top: header == null ? contentPadding.top : 0,
                  bottom: footer == null ? contentPadding.bottom : 0,
                ),
                sliver: SliverList.separated(
                  itemCount: itemCount,
                  itemBuilder: (context, index) =>
                      _wrapLazyItem(itemBuilder(context, index), index),
                  separatorBuilder: (_, _) =>
                      separator ?? SizedBox(height: spacing),
                  findItemIndexCallback:
                      _wrapFindItemIndexCallback(findItemIndexCallback),
                ),
              ),
              if (footer != null)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.only(
                      left: contentPadding.left,
                      right: contentPadding.right,
                      bottom: contentPadding.bottom,
                    ),
                    child: footer,
                  ),
                ),
            ],
          )
        : ListView.separated(
            controller: state.controller,
            reverse: reverse,
            physics: physics,
            clipBehavior: Clip.none,
            scrollCacheExtent: _scrollCacheExtent(cacheExtent),
            findItemIndexCallback:
                _wrapFindItemIndexCallback(findItemIndexCallback),
            padding: contentPadding,
            itemCount: itemCount,
            itemBuilder: (context, index) =>
                _wrapLazyItem(itemBuilder(context, index), index),
            separatorBuilder: (_, _) => separator ?? SizedBox(height: spacing),
          );
    if (focusAlignment == TvLazyFocusAlignment.center) {
      list = _TvLazyCenterLockedFocus(
        state: state,
        focusGroupKey: focusGroupKey,
        leadingExtent: contentPadding.top,
        child: list,
      );
    }
    if (topFadeExtent > 0) {
      list = _TvTopFadeEdge(fadeExtent: topFadeExtent, child: list);
    } else if (focusAlignment == TvLazyFocusAlignment.start) {
      // 横向预留 48px、底部预留 24px；顶部按 (spacing - contentPadding.top) 自动外扩，
      // 既让首行辉光自由向上溢出，又确保滚走的上一行被完全裁切不露头。
      final topOverscan = (spacing - contentPadding.top).clamp(0.0, 24.0);
      list = ClipRect(
        clipper: _TvVerticalOnlyClipper(
          horizontalOverscan: 48.0,
          topOverscan: topOverscan,
          bottomOverscan: 24.0,
        ),
        child: list,
      );
    }
    final double? resolvedPivot = switch (focusAlignment) {
      TvLazyFocusAlignment.pivot => pivotFraction,
      TvLazyFocusAlignment.start => 0.0,
      _ => null,
    };
    return TvFocusGroup(
      stableKey: focusGroupKey,
      memoryKey: memoryKey,
      horizontalEdge: horizontalEdge,
      verticalEdge: verticalEdge,
      pivotAlignment: resolvedPivot,
      pivotLeadingPadding: focusAlignment == TvLazyFocusAlignment.start
          ? (startLeadingInset ?? contentPadding.top)
          : 0.0,
      onMaterializeItem: (index) => state.scrollToItem(index, animate: false),
      child: list,
    );
  }
}

class _TvLazyCenterLockedFocus extends StatefulWidget {
  const _TvLazyCenterLockedFocus({
    required this.state,
    required this.focusGroupKey,
    required this.leadingExtent,
    required this.child,
  });

  final TvLazyListState state;
  final String focusGroupKey;
  final double leadingExtent;
  final Widget child;

  @override
  State<_TvLazyCenterLockedFocus> createState() =>
      _TvLazyCenterLockedFocusState();
}

class _TvLazyCenterLockedFocusState extends State<_TvLazyCenterLockedFocus> {
  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_handlePrimaryFocusChanged);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_handlePrimaryFocusChanged);
    super.dispose();
  }

  void _handlePrimaryFocusChanged() {
    if (!mounted) return;
    final runtime = TvFocusRuntime.current;
    if (runtime == null || runtime.currentGroupKey != widget.focusGroupKey) {
      return;
    }
    final focusOrder = runtime.currentTargetFocusOrder;
    if (focusOrder == null ||
        focusOrder < 0 ||
        focusOrder != focusOrder.roundToDouble()) {
      return;
    }

    TvCenterLockedScrollHelper.scrollToFocusedItem(
      controller: widget.state.controller,
      index: focusOrder.round(),
      itemExtent: widget.state.estimatedItemExtent,
      additionalLeadingExtent: widget.leadingExtent,
      animate: false,
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class TvLazyRow extends StatelessWidget {
  final TvLazyListState state;
  final int itemCount;
  final TvLazyItemBuilder itemBuilder;
  final String focusGroupKey;
  final String memoryKey;
  final EdgeInsets contentPadding;
  final double spacing;
  final bool reverse;
  final TvEdgeBehavior horizontalEdge;
  final TvEdgeBehavior verticalEdge;
  final ScrollPhysics? physics;
  final double? cacheExtent;
  final Widget? separator;
  final TvLazyFocusAlignment focusAlignment;
  final double pivotFraction;

  const TvLazyRow({
    super.key,
    required this.state,
    required this.itemCount,
    required this.itemBuilder,
    this.focusGroupKey = 'lazy.row',
    this.memoryKey = 'lazy.row',
    this.contentPadding = EdgeInsets.zero,
    this.spacing = 0,
    this.reverse = false,
    this.horizontalEdge = TvEdgeBehavior.stop,
    this.verticalEdge = TvEdgeBehavior.leave,
    this.physics,
    this.cacheExtent,
    this.separator,
    this.focusAlignment = TvLazyFocusAlignment.none,
    this.pivotFraction = 0.22,
  });

  @override
  Widget build(BuildContext context) {
    return TvFocusGroup(
      stableKey: focusGroupKey,
      memoryKey: memoryKey,
      horizontalEdge: horizontalEdge,
      verticalEdge: verticalEdge,
      pivotAlignment: focusAlignment == TvLazyFocusAlignment.pivot
          ? pivotFraction
          : null,
      onMaterializeItem: (index) => state.scrollToItem(index, animate: false),
      child: ListView.separated(
        controller: state.controller,
        scrollDirection: Axis.horizontal,
        reverse: reverse,
        physics: physics,
        clipBehavior: Clip.none,
        scrollCacheExtent: _scrollCacheExtent(cacheExtent),
        padding: contentPadding,
        itemCount: itemCount,
        itemBuilder: (context, index) =>
            _wrapLazyItem(itemBuilder(context, index), index),
        separatorBuilder: (_, _) => separator ?? SizedBox(width: spacing),
      ),
    );
  }
}

class TvLazyVerticalGrid extends StatelessWidget {
  final TvLazyListState state;
  final int itemCount;
  final TvLazyItemBuilder itemBuilder;
  final int crossAxisCount;
  final String focusGroupKey;
  final String memoryKey;
  final EdgeInsets contentPadding;
  final double mainAxisSpacing;
  final double crossAxisSpacing;
  final double childAspectRatio;
  final bool reverse;
  final ScrollPhysics? physics;
  final double? cacheExtent;
  final TvEdgeBehavior horizontalEdge;
  final TvEdgeBehavior verticalEdge;
  final Widget? header;
  final Widget? footer;
  final TvLazyFocusAlignment focusAlignment;
  final double pivotFraction;
  /// `TvLazyFocusAlignment.start` 模式下顶部安全预留偏移（默认等于 `contentPadding.top`）。
  final double? startLeadingInset;
  /// 顶部边缘羽化渐变高度（> 0 时启用顶部平滑渐隐，避免滚动网格产生突兀硬切边）
  final double topFadeExtent;

  const TvLazyVerticalGrid({
    super.key,
    required this.state,
    required this.itemCount,
    required this.itemBuilder,
    this.crossAxisCount = 4,
    this.focusGroupKey = 'lazy.verticalGrid',
    this.memoryKey = 'lazy.verticalGrid',
    this.contentPadding = EdgeInsets.zero,
    this.mainAxisSpacing = 0,
    this.crossAxisSpacing = 0,
    this.childAspectRatio = 1,
    this.reverse = false,
    this.physics,
    this.cacheExtent,
    this.horizontalEdge = TvEdgeBehavior.stop,
    this.verticalEdge = TvEdgeBehavior.leave,
    this.header,
    this.footer,
    this.focusAlignment = TvLazyFocusAlignment.none,
    this.pivotFraction = 0.28,
    this.startLeadingInset,
    this.topFadeExtent = 0,
  });

  @override
  Widget build(BuildContext context) {
    assert(crossAxisCount > 0);
    final gridDelegate = SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: crossAxisCount,
      mainAxisSpacing: mainAxisSpacing,
      crossAxisSpacing: crossAxisSpacing,
      childAspectRatio: childAspectRatio,
    );
    final hasHeaderOrFooter = header != null || footer != null;
    Widget grid = hasHeaderOrFooter
        ? CustomScrollView(
            controller: state.controller,
            reverse: reverse,
            physics: physics,
            clipBehavior: Clip.none,
            scrollCacheExtent: _scrollCacheExtent(cacheExtent),
            slivers: [
              if (header != null)
                SliverToBoxAdapter(
                  child: Padding(padding: contentPadding, child: header),
                ),
              SliverPadding(
                padding: contentPadding,
                sliver: SliverGrid.builder(
                  gridDelegate: gridDelegate,
                  itemCount: itemCount,
                  itemBuilder: (context, index) =>
                      _wrapLazyItem(itemBuilder(context, index), index),
                ),
              ),
              if (footer != null)
                SliverToBoxAdapter(
                  child: Padding(padding: contentPadding, child: footer),
                ),
            ],
          )
        : GridView.builder(
            controller: state.controller,
            reverse: reverse,
            physics: physics,
            clipBehavior: Clip.none,
            scrollCacheExtent: _scrollCacheExtent(cacheExtent),
            padding: contentPadding,
            gridDelegate: gridDelegate,
            itemCount: itemCount,
            itemBuilder: (context, index) =>
                _wrapLazyItem(itemBuilder(context, index), index),
          );
    if (topFadeExtent > 0) {
      grid = _TvTopFadeEdge(fadeExtent: topFadeExtent, child: grid);
    } else if (focusAlignment == TvLazyFocusAlignment.start) {
      final topOverscan = (mainAxisSpacing - contentPadding.top).clamp(0.0, 24.0);
      grid = ClipRect(
        clipper: _TvVerticalOnlyClipper(
          horizontalOverscan: 48.0,
          topOverscan: topOverscan,
          bottomOverscan: 24.0,
        ),
        child: grid,
      );
    }
    final double? resolvedPivot = switch (focusAlignment) {
      TvLazyFocusAlignment.pivot => pivotFraction,
      TvLazyFocusAlignment.start => 0.0,
      _ => null,
    };
    return TvFocusGroup(
      stableKey: focusGroupKey,
      memoryKey: memoryKey,
      horizontalEdge: horizontalEdge,
      verticalEdge: verticalEdge,
      pivotAlignment: resolvedPivot,
      pivotLeadingPadding: focusAlignment == TvLazyFocusAlignment.start
          ? (startLeadingInset ?? contentPadding.top)
          : 0.0,
      onMaterializeItem: (index) =>
          state.scrollToItem(index ~/ crossAxisCount, animate: false),
      child: grid,
    );
  }
}

class _TvVerticalOnlyClipper extends CustomClipper<Rect> {
  final double horizontalOverscan;
  final double topOverscan;
  final double bottomOverscan;

  const _TvVerticalOnlyClipper({
    this.horizontalOverscan = 48.0,
    this.topOverscan = 0.0,
    this.bottomOverscan = 24.0,
  });

  @override
  Rect getClip(Size size) {
    return Rect.fromLTRB(
      -horizontalOverscan,
      -topOverscan,
      size.width + horizontalOverscan,
      size.height + bottomOverscan,
    );
  }

  @override
  bool shouldReclip(_TvVerticalOnlyClipper oldClipper) {
    return oldClipper.horizontalOverscan != horizontalOverscan ||
        oldClipper.topOverscan != topOverscan ||
        oldClipper.bottomOverscan != bottomOverscan;
  }
}

class _TvTopFadeEdge extends StatelessWidget {
  final double fadeExtent;
  final Widget child;

  const _TvTopFadeEdge({required this.fadeExtent, required this.child});

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (rect) {
        final stop = rect.height > 0
            ? (fadeExtent / rect.height).clamp(0.0, 0.25)
            : 0.0;
        return LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: const [Color(0x00FFFFFF), Color(0xFFFFFFFF)],
          stops: [0.0, stop],
        ).createShader(rect);
      },
      child: child,
    );
  }
}

class TvLazyHorizontalGrid extends StatelessWidget {
  final TvLazyListState state;
  final int itemCount;
  final TvLazyItemBuilder itemBuilder;
  final int rowCount;
  final String focusGroupKey;
  final String memoryKey;
  final EdgeInsets contentPadding;
  final double mainAxisSpacing;
  final double crossAxisSpacing;
  final double childAspectRatio;
  final bool reverse;
  final ScrollPhysics? physics;
  final double? cacheExtent;
  final TvEdgeBehavior horizontalEdge;
  final TvEdgeBehavior verticalEdge;

  const TvLazyHorizontalGrid({
    super.key,
    required this.state,
    required this.itemCount,
    required this.itemBuilder,
    this.rowCount = 3,
    this.focusGroupKey = 'lazy.horizontalGrid',
    this.memoryKey = 'lazy.horizontalGrid',
    this.contentPadding = EdgeInsets.zero,
    this.mainAxisSpacing = 0,
    this.crossAxisSpacing = 0,
    this.childAspectRatio = 1,
    this.reverse = false,
    this.physics,
    this.cacheExtent,
    this.horizontalEdge = TvEdgeBehavior.leave,
    this.verticalEdge = TvEdgeBehavior.stop,
  });

  @override
  Widget build(BuildContext context) {
    assert(rowCount > 0);
    return TvFocusGroup(
      stableKey: focusGroupKey,
      memoryKey: memoryKey,
      horizontalEdge: horizontalEdge,
      verticalEdge: verticalEdge,
      onMaterializeItem: (index) =>
          state.scrollToItem(index ~/ rowCount, animate: false),
      child: GridView.builder(
        controller: state.controller,
        scrollDirection: Axis.horizontal,
        reverse: reverse,
        physics: physics,
        scrollCacheExtent: _scrollCacheExtent(cacheExtent),
        padding: contentPadding,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: rowCount,
          mainAxisSpacing: mainAxisSpacing,
          crossAxisSpacing: crossAxisSpacing,
          childAspectRatio: childAspectRatio,
        ),
        itemCount: itemCount,
        itemBuilder: (context, index) =>
            _wrapLazyItem(itemBuilder(context, index), index),
      ),
    );
  }
}
