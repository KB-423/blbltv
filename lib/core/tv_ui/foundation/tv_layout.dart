import 'package:flutter/widgets.dart';

import '../../tv_focus/tv_focus.dart';
import 'tv_modifier.dart';

class TvBox extends StatelessWidget {
  final TvModifier? modifier;
  final AlignmentGeometry alignment;
  final Widget? child;

  const TvBox({
    super.key,
    this.modifier,
    this.alignment = Alignment.topLeft,
    this.child,
  });

  @override
  Widget build(BuildContext context) {
    final box = Align(alignment: alignment, child: child);
    return modifier?.apply(box) ?? box;
  }
}

class TvRow extends StatelessWidget {
  final TvModifier? modifier;
  final MainAxisAlignment mainAxisAlignment;
  final MainAxisSize mainAxisSize;
  final CrossAxisAlignment crossAxisAlignment;
  final VerticalDirection verticalDirection;
  final TextDirection? textDirection;
  final List<Widget> children;

  const TvRow({
    super.key,
    this.modifier,
    this.mainAxisAlignment = MainAxisAlignment.start,
    this.mainAxisSize = MainAxisSize.max,
    this.crossAxisAlignment = CrossAxisAlignment.center,
    this.verticalDirection = VerticalDirection.down,
    this.textDirection,
    this.children = const [],
  });

  @override
  Widget build(BuildContext context) {
    final row = Row(
      mainAxisAlignment: mainAxisAlignment,
      mainAxisSize: mainAxisSize,
      crossAxisAlignment: crossAxisAlignment,
      verticalDirection: verticalDirection,
      textDirection: textDirection,
      children: children,
    );
    return modifier?.apply(row) ?? row;
  }
}

class TvColumn extends StatelessWidget {
  final TvModifier? modifier;
  final MainAxisAlignment mainAxisAlignment;
  final MainAxisSize mainAxisSize;
  final CrossAxisAlignment crossAxisAlignment;
  final VerticalDirection verticalDirection;
  final TextDirection? textDirection;
  final List<Widget> children;

  const TvColumn({
    super.key,
    this.modifier,
    this.mainAxisAlignment = MainAxisAlignment.start,
    this.mainAxisSize = MainAxisSize.max,
    this.crossAxisAlignment = CrossAxisAlignment.center,
    this.verticalDirection = VerticalDirection.down,
    this.textDirection,
    this.children = const [],
  });

  @override
  Widget build(BuildContext context) {
    final column = Column(
      mainAxisAlignment: mainAxisAlignment,
      mainAxisSize: mainAxisSize,
      crossAxisAlignment: crossAxisAlignment,
      verticalDirection: verticalDirection,
      textDirection: textDirection,
      children: children,
    );
    return modifier?.apply(column) ?? column;
  }
}

class TvSpacer extends StatelessWidget {
  final double? width;
  final double? height;

  const TvSpacer({super.key, this.width, this.height});

  const TvSpacer.horizontal(double size, {super.key})
    : width = size,
      height = null;

  const TvSpacer.vertical(double size, {super.key})
    : width = null,
      height = size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(width: width, height: height);
  }
}

/// 标准双栏 TV 分屏布局（左侧固定宽度或按比例 flex，右侧自适应填充），
/// 并提供跨栏焦点组交接辅助方法 [handoffToGroup]。
class TvSplitFocusLayout extends StatelessWidget {
  final Widget left;
  final Widget right;
  final double? leftWidth;
  final int leftFlex;
  final int rightFlex;
  final double gap;
  final CrossAxisAlignment crossAxisAlignment;

  const TvSplitFocusLayout({
    super.key,
    required this.left,
    required this.right,
    this.leftWidth,
    this.leftFlex = 1,
    this.rightFlex = 1,
    this.gap = 24.0,
    this.crossAxisAlignment = CrossAxisAlignment.stretch,
  });

  /// 跨栏交接焦点到目标焦点组；若目标组暂不可落焦，可执行 [fallback]。
  static bool handoffToGroup(
    String groupKey, {
    required TraversalDirection direction,
    VoidCallback? fallback,
  }) {
    if (TvFocusRuntime.current?.focusGroupByKey(
          groupKey,
          direction: direction,
        ) ==
        true) {
      return true;
    }
    if (fallback != null) {
      fallback();
      return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final width = leftWidth;
    return Row(
      crossAxisAlignment: crossAxisAlignment,
      children: [
        if (width != null)
          SizedBox(width: width, child: left)
        else
          Expanded(flex: leftFlex, child: left),
        if (gap > 0) SizedBox(width: gap),
        Expanded(
          flex: width != null ? 1 : rightFlex,
          child: right,
        ),
      ],
    );
  }
}
