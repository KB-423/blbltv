import 'package:flutter/widgets.dart';

import '../../tv_focus/tv_focus.dart';

class TvClickable extends StatelessWidget {
  final String stableKey;
  final FocusNode? focusNode;
  final TvFocusRequester? requester;
  final bool enabled;
  final bool autofocus;
  final double? focusOrder;
  final VoidCallback? onClick;
  final VoidCallback? onLongClick;
  final String? semanticLabel;
  final Map<TraversalDirection, TvFocusRedirect> focusProperties;
  final Widget child;

  const TvClickable({
    super.key,
    required this.stableKey,
    this.focusNode,
    this.requester,
    this.enabled = true,
    this.autofocus = false,
    this.focusOrder,
    this.onClick,
    this.onLongClick,
    this.semanticLabel,
    this.focusProperties = const {},
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return TvFocusable(
      stableKey: stableKey,
      focusNode: focusNode,
      requester: requester,
      enabled: enabled,
      autofocus: autofocus,
      focusOrder: focusOrder,
      enableEffects: false,
      semanticLabel: semanticLabel,
      focusProperties: focusProperties,
      onSelect: onClick,
      onLongSelect: onLongClick,
      child: child,
    );
  }
}

class TvCombinedClickable extends StatelessWidget {
  final String stableKey;
  final FocusNode? focusNode;
  final bool enabled;
  final bool autofocus;
  final VoidCallback? onClick;
  final VoidCallback? onDoubleClick;
  final VoidCallback? onLongClick;
  final String? semanticLabel;
  final Widget child;

  const TvCombinedClickable({
    super.key,
    required this.stableKey,
    this.focusNode,
    this.enabled = true,
    this.autofocus = false,
    this.onClick,
    this.onDoubleClick,
    this.onLongClick,
    this.semanticLabel,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    Widget content = TvClickable(
      stableKey: stableKey,
      focusNode: focusNode,
      enabled: enabled,
      autofocus: autofocus,
      onClick: onClick,
      onLongClick: onLongClick,
      semanticLabel: semanticLabel,
      child: child,
    );
    if (onDoubleClick != null) {
      content = GestureDetector(
        onDoubleTap: enabled ? onDoubleClick : null,
        child: content,
      );
    }
    return content;
  }
}

class TvSelectable extends StatelessWidget {
  final String stableKey;
  final bool selected;
  final bool enabled;
  final bool autofocus;
  final VoidCallback? onSelect;
  final String? semanticLabel;
  final Widget child;

  const TvSelectable({
    super.key,
    required this.stableKey,
    required this.selected,
    this.enabled = true,
    this.autofocus = false,
    this.onSelect,
    this.semanticLabel,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      selected: selected,
      focusable: enabled,
      enabled: enabled,
      label: semanticLabel,
      onTap: enabled ? onSelect : null,
      child: TvFocusable(
        stableKey: stableKey,
        enabled: enabled,
        autofocus: autofocus,
        includeSemantics: false,
        enableEffects: false,
        onSelect: onSelect,
        child: child,
      ),
    );
  }
}

class TvToggleable extends StatelessWidget {
  final String stableKey;
  final bool checked;
  final bool enabled;
  final bool autofocus;
  final ValueChanged<bool>? onCheckedChange;
  final String? semanticLabel;
  final Widget child;

  const TvToggleable({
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
    return Semantics(
      container: true,
      checked: checked,
      focusable: enabled,
      enabled: enabled,
      label: semanticLabel,
      onTap: enabled && onCheckedChange != null
          ? () => onCheckedChange!(!checked)
          : null,
      child: TvFocusable(
        stableKey: stableKey,
        enabled: enabled,
        autofocus: autofocus,
        includeSemantics: false,
        enableEffects: false,
        onSelect: enabled && onCheckedChange != null
            ? () => onCheckedChange!(!checked)
            : null,
        child: child,
      ),
    );
  }
}
