import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';

import '../../tv_focus/tv_focus.dart';
import 'tv_lazy.dart';

class TvPagerState extends ChangeNotifier {
  TvPagerState({int initialPage = 0})
    : _currentPage = initialPage,
      controller = PageController(initialPage: initialPage);

  final PageController controller;
  int _currentPage;
  bool _disposed = false;

  int get currentPage => _currentPage;
  double get pageOffset => controller.hasClients ? controller.page ?? 0 : 0;
  bool get isScrollInProgress =>
      controller.hasClients && controller.position.isScrollingNotifier.value;

  void updateCurrentPage(int page) {
    if (_disposed || page == _currentPage) return;
    _currentPage = page;
    notifyListeners();
  }

  Future<void> animateToPage(
    int page, {
    Duration duration = const Duration(milliseconds: 260),
    Curve curve = Curves.easeOutCubic,
  }) async {
    if (_disposed || !controller.hasClients || page < 0) return;
    await controller.animateToPage(page, duration: duration, curve: curve);
  }

  Future<void> next() => animateToPage(_currentPage + 1);

  Future<void> previous() => animateToPage(_currentPage - 1);

  @override
  void dispose() {
    _disposed = true;
    controller.dispose();
    super.dispose();
  }
}

class TvPager extends StatelessWidget {
  final TvPagerState state;
  final int itemCount;
  final TvLazyItemBuilder itemBuilder;
  final Axis scrollDirection;
  final bool reverse;
  final String focusGroupKey;
  final String memoryKey;
  final ValueChanged<int>? onPageChanged;
  final ScrollPhysics? physics;

  const TvPager({
    super.key,
    required this.state,
    required this.itemCount,
    required this.itemBuilder,
    this.scrollDirection = Axis.horizontal,
    this.reverse = false,
    this.focusGroupKey = 'pager',
    this.memoryKey = 'pager',
    this.onPageChanged,
    this.physics,
  });

  @override
  Widget build(BuildContext context) {
    return TvFocusGroup(
      stableKey: focusGroupKey,
      memoryKey: memoryKey,
      horizontalEdge: TvEdgeBehavior.stop,
      verticalEdge: TvEdgeBehavior.stop,
      child: Focus(
        skipTraversal: true,
        canRequestFocus: false,
        onKeyEvent: (_, event) {
          if (event is! KeyDownEvent) return KeyEventResult.ignored;
          final forward = scrollDirection == Axis.horizontal
              ? event.logicalKey == LogicalKeyboardKey.arrowRight
              : event.logicalKey == LogicalKeyboardKey.arrowDown;
          final backward = scrollDirection == Axis.horizontal
              ? event.logicalKey == LogicalKeyboardKey.arrowLeft
              : event.logicalKey == LogicalKeyboardKey.arrowUp;
          if (!forward && !backward) return KeyEventResult.ignored;
          if (forward && state.currentPage < itemCount - 1) {
            state.animateToPage(state.currentPage + 1);
          } else if (backward && state.currentPage > 0) {
            state.animateToPage(state.currentPage - 1);
          }
          return KeyEventResult.handled;
        },
        child: PageView.builder(
          controller: state.controller,
          scrollDirection: scrollDirection,
          reverse: reverse,
          physics: physics,
          itemCount: itemCount,
          onPageChanged: (page) {
            state.updateCurrentPage(page);
            onPageChanged?.call(page);
          },
          itemBuilder: itemBuilder,
        ),
      ),
    );
  }
}

class TvHorizontalPager extends StatelessWidget {
  final TvPagerState state;
  final int itemCount;
  final TvLazyItemBuilder itemBuilder;
  final String focusGroupKey;
  final String memoryKey;
  final ValueChanged<int>? onPageChanged;
  final ScrollPhysics? physics;

  const TvHorizontalPager({
    super.key,
    required this.state,
    required this.itemCount,
    required this.itemBuilder,
    this.focusGroupKey = 'pager.horizontal',
    this.memoryKey = 'pager.horizontal',
    this.onPageChanged,
    this.physics,
  });

  @override
  Widget build(BuildContext context) {
    return TvPager(
      state: state,
      itemCount: itemCount,
      itemBuilder: itemBuilder,
      scrollDirection: Axis.horizontal,
      focusGroupKey: focusGroupKey,
      memoryKey: memoryKey,
      onPageChanged: onPageChanged,
      physics: physics,
    );
  }
}

class TvVerticalPager extends StatelessWidget {
  final TvPagerState state;
  final int itemCount;
  final TvLazyItemBuilder itemBuilder;
  final String focusGroupKey;
  final String memoryKey;
  final ValueChanged<int>? onPageChanged;
  final ScrollPhysics? physics;

  const TvVerticalPager({
    super.key,
    required this.state,
    required this.itemCount,
    required this.itemBuilder,
    this.focusGroupKey = 'pager.vertical',
    this.memoryKey = 'pager.vertical',
    this.onPageChanged,
    this.physics,
  });

  @override
  Widget build(BuildContext context) {
    return TvPager(
      state: state,
      itemCount: itemCount,
      itemBuilder: itemBuilder,
      scrollDirection: Axis.vertical,
      focusGroupKey: focusGroupKey,
      memoryKey: memoryKey,
      onPageChanged: onPageChanged,
      physics: physics,
    );
  }
}
