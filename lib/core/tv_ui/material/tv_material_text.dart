import 'package:flutter/widgets.dart';

import 'tv_material_theme.dart';

enum TvTextRole { display, headline, title, body, label }

class TvText extends StatelessWidget {
  final String data;
  final TvTextRole role;
  final TextStyle? style;
  final Color? color;
  final int? maxLines;
  final TextOverflow overflow;
  final TextAlign textAlign;

  const TvText(
    this.data, {
    super.key,
    this.role = TvTextRole.body,
    this.style,
    this.color,
    this.maxLines,
    this.overflow = TextOverflow.clip,
    this.textAlign = TextAlign.start,
  });

  @override
  Widget build(BuildContext context) {
    final theme = TvMaterialTheme.of(context);
    final roleStyle = switch (role) {
      TvTextRole.display => theme.typography.displayLarge,
      TvTextRole.headline => theme.typography.headlineSmall,
      TvTextRole.title => theme.typography.titleLarge,
      TvTextRole.body => theme.typography.bodyMedium,
      TvTextRole.label => theme.typography.labelLarge,
    };
    return Text(
      data,
      style: roleStyle
          .merge(style)
          .copyWith(color: color ?? theme.colorScheme.onSurface),
      maxLines: maxLines,
      overflow: overflow,
      textAlign: textAlign,
    );
  }
}
