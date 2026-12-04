import 'package:flutter/widgets.dart';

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
