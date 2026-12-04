import 'package:flutter/widgets.dart';

/// Flutter 版不可变 Modifier 组合器。
@immutable
class TvModifier {
  final Widget Function(Widget child) _builder;

  const TvModifier._(this._builder);

  const TvModifier.identity() : _builder = _identity;

  static Widget _identity(Widget child) => child;

  factory TvModifier.padding(EdgeInsets padding) {
    return TvModifier._((child) => Padding(padding: padding, child: child));
  }

  factory TvModifier.size({double? width, double? height}) {
    return TvModifier._(
      (child) => SizedBox(width: width, height: height, child: child),
    );
  }

  factory TvModifier.width(double width) {
    return TvModifier.size(width: width);
  }

  factory TvModifier.height(double height) {
    return TvModifier.size(height: height);
  }

  factory TvModifier.fillMaxSize() {
    return TvModifier._((child) => SizedBox.expand(child: child));
  }

  factory TvModifier.fillMaxWidth() {
    return TvModifier._(
      (child) => SizedBox(width: double.infinity, child: child),
    );
  }

  factory TvModifier.fillMaxHeight() {
    return TvModifier._(
      (child) => SizedBox(height: double.infinity, child: child),
    );
  }

  factory TvModifier.aspectRatio(double ratio) {
    assert(ratio > 0);
    return TvModifier._(
      (child) => AspectRatio(aspectRatio: ratio, child: child),
    );
  }

  factory TvModifier.background(Color color) {
    return TvModifier._(
      (child) => DecoratedBox(
        decoration: BoxDecoration(color: color),
        child: child,
      ),
    );
  }

  factory TvModifier.gradient(Gradient gradient) {
    return TvModifier._(
      (child) => DecoratedBox(
        decoration: BoxDecoration(gradient: gradient),
        child: child,
      ),
    );
  }

  factory TvModifier.border({
    required Color color,
    double width = 1,
    BorderRadius borderRadius = BorderRadius.zero,
  }) {
    return TvModifier._(
      (child) => DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: color, width: width),
          borderRadius: borderRadius,
        ),
        child: child,
      ),
    );
  }

  factory TvModifier.clip({
    BorderRadius borderRadius = BorderRadius.zero,
    Clip clipBehavior = Clip.antiAlias,
  }) {
    return TvModifier._(
      (child) => ClipRRect(
        borderRadius: borderRadius,
        clipBehavior: clipBehavior,
        child: child,
      ),
    );
  }

  factory TvModifier.offset(Offset offset) {
    return TvModifier._(
      (child) => Transform.translate(offset: offset, child: child),
    );
  }

  factory TvModifier.opacity(double opacity) {
    return TvModifier._(
      (child) => Opacity(opacity: opacity.clamp(0.0, 1.0), child: child),
    );
  }

  TvModifier then(TvModifier next) {
    return TvModifier._((child) => _builder(next.apply(child)));
  }

  Widget apply(Widget child) => _builder(child);
}
