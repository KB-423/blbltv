import 'package:flutter/widgets.dart';

import '../foundation/tv_foundation.dart';
import 'tv_material_surface.dart';
import 'tv_material_theme.dart';

abstract final class TvListItemDefaults {
  static TvMaterialInteractiveStyle style(TvMaterialThemeData theme) {
    final base = TvSurfaceDefaults.colors(theme);
    return TvMaterialInteractiveStyle(
      containerColor: const Color(0x00000000),
      contentColor: base.contentColor,
      focusedContainerColor: base.focusedContainerColor,
      focusedContentColor: base.focusedContentColor,
      pressedContainerColor: base.pressedContainerColor,
      pressedContentColor: base.pressedContentColor,
      disabledContainerColor: const Color(0x00000000),
      disabledContentColor: base.disabledContentColor,
      selectedContainerColor: base.selectedContainerColor,
      selectedContentColor: base.selectedContentColor,
      border: BorderSide.none,
      focusedBorder: base.focusedBorder,
      selectedBorder: base.selectedBorder,
      shape: theme.shapes.medium,
      focusScale: theme.focusScale,
      pressedScale: theme.pressedScale,
      glowBlur: theme.focusGlowBlur,
      glowAlpha: theme.focusGlowAlpha,
      duration: theme.animationDuration,
      curve: theme.animationCurve,
    );
  }
}

class TvListItem extends StatelessWidget {
  final String stableKey;
  final Widget? leading;
  final Widget headline;
  final Widget? supportingText;
  final Widget? trailing;
  final bool dense;
  final bool enabled;
  final bool autofocus;
  final VoidCallback? onClick;
  final VoidCallback? onLongClick;
  final String? semanticLabel;

  const TvListItem({
    super.key,
    required this.stableKey,
    this.leading,
    required this.headline,
    this.supportingText,
    this.trailing,
    this.dense = false,
    this.enabled = true,
    this.autofocus = false,
    this.onClick,
    this.onLongClick,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final theme = TvMaterialTheme.of(context);
    return TvMaterialInteractiveSurface(
      stableKey: stableKey,
      enabled: enabled,
      autofocus: autofocus,
      onClick: onClick,
      onLongClick: onLongClick,
      semanticLabel: semanticLabel,
      padding: EdgeInsets.symmetric(
        horizontal: dense ? 12 : 16,
        vertical: dense ? 8 : 12,
      ),
      style: TvListItemDefaults.style(theme),
      child: _TvListItemContent(
        dense: dense,
        leading: leading,
        headline: headline,
        supportingText: supportingText,
        trailing: trailing,
      ),
    );
  }
}

class _TvListItemContent extends StatelessWidget {
  const _TvListItemContent({
    required this.dense,
    required this.headline,
    this.leading,
    this.supportingText,
    this.trailing,
  });

  final bool dense;
  final Widget? leading;
  final Widget headline;
  final Widget? supportingText;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = TvMaterialTheme.of(context);
    final contentColor = TvInteractiveContent.color(
      context,
      idle: theme.colorScheme.onSurface,
      focused: theme.colorScheme.onPrimary,
      selected: theme.colorScheme.onSurface,
    );
    final supportingColor = TvInteractiveContent.color(
      context,
      idle: theme.colorScheme.onSurfaceVariant,
      focused: theme.colorScheme.onPrimary,
      selected: theme.colorScheme.onSurfaceVariant,
    );
    return TvRow(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (leading != null) ...[leading!, TvSpacer.horizontal(dense ? 8 : 12)],
        Expanded(
          child: TvColumn(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DefaultTextStyle.merge(
                style: dense
                    ? theme.typography.bodyMedium
                    : theme.typography.bodyLarge,
                child: DefaultTextStyle.merge(
                  style: TextStyle(color: contentColor),
                  child: headline,
                ),
              ),
              if (supportingText != null) ...[
                TvSpacer.vertical(dense ? 2 : 4),
                DefaultTextStyle.merge(
                  style: theme.typography.bodyMedium.copyWith(
                    color: supportingColor,
                  ),
                  child: supportingText!,
                ),
              ],
            ],
          ),
        ),
        if (trailing != null) ...[
          TvSpacer.horizontal(dense ? 8 : 12),
          trailing!,
        ],
      ],
    );
  }
}

class TvDenseListItem extends StatelessWidget {
  final String stableKey;
  final Widget? leading;
  final Widget headline;
  final Widget? supportingText;
  final Widget? trailing;
  final VoidCallback? onClick;

  const TvDenseListItem({
    super.key,
    required this.stableKey,
    this.leading,
    required this.headline,
    this.supportingText,
    this.trailing,
    this.onClick,
  });

  @override
  Widget build(BuildContext context) {
    return TvListItem(
      stableKey: stableKey,
      leading: leading,
      headline: headline,
      supportingText: supportingText,
      trailing: trailing,
      dense: true,
      onClick: onClick,
    );
  }
}
