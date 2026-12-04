import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../tv_focus/tv_focus.dart';
import '../foundation/tv_foundation.dart';

class TvCarouselState extends ChangeNotifier {
  TvCarouselState({int initialPage = 0, double viewportFraction = 1})
    : _currentPage = initialPage,
      controller = PageController(
        initialPage: initialPage,
        viewportFraction: viewportFraction,
      );

  final PageController controller;
  int _currentPage;
  bool _disposed = false;

  int get currentPage => _currentPage;
  double get pageOffset => controller.hasClients ? controller.page ?? 0 : 0;
  bool get isScrollInProgress =>
      controller.hasClients && controller.position.isScrollingNotifier.value;

  void updateCurrentPage(int page, {int? itemCount}) {
    final clamped = itemCount == null || itemCount <= 0
        ? page
        : page.clamp(0, itemCount - 1);
    if (_disposed || clamped == _currentPage) return;
    _currentPage = clamped;
    notifyListeners();
  }

  Future<void> animateToPage(
    int page, {
    int? itemCount,
    Duration duration = const Duration(milliseconds: 280),
    Curve curve = Curves.easeOutCubic,
  }) async {
    if (_disposed || !controller.hasClients) return;
    final target = itemCount == null || itemCount <= 0
        ? page
        : page.clamp(0, itemCount - 1);
    await controller.animateToPage(target, duration: duration, curve: curve);
  }

  @override
  void dispose() {
    _disposed = true;
    controller.dispose();
    super.dispose();
  }
}

class TvCarousel extends StatefulWidget {
  final TvCarouselState state;
  final int itemCount;
  final TvLazyItemBuilder itemBuilder;
  final Duration autoScrollDuration;
  final double height;
  final String focusGroupKey;
  final String memoryKey;
  final ValueChanged<int>? onPageChanged;

  const TvCarousel({
    super.key,
    required this.state,
    required this.itemCount,
    required this.itemBuilder,
    this.autoScrollDuration = Duration.zero,
    this.height = 260,
    this.focusGroupKey = 'carousel',
    this.memoryKey = 'carousel',
    this.onPageChanged,
  });

  @override
  State<TvCarousel> createState() => _TvCarouselState();
}

class _TvCarouselState extends State<TvCarousel> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _clampPage();
    _restartTimer();
  }

  @override
  void didUpdateWidget(TvCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.itemCount != widget.itemCount ||
        oldWidget.autoScrollDuration != widget.autoScrollDuration) {
      _clampPage();
      _restartTimer();
    }
  }

  void _clampPage() {
    if (widget.itemCount > 0 && widget.state.currentPage >= widget.itemCount) {
      widget.state.updateCurrentPage(
        widget.itemCount - 1,
        itemCount: widget.itemCount,
      );
    }
  }

  void _restartTimer() {
    _timer?.cancel();
    if (widget.autoScrollDuration <= Duration.zero || widget.itemCount <= 1) {
      return;
    }
    _timer = Timer.periodic(widget.autoScrollDuration, (_) {
      if (!mounted) return;
      final next = (widget.state.currentPage + 1) % widget.itemCount;
      widget.state.updateCurrentPage(next, itemCount: widget.itemCount);
      widget.state.animateToPage(next, itemCount: widget.itemCount);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: widget.height,
      child: Listener(
        onPointerDown: (_) => _timer?.cancel(),
        onPointerUp: (_) => _restartTimer(),
        onPointerCancel: (_) => _restartTimer(),
        child: TvFocusGroup(
          stableKey: widget.focusGroupKey,
          memoryKey: widget.memoryKey,
          horizontalEdge: TvEdgeBehavior.stop,
          verticalEdge: TvEdgeBehavior.stop,
          child: PageView.builder(
            controller: widget.state.controller,
            itemCount: widget.itemCount,
            onPageChanged: (page) {
              widget.state.updateCurrentPage(page, itemCount: widget.itemCount);
              widget.onPageChanged?.call(page);
              _restartTimer();
            },
            itemBuilder: widget.itemBuilder,
          ),
        ),
      ),
    );
  }
}
