import 'package:flutter/widgets.dart';

import '../../tv_focus/tv_focus.dart';
import '../foundation/tv_foundation.dart';
import 'tv_material_surface.dart';
import 'tv_material_theme.dart';

abstract final class TvCardDefaults {
  static TvMaterialInteractiveStyle style(TvMaterialThemeData theme) {
    final base = TvSurfaceDefaults.colors(theme);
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
      border: BorderSide.none,
      focusedBorder: base.focusedBorder,
      selectedBorder: base.selectedBorder,
      shape: theme.shapes.large,
      focusScale: theme.focusScale,
      pressedScale: theme.pressedScale,
      glowBlur: theme.focusGlowBlur,
      glowAlpha: theme.focusGlowAlpha,
      duration: theme.animationDuration,
      curve: theme.animationCurve,
    );
  }
}

class TvCard extends StatelessWidget {
  final String stableKey;
  final FocusNode? focusNode;
  final TvFocusRequester? requester;
  final bool enabled;
  final bool autofocus;
  final double? focusOrder;
  final VoidCallback? onClick;
  final VoidCallback? onLongClick;
  final ValueChanged<bool>? onFocusChange;
  final String? semanticLabel;
  final Widget child;

  const TvCard({
    super.key,
    required this.stableKey,
    this.focusNode,
    this.requester,
    this.enabled = true,
    this.autofocus = false,
    this.focusOrder,
    this.onClick,
    this.onLongClick,
    this.onFocusChange,
    this.semanticLabel,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final theme = TvMaterialTheme.of(context);
    return ClipRRect(
      borderRadius: theme.shapes.large,
      child: TvMaterialInteractiveSurface(
        stableKey: stableKey,
        focusNode: focusNode,
        requester: requester,
        enabled: enabled,
        autofocus: autofocus,
        focusOrder: focusOrder,
        onClick: onClick,
        onLongClick: onLongClick,
        onFocusChange: onFocusChange,
        semanticLabel: semanticLabel,
        style: TvCardDefaults.style(theme),
        child: child,
      ),
    );
  }
}

class TvClassicCard extends StatelessWidget {
  final String stableKey;
  final Widget image;
  final Widget title;
  final Widget? subtitle;
  final Widget? description;
  final VoidCallback? onClick;
  final bool autofocus;
  final double width;
  final double height;

  const TvClassicCard({
    super.key,
    required this.stableKey,
    required this.image,
    required this.title,
    this.subtitle,
    this.description,
    this.onClick,
    this.autofocus = false,
    this.width = 280,
    this.height = 170,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: TvCard(
        stableKey: stableKey,
        autofocus: autofocus,
        onClick: onClick,
        child: Stack(
          fit: StackFit.expand,
          children: [
            image,
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x00000000), Color(0xD9000000)],
                ),
              ),
            ),
            Align(
              alignment: Alignment.bottomLeft,
              child: TvColumn(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                modifier: TvModifier.padding(const EdgeInsets.all(16)),
                children: [
                  DefaultTextStyle.merge(
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                    child: title,
                  ),
                  if (subtitle != null) ...[
                    const TvSpacer.vertical(4),
                    DefaultTextStyle.merge(
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                      child: subtitle!,
                    ),
                  ],
                  if (description != null) ...[
                    const TvSpacer.vertical(4),
                    DefaultTextStyle.merge(
                      style: const TextStyle(fontSize: 12),
                      child: description!,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TvCompactCard extends StatelessWidget {
  final String stableKey;
  final Widget image;
  final Widget title;
  final Widget? supportingText;
  final VoidCallback? onClick;
  final bool autofocus;

  const TvCompactCard({
    super.key,
    required this.stableKey,
    required this.image,
    required this.title,
    this.supportingText,
    this.onClick,
    this.autofocus = false,
  });

  @override
  Widget build(BuildContext context) {
    return TvCard(
      stableKey: stableKey,
      autofocus: autofocus,
      onClick: onClick,
      child: TvRow(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        modifier: TvModifier.padding(const EdgeInsets.all(12)),
        children: [
          SizedBox(width: 96, height: 64, child: image),
          const TvSpacer.horizontal(12),
          Flexible(
            child: TvColumn(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                title,
                if (supportingText != null) ...[
                  const TvSpacer.vertical(4),
                  supportingText!,
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class TvWideClassicCard extends StatelessWidget {
  final String stableKey;
  final Widget image;
  final Widget title;
  final Widget? subtitle;
  final Widget? description;
  final VoidCallback? onClick;
  final bool autofocus;

  const TvWideClassicCard({
    super.key,
    required this.stableKey,
    required this.image,
    required this.title,
    this.subtitle,
    this.description,
    this.onClick,
    this.autofocus = false,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 420,
      height: 170,
      child: TvCard(
        stableKey: stableKey,
        autofocus: autofocus,
        onClick: onClick,
        child: TvRow(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(flex: 4, child: image),
            Expanded(
              flex: 6,
              child: TvColumn(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                modifier: TvModifier.padding(const EdgeInsets.all(16)),
                children: [
                  title,
                  if (subtitle != null) ...[
                    const TvSpacer.vertical(6),
                    subtitle!,
                  ],
                  if (description != null) ...[
                    const TvSpacer.vertical(6),
                    description!,
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TvStandardCardContainer extends StatelessWidget {
  final Widget imageCard;
  final Widget header;
  final Widget? supportingText;
  final Widget? content;
  final bool dense;

  const TvStandardCardContainer({
    super.key,
    required this.imageCard,
    required this.header,
    this.supportingText,
    this.content,
    this.dense = false,
  });

  @override
  Widget build(BuildContext context) {
    return TvColumn(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AspectRatio(aspectRatio: 16 / 9, child: imageCard),
        TvAnimatedVisibility(
          visible: true,
          child: TvColumn(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            modifier: TvModifier.padding(EdgeInsets.only(top: dense ? 6 : 10)),
            children: [
              header,
              if (supportingText != null) ...[
                TvSpacer.vertical(dense ? 2 : 4),
                supportingText!,
              ],
              if (content != null) ...[
                TvSpacer.vertical(dense ? 2 : 6),
                content!,
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class TvWideCardContainer extends StatelessWidget {
  final Widget imageCard;
  final Widget header;
  final Widget? supportingText;
  final Widget? content;

  const TvWideCardContainer({
    super.key,
    required this.imageCard,
    required this.header,
    this.supportingText,
    this.content,
  });

  @override
  Widget build(BuildContext context) {
    return TvRow(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(flex: 4, child: imageCard),
        Expanded(
          flex: 6,
          child: TvColumn(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            modifier: TvModifier.padding(const EdgeInsets.all(16)),
            children: [
              header,
              if (supportingText != null) ...[
                const TvSpacer.vertical(4),
                supportingText!,
              ],
              if (content != null) ...[const TvSpacer.vertical(8), content!],
            ],
          ),
        ),
      ],
    );
  }
}
