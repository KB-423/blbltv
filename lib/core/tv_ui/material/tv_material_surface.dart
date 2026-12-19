import 'package:flutter/widgets.dart';

import '../../theme/tv_design_system.dart';
import '../../tv_focus/tv_focus.dart';
import 'tv_material_theme.dart';

typedef TvMaterialSurfaceBuilder = Widget Function(
  BuildContext context,
  bool isFocused,
  bool isPressed,
  Widget child,
);

@immutable
class TvMaterialInteractiveStyle {
  final Color containerColor;
  final Color contentColor;
  final Color focusedContainerColor;
  final Color focusedContentColor;
  final Color pressedContainerColor;
  final Color pressedContentColor;
  final Color disabledContainerColor;
  final Color disabledContentColor;
  final Color selectedContainerColor;
  final Color selectedContentColor;
  final BorderSide border;
  final BorderSide focusedBorder;
  final BorderSide selectedBorder;
  final BorderRadius shape;
  final double focusScale;
  final double pressedScale;
  final double glowBlur;
  final double glowAlpha;
  final Duration duration;
  final Curve curve;

  const TvMaterialInteractiveStyle({
    required this.containerColor,
    required this.contentColor,
    required this.focusedContainerColor,
    required this.focusedContentColor,
    required this.pressedContainerColor,
    required this.pressedContentColor,
    required this.disabledContainerColor,
    required this.disabledContentColor,
    required this.selectedContainerColor,
    required this.selectedContentColor,
    required this.border,
    required this.focusedBorder,
    required this.selectedBorder,
    required this.shape,
    required this.focusScale,
    required this.pressedScale,
    required this.glowBlur,
    required this.glowAlpha,
    required this.duration,
    required this.curve,
  });
}

abstract final class TvSurfaceDefaults {
  static TvMaterialInteractiveStyle colors(TvMaterialThemeData theme) {
    final scheme = theme.colorScheme;
    return TvMaterialInteractiveStyle(
      containerColor: const Color(0x00000000),
      contentColor: scheme.onSurface,
      focusedContainerColor: scheme.surfaceVariant,
      focusedContentColor: scheme.onPrimary,
      pressedContainerColor: scheme.surfaceVariant,
      pressedContentColor: scheme.onPrimary,
      disabledContainerColor: scheme.disabledContainer,
      disabledContentColor: scheme.disabledContent,
      selectedContainerColor: Color.alphaBlend(
        scheme.primary.withValues(alpha: 0.10),
        scheme.surface.withValues(alpha: 0.72),
      ),
      selectedContentColor: scheme.onSurface,
      border: BorderSide.none,
      focusedBorder: BorderSide(color: scheme.focus, width: 1.3),
      selectedBorder: BorderSide(
        color: scheme.primary.withValues(alpha: 0.62),
        width: 1.1,
      ),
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

class TvMaterialInteractiveSurface extends StatefulWidget {
  final TvFocusId? id;
  final String stableKey;
  final FocusNode? focusNode;
  final TvFocusRequester? requester;
  final bool enabled;
  final bool autofocus;
  final bool isEntry;
  final bool ensureVisibleOnFocus;
  final double? focusOrder;
  final bool? selected;
  final bool? checked;
  final VoidCallback? onClick;
  final VoidCallback? onLongClick;
  final ValueChanged<bool>? onFocusChange;
  final TvDirectionCallback? onDirection;
  final Map<TraversalDirection, TvFocusRedirect> focusProperties;
  final String? semanticLabel;
  final EdgeInsetsGeometry padding;
  final TvMaterialInteractiveStyle style;
  final TvMaterialSurfaceBuilder? builder;
  final Widget child;

  const TvMaterialInteractiveSurface({
    super.key,
    this.id,
    required this.stableKey,
    this.focusNode,
    this.requester,
    this.enabled = true,
    this.autofocus = false,
    this.isEntry = false,
    this.ensureVisibleOnFocus = true,
    this.focusOrder,
    this.selected,
    this.checked,
    this.onClick,
    this.onLongClick,
    this.onFocusChange,
    this.onDirection,
    this.focusProperties = const {},
    this.semanticLabel,
    this.padding = EdgeInsets.zero,
    required this.style,
    this.builder,
    required this.child,
  });

  @override
  State<TvMaterialInteractiveSurface> createState() =>
      _TvMaterialInteractiveSurfaceState();
}

class _TvMaterialInteractiveSurfaceState
    extends State<TvMaterialInteractiveSurface> {
  bool _focused = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final style = widget.style;
    final duration = resolveTvMotion(context, style.duration);
    final selected = widget.selected == true;
    final Color containerColor;
    final Color contentColor;
    final BorderSide border;

    if (!widget.enabled) {
      containerColor = style.disabledContainerColor;
      contentColor = style.disabledContentColor;
      border = BorderSide.none;
    } else if (_pressed) {
      containerColor = style.pressedContainerColor;
      contentColor = style.pressedContentColor;
      border = style.focusedBorder;
    } else if (_focused) {
      containerColor = style.focusedContainerColor;
      contentColor = style.focusedContentColor;
      border = style.focusedBorder;
    } else if (selected) {
      containerColor = style.selectedContainerColor;
      contentColor = style.selectedContentColor;
      border = style.selectedBorder;
    } else {
      containerColor = style.containerColor;
      contentColor = style.contentColor;
      border = style.border;
    }

    final scale = !widget.enabled
        ? 1.0
        : _pressed
        ? style.pressedScale
        : _focused
        ? style.focusScale
        : 1.0;

    Widget surface = AnimatedScale(
      scale: scale,
      duration: duration,
      curve: style.curve,
      child: AnimatedContainer(
        duration: duration,
        curve: style.curve,
        padding: widget.padding,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: containerColor,
          borderRadius: style.shape,
          border: Border.fromBorderSide(border),
          boxShadow: _focused && widget.enabled
              ? [
                  BoxShadow(
                    color: style.focusedBorder.color.withValues(
                      alpha: style.glowAlpha,
                    ),
                    blurRadius: style.glowBlur,
                    spreadRadius: 1,
                  ),
                ]
              : null,
        ),
        child: IconTheme.merge(
          data: IconThemeData(color: contentColor),
          child: DefaultTextStyle.merge(
            style: TextStyle(color: contentColor),
            child: TvMaterialInteraction(
              focused: _focused,
              pressed: _pressed,
              enabled: widget.enabled,
              selected: selected,
              child: widget.child,
            ),
          ),
        ),
      ),
    );

    surface = Semantics(
      container: true,
      focusable: widget.enabled,
      focused: _focused,
      enabled: widget.enabled,
      selected: widget.selected,
      checked: widget.checked,
      button: widget.onClick != null || widget.onLongClick != null,
      label: widget.semanticLabel,
      onTap: widget.enabled ? widget.onClick : null,
      onLongPress: widget.enabled ? widget.onLongClick : null,
      child: surface,
    );
    if (widget.builder != null) {
      surface = widget.builder!(context, _focused, _pressed, surface);
    }

    return TvFocusable(
      id: widget.id,
      stableKey: widget.stableKey,
      focusNode: widget.focusNode,
      requester: widget.requester,
      focusOrder: widget.focusOrder,
      enabled: widget.enabled,
      autofocus: widget.autofocus,
      isEntry: widget.isEntry,
      includeSemantics: false,
      enableEffects: false,
      scrollPolicy: widget.ensureVisibleOnFocus
          ? TvFocusScrollPolicy.ensureVisible
          : TvFocusScrollPolicy.none,
      onFocusChange: (focused) {
        if (_focused != focused) setState(() => _focused = focused);
        widget.onFocusChange?.call(focused);
      },
      onPressedChange: (pressed) {
        if (_pressed != pressed) setState(() => _pressed = pressed);
      },
      onSelect: widget.onClick,
      onLongSelect: widget.onLongClick,
      onDirection: widget.onDirection,
      focusProperties: widget.focusProperties,
      child: surface,
    );
  }
}

/// Exposes the resolved interaction state to descendants that need to adapt
/// their own text, thumbnails, or status indicators to the shared focus surface.
class TvMaterialInteraction extends InheritedWidget {
  const TvMaterialInteraction({
    super.key,
    required this.focused,
    required this.pressed,
    required this.enabled,
    required this.selected,
    required super.child,
  });

  final bool focused;
  final bool pressed;
  final bool enabled;
  final bool selected;

  static TvMaterialInteraction? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<TvMaterialInteraction>();
  }

  @override
  bool updateShouldNotify(TvMaterialInteraction oldWidget) {
    return focused != oldWidget.focused ||
        pressed != oldWidget.pressed ||
        enabled != oldWidget.enabled ||
        selected != oldWidget.selected;
  }
}

/// Resolves semantic content colors for arbitrary descendants of a shared
/// interactive surface, including those that previously used local colors.
abstract final class TvInteractiveContent {
  static bool isFocused(BuildContext context) {
    return TvMaterialInteraction.maybeOf(context)?.focused ?? false;
  }

  static bool isSelected(BuildContext context) {
    return TvMaterialInteraction.maybeOf(context)?.selected ?? false;
  }

  static Color color(
    BuildContext context, {
    required Color idle,
    required Color focused,
    Color? pressed,
    Color? selected,
  }) {
    final state = TvMaterialInteraction.maybeOf(context);
    if (state == null) return idle;
    if (state.pressed) return pressed ?? focused;
    if (state.focused) return focused;
    if (state.selected) return selected ?? idle;
    return idle;
  }
}

class TvSurface extends StatelessWidget {
  final String stableKey;
  final bool enabled;
  final bool autofocus;
  final VoidCallback? onClick;
  final VoidCallback? onLongClick;
  final String? semanticLabel;
  final EdgeInsetsGeometry padding;
  final TvMaterialInteractiveStyle? style;
  final Widget child;

  const TvSurface({
    super.key,
    this.stableKey = 'surface',
    this.enabled = true,
    this.autofocus = false,
    this.onClick,
    this.onLongClick,
    this.semanticLabel,
    this.padding = EdgeInsets.zero,
    this.style,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final theme = TvMaterialTheme.of(context);
    final resolvedStyle = style ?? TvSurfaceDefaults.colors(theme);
    if (onClick == null && onLongClick == null) {
      final duration = resolveTvMotion(context, resolvedStyle.duration);
      return AnimatedContainer(
        duration: duration,
        curve: resolvedStyle.curve,
        padding: padding,
        decoration: BoxDecoration(
          color: enabled
              ? resolvedStyle.containerColor
              : resolvedStyle.disabledContainerColor,
          borderRadius: resolvedStyle.shape,
          border: Border.fromBorderSide(resolvedStyle.border),
        ),
        child: DefaultTextStyle.merge(
          style: TextStyle(
            color: enabled
                ? resolvedStyle.contentColor
                : resolvedStyle.disabledContentColor,
          ),
          child: child,
        ),
      );
    }
    return TvMaterialInteractiveSurface(
      stableKey: stableKey,
      enabled: enabled,
      autofocus: autofocus,
      onClick: onClick,
      onLongClick: onLongClick,
      semanticLabel: semanticLabel,
      padding: padding,
      style: resolvedStyle,
      child: child,
    );
  }
}

class TvClickableSurface extends StatelessWidget {
  final String stableKey;
  final bool enabled;
  final bool autofocus;
  final VoidCallback? onClick;
  final VoidCallback? onLongClick;
  final ValueChanged<bool>? onFocusChange;
  final FocusNode? focusNode;
  final TvFocusRequester? requester;
  final String? semanticLabel;
  final TvMaterialInteractiveStyle? style;
  final Widget child;

  const TvClickableSurface({
    super.key,
    required this.stableKey,
    this.enabled = true,
    this.autofocus = false,
    this.onClick,
    this.onLongClick,
    this.onFocusChange,
    this.focusNode,
    this.requester,
    this.semanticLabel,
    this.style,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return TvMaterialInteractiveSurface(
      stableKey: stableKey,
      focusNode: focusNode,
      requester: requester,
      enabled: enabled,
      autofocus: autofocus,
      onClick: onClick,
      onLongClick: onLongClick,
      onFocusChange: onFocusChange,
      semanticLabel: semanticLabel,
      style: style ?? TvSurfaceDefaults.colors(TvMaterialTheme.of(context)),
      child: child,
    );
  }
}

class TvSelectableSurface extends StatelessWidget {
  final String stableKey;
  final bool selected;
  final bool enabled;
  final bool autofocus;
  final VoidCallback? onSelect;
  final TvDirectionCallback? onDirection;
  final String? semanticLabel;
  final Widget child;

  const TvSelectableSurface({
    super.key,
    required this.stableKey,
    required this.selected,
    this.enabled = true,
    this.autofocus = false,
    this.onSelect,
    this.onDirection,
    this.semanticLabel,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return TvMaterialInteractiveSurface(
      stableKey: stableKey,
      enabled: enabled,
      autofocus: autofocus,
      selected: selected,
      onClick: onSelect,
      onDirection: onDirection,
      semanticLabel: semanticLabel,
      style: TvSurfaceDefaults.colors(TvMaterialTheme.of(context)),
      child: child,
    );
  }
}

class TvToggleableSurface extends StatelessWidget {
  final String stableKey;
  final bool checked;
  final bool enabled;
  final bool autofocus;
  final ValueChanged<bool>? onCheckedChange;
  final String? semanticLabel;
  final Widget child;

  const TvToggleableSurface({
    super.key,
    required this.stableKey,
    required this.checked,
    this.enabled = true,
    this.autofocus = false,
    this.onCheckedChange,
    this.semanticLabel,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return TvMaterialInteractiveSurface(
      stableKey: stableKey,
      enabled: enabled,
      autofocus: autofocus,
      checked: checked,
      onClick: enabled && onCheckedChange != null
          ? () => onCheckedChange!(!checked)
          : null,
      semanticLabel: semanticLabel,
      style: TvSurfaceDefaults.colors(TvMaterialTheme.of(context)),
      child: child,
    );
  }
}
