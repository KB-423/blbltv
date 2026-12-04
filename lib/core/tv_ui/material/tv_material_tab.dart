import 'package:flutter/widgets.dart';

import '../../tv_focus/tv_focus.dart';
import '../foundation/tv_foundation.dart';
import 'tv_material_theme.dart';

class TvTab extends StatelessWidget {
  final TvFocusId? id;
  final String stableKey;
  final bool selected;
  final bool enabled;
  final bool autofocus;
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
    return TvFocusable(
      id: id,
      stableKey: stableKey,
      focusNode: focusNode,
      requester: requester,
      enabled: enabled,
      autofocus: autofocus,
      includeSemantics: false,
      enableEffects: false,
      onDirection: onDirection,
      onFocusChange: onFocusChange,
      focusProperties: focusProperties,
      onSelect: onClick,
      builder: (context, focused, child) {
        final color = !enabled
            ? theme.colorScheme.disabledContent
            : selected
            ? theme.colorScheme.primary
            : theme.colorScheme.onSurfaceVariant;
        return Semantics(
          container: true,
          selected: selected,
          focusable: enabled,
          focused: focused,
          enabled: enabled,
          button: true,
          onTap: enabled ? onClick : null,
          child: AnimatedContainer(
            duration: theme.animationDuration,
            curve: theme.animationCurve,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            decoration: BoxDecoration(
              color: focused
                  ? theme.colorScheme.focus
                  : selected
                  ? theme.colorScheme.surfaceVariant
                  : const Color(0x00000000),
              borderRadius: theme.shapes.small,
              border: Border.all(
                color: selected
                    ? theme.colorScheme.primary
                    : focused
                    ? theme.colorScheme.focus
                    : const Color(0x00000000),
                width: selected || focused ? 1.5 : 0,
              ),
            ),
            child: DefaultTextStyle.merge(
              style: theme.typography.labelLarge.copyWith(
                color: focused ? theme.colorScheme.surface : color,
              ),
              child: child,
            ),
          ),
        );
      },
      child: child,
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
    }
    while (_nodes.length > widget.tabs.length) {
      _nodes.removeLast().dispose();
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
    return TvFocusGroup(
      stableKey: widget.stableKey,
      horizontalEdge: TvEdgeBehavior.stop,
      verticalEdge: TvEdgeBehavior.leave,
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
              focusNode: _nodes[index],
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
    );
  }
}
