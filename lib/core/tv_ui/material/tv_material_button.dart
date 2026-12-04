import 'package:flutter/widgets.dart';

import '../../tv_focus/tv_focus.dart';
import '../foundation/tv_foundation.dart';
import 'tv_material_surface.dart';
import 'tv_material_theme.dart';

enum TvButtonVariant { filled, outlined, text, wide }

abstract final class TvButtonDefaults {
  static TvMaterialInteractiveStyle style(
    TvMaterialThemeData theme,
    TvButtonVariant variant,
  ) {
    final scheme = theme.colorScheme;
    final base = TvSurfaceDefaults.colors(theme);
    switch (variant) {
      case TvButtonVariant.filled:
        return TvMaterialInteractiveStyle(
          containerColor: scheme.primary,
          contentColor: scheme.onPrimary,
          focusedContainerColor: scheme.surfaceVariant,
          focusedContentColor: scheme.onPrimary,
          pressedContainerColor: Color.alphaBlend(
            scheme.primary.withValues(alpha: 0.78),
            scheme.surface,
          ),
          pressedContentColor: scheme.onPrimary,
          disabledContainerColor: scheme.disabledContainer,
          disabledContentColor: scheme.disabledContent,
          selectedContainerColor: scheme.primary,
          selectedContentColor: scheme.onPrimary,
          border: BorderSide(color: const Color(0x00000000), width: 1.3),
          focusedBorder: BorderSide(color: scheme.focus, width: 1.3),
          selectedBorder: BorderSide(
            color: const Color(0x00000000),
            width: 1.3,
          ),
          shape: theme.shapes.pill,
          focusScale: theme.focusScale,
          pressedScale: theme.pressedScale,
          glowBlur: theme.focusGlowBlur,
          glowAlpha: theme.focusGlowAlpha,
          duration: theme.animationDuration,
          curve: theme.animationCurve,
        );
      case TvButtonVariant.outlined:
        return TvMaterialInteractiveStyle(
          containerColor: const Color(0x00000000),
          contentColor: scheme.onSurface,
          focusedContainerColor: scheme.surfaceVariant,
          focusedContentColor: scheme.onPrimary,
          pressedContainerColor: scheme.surfaceVariant,
          pressedContentColor: scheme.onPrimary,
          disabledContainerColor: scheme.disabledContainer,
          disabledContentColor: scheme.disabledContent,
          selectedContainerColor: scheme.surfaceVariant,
          selectedContentColor: scheme.onSurface,
          border: BorderSide(color: scheme.outline, width: 1.3),
          focusedBorder: BorderSide(color: scheme.focus, width: 1.3),
          selectedBorder: BorderSide(
            color: scheme.primary.withValues(alpha: 0.64),
            width: 1.3,
          ),
          shape: theme.shapes.pill,
          focusScale: theme.focusScale,
          pressedScale: theme.pressedScale,
          glowBlur: theme.focusGlowBlur,
          glowAlpha: theme.focusGlowAlpha,
          duration: theme.animationDuration,
          curve: theme.animationCurve,
        );
      case TvButtonVariant.text:
        return TvMaterialInteractiveStyle(
          containerColor: const Color(0x00000000),
          contentColor: scheme.onSurface,
          focusedContainerColor: scheme.surfaceVariant,
          focusedContentColor: scheme.onPrimary,
          pressedContainerColor: scheme.surfaceVariant,
          pressedContentColor: scheme.onPrimary,
          disabledContainerColor: const Color(0x00000000),
          disabledContentColor: scheme.disabledContent,
          selectedContainerColor: Color.alphaBlend(
            scheme.primary.withValues(alpha: 0.08),
            scheme.surface.withValues(alpha: 0.64),
          ),
          selectedContentColor: scheme.onSurface,
          border: BorderSide(color: const Color(0x00000000), width: 1.2),
          focusedBorder: BorderSide(color: scheme.focus, width: 1.2),
          selectedBorder: BorderSide(
            color: scheme.primary.withValues(alpha: 0.48),
            width: 1.2,
          ),
          shape: theme.shapes.pill,
          focusScale: theme.focusScale,
          pressedScale: theme.pressedScale,
          glowBlur: theme.focusGlowBlur,
          glowAlpha: theme.focusGlowAlpha,
          duration: theme.animationDuration,
          curve: theme.animationCurve,
        );
      case TvButtonVariant.wide:
        return TvMaterialInteractiveStyle(
          containerColor: base.containerColor,
          contentColor: base.contentColor,
          focusedContainerColor: base.focusedContainerColor,
          focusedContentColor: base.focusedContentColor,
          pressedContainerColor: base.pressedContainerColor,
          pressedContentColor: base.pressedContentColor,
          disabledContainerColor: base.disabledContainerColor,
          disabledContentColor: base.disabledContentColor,
          selectedContainerColor: base.selectedContainerColor,
          selectedContentColor: base.selectedContentColor,
          border: BorderSide(
            color: const Color(0x00000000),
            width: base.focusedBorder.width,
          ),
          focusedBorder: BorderSide(
            color: base.focusedBorder.color,
            width: base.focusedBorder.width,
          ),
          selectedBorder: BorderSide(
            color: const Color(0x00000000),
            width: base.focusedBorder.width,
          ),
          shape: theme.shapes.pill,
          focusScale: base.focusScale,
          pressedScale: base.pressedScale,
          glowBlur: base.glowBlur,
          glowAlpha: base.glowAlpha,
          duration: base.duration,
          curve: base.curve,
        );
    }
  }
}

class TvButton extends StatelessWidget {
  final TvFocusId? id;
  final String stableKey;
  final TvButtonVariant variant;
  final FocusNode? focusNode;
  final TvFocusRequester? requester;
  final bool enabled;
  final bool autofocus;
  final bool selected;
  final bool isEntry;
  final double? focusOrder;
  final VoidCallback? onClick;
  final VoidCallback? onLongClick;
  final ValueChanged<bool>? onFocusChange;
  final TvDirectionCallback? onDirection;
  final Map<TraversalDirection, TvFocusRedirect> focusProperties;
  final String? semanticLabel;
  final EdgeInsetsGeometry? padding;
  final Widget? leading;
  final Widget? trailing;
  final Widget child;

  const TvButton({
    super.key,
    this.id,
    required this.stableKey,
    this.variant = TvButtonVariant.filled,
    this.focusNode,
    this.requester,
    this.enabled = true,
    this.autofocus = false,
    this.selected = false,
    this.isEntry = false,
    this.focusOrder,
    this.onClick,
    this.onLongClick,
    this.onFocusChange,
    this.onDirection,
    this.focusProperties = const {},
    this.semanticLabel,
    this.padding,
    this.leading,
    this.trailing,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final theme = TvMaterialTheme.of(context);
    final style = TvButtonDefaults.style(theme, variant);
    final content = TvRow(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (leading != null) ...[leading!, const TvSpacer.horizontal(8)],
        DefaultTextStyle.merge(
          style: theme.typography.labelLarge,
          child: child,
        ),
        if (trailing != null) ...[const TvSpacer.horizontal(8), trailing!],
      ],
    );
    return TvMaterialInteractiveSurface(
      id: id,
      stableKey: stableKey,
      focusNode: focusNode,
      requester: requester,
      enabled: enabled,
      autofocus: autofocus,
      selected: selected,
      isEntry: isEntry,
      focusOrder: focusOrder,
      onClick: onClick,
      onLongClick: onLongClick,
      onFocusChange: onFocusChange,
      onDirection: onDirection,
      focusProperties: focusProperties,
      semanticLabel: semanticLabel,
      padding:
          padding ??
          EdgeInsets.symmetric(
            horizontal: variant == TvButtonVariant.wide ? 22 : 16,
            vertical: 10,
          ),
      style: style,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 24, minWidth: 24),
        child: content,
      ),
    );
  }
}

class TvOutlinedButton extends StatelessWidget {
  final String stableKey;
  final FocusNode? focusNode;
  final bool enabled;
  final bool autofocus;
  final VoidCallback? onClick;
  final VoidCallback? onLongClick;
  final String? semanticLabel;
  final Widget child;

  const TvOutlinedButton({
    super.key,
    required this.stableKey,
    this.focusNode,
    this.enabled = true,
    this.autofocus = false,
    this.onClick,
    this.onLongClick,
    this.semanticLabel,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return TvButton(
      stableKey: stableKey,
      variant: TvButtonVariant.outlined,
      focusNode: focusNode,
      enabled: enabled,
      autofocus: autofocus,
      onClick: onClick,
      onLongClick: onLongClick,
      semanticLabel: semanticLabel,
      child: child,
    );
  }
}

class TvTextButton extends StatelessWidget {
  final String stableKey;
  final bool enabled;
  final bool autofocus;
  final VoidCallback? onClick;
  final String? semanticLabel;
  final Widget child;

  const TvTextButton({
    super.key,
    required this.stableKey,
    this.enabled = true,
    this.autofocus = false,
    this.onClick,
    this.semanticLabel,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return TvButton(
      stableKey: stableKey,
      variant: TvButtonVariant.text,
      enabled: enabled,
      autofocus: autofocus,
      onClick: onClick,
      semanticLabel: semanticLabel,
      child: child,
    );
  }
}

class TvWideButton extends StatelessWidget {
  final String stableKey;
  final bool enabled;
  final bool autofocus;
  final VoidCallback? onClick;
  final VoidCallback? onLongClick;
  final Widget child;

  const TvWideButton({
    super.key,
    required this.stableKey,
    this.enabled = true,
    this.autofocus = false,
    this.onClick,
    this.onLongClick,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return TvButton(
      stableKey: stableKey,
      variant: TvButtonVariant.wide,
      enabled: enabled,
      autofocus: autofocus,
      onClick: onClick,
      onLongClick: onLongClick,
      child: child,
    );
  }
}

class TvIconButton extends StatelessWidget {
  final String stableKey;
  final Widget icon;
  final double? iconSize;
  final FocusNode? focusNode;
  final bool outlined;
  final bool enabled;
  final bool autofocus;
  final double? focusOrder;
  final VoidCallback? onClick;
  final VoidCallback? onLongClick;
  final String? semanticLabel;

  const TvIconButton({
    super.key,
    required this.stableKey,
    required this.icon,
    this.iconSize,
    this.focusNode,
    this.outlined = false,
    this.enabled = true,
    this.autofocus = false,
    this.focusOrder,
    this.onClick,
    this.onLongClick,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    return TvButton(
      stableKey: stableKey,
      variant: outlined ? TvButtonVariant.outlined : TvButtonVariant.filled,
      focusNode: focusNode,
      enabled: enabled,
      autofocus: autofocus,
      focusOrder: focusOrder,
      onClick: onClick,
      onLongClick: onLongClick,
      semanticLabel: semanticLabel,
      padding: const EdgeInsets.all(10),
      child: SizedBox.square(
        dimension: iconSize ?? 24,
        child: Center(child: icon),
      ),
    );
  }
}
