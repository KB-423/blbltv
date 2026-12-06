import 'package:flutter/widgets.dart';

import '../../tv_focus/tv_focus.dart';
import '../foundation/tv_foundation.dart';
import 'tv_material_surface.dart';
import 'tv_material_theme.dart';

abstract final class TvTabDefaults {
  static TvMaterialInteractiveStyle style(TvMaterialThemeData theme) {
    final scheme = theme.colorScheme;
    return TvMaterialInteractiveStyle(
      containerColor: const Color(0x00000000),
      contentColor: scheme.onSurfaceVariant,
      focusedContainerColor: scheme.surfaceVariant,
      focusedContentColor: scheme.onPrimary,
      pressedContainerColor: scheme.surfaceVariant,
      pressedContentColor: scheme.onPrimary,
      disabledContainerColor: const Color(0x00000000),
      disabledContentColor: scheme.disabledContent,
      selectedContainerColor: Color.alphaBlend(
        scheme.primary.withValues(alpha: 0.08),
        scheme.surface,
      ),
      selectedContentColor: scheme.onSurface,
      border: const BorderSide(color: Color(0x00000000), width: 1.2),
      focusedBorder: BorderSide(color: scheme.focus, width: 1.2),
      selectedBorder: BorderSide(
        color: scheme.primary.withValues(alpha: 0.48),
        width: 1.2,
      ),
      shape: theme.shapes.pill,
      focusScale: 1.0,
      pressedScale: 0.98,
      glowBlur: theme.focusGlowBlur,
      glowAlpha: theme.focusGlowAlpha,
      duration: theme.animationDuration,
      curve: theme.animationCurve,
    );
  }
}

class TvTab extends StatelessWidget {
  final TvFocusId? id;
  final String stableKey;
  final bool selected;
  final bool enabled;
  final bool autofocus;
  final double? focusOrder;
  final FocusNode? focusNode;
  final TvFocusRequester? requester;
  final TvDirectionCallback? onDirection;
  final ValueChanged<bool>? onFocusChange;
  final Map<TraversalDirection, TvFocusRedirect> focusProperties;
  final VoidCallback? onClick;
  final Widget child;

  const TvTab({
    super.key,
    this.id,
    required this.stableKey,
    required this.selected,
    this.enabled = true,
    this.autofocus = false,
    this.focusOrder,
    this.focusNode,
    this.requester,
    this.onDirection,
    this.onFocusChange,
    this.focusProperties = const {},
    this.onClick,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final theme = TvMaterialTheme.of(context);
    return TvMaterialInteractiveSurface(
      id: id,
      stableKey: stableKey,
      focusNode: focusNode,
      requester: requester,
      enabled: enabled,
      autofocus: autofocus,
      focusOrder: focusOrder,
      selected: selected,
      onDirection: onDirection,
      onFocusChange: onFocusChange,
      focusProperties: focusProperties,
      onClick: onClick,
      style: TvTabDefaults.style(theme),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 24),
        child: Center(
          child: DefaultTextStyle.merge(
            style: theme.typography.labelLarge.copyWith(
              fontWeight: FontWeight.w700,
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

@immutable
class TvTabData {
  final String label;
  final Widget? icon;
  final bool enabled;

  const TvTabData({required this.label, this.icon, this.enabled = true});
}

class TvTabRow extends StatefulWidget {
  final String stableKey;
  final List<TvTabData> tabs;
  final int selectedIndex;
  final ValueChanged<int> onTabSelected;
  final bool autofocus;
  final EdgeInsets padding;
  final double spacing;

  const TvTabRow({
    super.key,
    required this.stableKey,
    required this.tabs,
    required this.selectedIndex,
    required this.onTabSelected,
    this.autofocus = false,
    this.padding = EdgeInsets.zero,
    this.spacing = 8,
  });

  @override
  State<TvTabRow> createState() => _TvTabRowState();
}

class _TvTabRowState extends State<TvTabRow> {
  final List<FocusNode> _nodes = [];
  final List<TvFocusRequester> _requesters = [];

  @override
  void initState() {
    super.initState();
    _syncNodes();
  }

  @override
  void didUpdateWidget(TvTabRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncNodes();
  }

  void _syncNodes() {
    while (_nodes.length < widget.tabs.length) {
      final index = _nodes.length;
      _nodes.add(FocusNode(debugLabel: '${widget.stableKey}.tab.$index'));
      _requesters.add(TvFocusRequester());
    }
    while (_nodes.length > widget.tabs.length) {
      _nodes.removeLast().dispose();
      _requesters.removeLast();
    }
  }

  @override
  void dispose() {
    for (final node in _nodes) {
      node.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final safeSelected = widget.tabs.isEmpty
        ? null
        : widget.selectedIndex.clamp(0, widget.tabs.length - 1);
    final selectedRequester =
        safeSelected != null ? _requesters[safeSelected] : null;

    return TvFocusGroup(
      stableKey: widget.stableKey,
      enter: TvEnterBehavior.entry,
      entryRequester: selectedRequester,
      horizontalEdge: TvEdgeBehavior.stop,
      verticalEdge: TvEdgeBehavior.leave,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        child: TvRow(
          mainAxisSize: MainAxisSize.min,
          modifier: TvModifier.padding(widget.padding),
          children: [
            for (var index = 0; index < widget.tabs.length; index++) ...[
              if (index > 0) TvSpacer.horizontal(widget.spacing),
              TvTab(
                stableKey: '${widget.stableKey}.${widget.tabs[index].label}',
                selected: index == widget.selectedIndex,
                enabled: widget.tabs[index].enabled,
                autofocus: widget.autofocus && index == widget.selectedIndex,
                focusOrder: index.toDouble(),
                focusNode: _nodes[index],
                requester: _requesters[index],
                onClick: widget.tabs[index].enabled
                    ? () => widget.onTabSelected(index)
                    : null,
                child: TvRow(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.tabs[index].icon != null) ...[
                      widget.tabs[index].icon!,
                      const TvSpacer.horizontal(6),
                    ],
                    Text(widget.tabs[index].label),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
