import 'package:flutter/widgets.dart';

/// Records the last focused descendant of a content region.
///
/// The boundary itself is never traversal-focusable. Pages register
/// [restore] with the top bar focus service so Down can return to the exact
/// control that previously owned focus.
class TvFocusMemoryController {
  TvFocusMemoryController({String debugLabel = 'ContentFocusMemory'})
    : boundary = FocusNode(
        debugLabel: debugLabel,
        canRequestFocus: false,
        skipTraversal: true,
      ) {
    FocusManager.instance.addListener(_capturePrimaryFocus);
  }

  final FocusNode boundary;
  FocusNode? _lastFocused;

  FocusNode? get lastFocusedNode => _lastFocused;

  void _capturePrimaryFocus() {
    final primary = FocusManager.instance.primaryFocus;
    if (primary == null || identical(primary, boundary)) return;
    var cursor = primary.parent;
    while (cursor != null) {
      if (identical(cursor, boundary)) {
        _lastFocused = primary;
        return;
      }
      cursor = cursor.parent;
    }
  }

  /// Requests the remembered node and reports whether focus was accepted.
  bool restore() {
    final node = _lastFocused;
    if (node == null ||
        node.context?.mounted != true ||
        !node.canRequestFocus) {
      return false;
    }
    node.requestFocus();
    return node.hasFocus;
  }

  void dispose() {
    FocusManager.instance.removeListener(_capturePrimaryFocus);
    boundary.dispose();
  }
}

/// Non-focusable boundary used to remember the last content focus within it.
class TvFocusMemoryBoundary extends StatefulWidget {
  const TvFocusMemoryBoundary({
    super.key,
    required this.child,
    this.controller,
    this.debugLabel = 'ContentFocusMemory',
  });

  final Widget child;
  final TvFocusMemoryController? controller;
  final String debugLabel;

  @override
  State<TvFocusMemoryBoundary> createState() => _TvFocusMemoryBoundaryState();
}

class _TvFocusMemoryBoundaryState extends State<TvFocusMemoryBoundary> {
  late final TvFocusMemoryController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller =
        widget.controller ??
        TvFocusMemoryController(debugLabel: widget.debugLabel);
  }

  @override
  void dispose() {
    if (_ownsController) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: _controller.boundary,
      canRequestFocus: false,
      skipTraversal: true,
      child: widget.child,
    );
  }
}
