import 'package:flutter/widgets.dart';

import '../../theme/tv_design_system.dart';

/// 焦点外扩裁切矩形。
///
/// 供横向/纵向懒加载容器在不遮挡边缘焦点描边、阴影和微缩放（overscan）的前提下，
/// 精确裁切已滚动离开可视区域的兄弟项。
class TvOverscanRectClipper extends CustomClipper<Rect> {
  final double horizontalOverscan;
  final double topOverscan;
  final double bottomOverscan;

  const TvOverscanRectClipper({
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
  bool shouldReclip(TvOverscanRectClipper oldClipper) {
    return oldClipper.horizontalOverscan != horizontalOverscan ||
        oldClipper.topOverscan != topOverscan ||
        oldClipper.bottomOverscan != bottomOverscan;
  }
}

/// 统一 TV 焦点外扩裁切容器。
///
/// 缺省读取 [TvDesignSystem.focusOverscanHorizontal] 与
/// [TvDesignSystem.focusOverscanVertical] 语义化 Token。
class TvOverscanClip extends StatelessWidget {
  final double? horizontalOverscan;
  final double topOverscan;
  final double? bottomOverscan;
  final Clip clipBehavior;
  final Widget child;

  const TvOverscanClip({
    super.key,
    this.horizontalOverscan,
    this.topOverscan = 0.0,
    this.bottomOverscan,
    this.clipBehavior = Clip.hardEdge,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = TvDesignSystem.of(context);
    return ClipRect(
      clipBehavior: clipBehavior,
      clipper: TvOverscanRectClipper(
        horizontalOverscan:
            horizontalOverscan ?? tokens.focusOverscanHorizontal,
        topOverscan: topOverscan,
        bottomOverscan: bottomOverscan ?? tokens.focusOverscanVertical,
      ),
      child: child,
    );
  }
}
