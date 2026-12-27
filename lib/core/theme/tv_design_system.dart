import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

/// Semantic design tokens for the TV interface.
///
/// Widgets read roles such as `surface`, `textSecondary` and `focusRing`.
/// Raw measured values stay private to this file so a palette change remains a
/// theme-only diff instead of a page-by-page cleanup.
@immutable
class TvDesignSystem extends ThemeExtension<TvDesignSystem> {
  const TvDesignSystem({
    required this.canvas,
    required this.surface,
    required this.surfaceRaised,
    required this.glass,
    required this.glassStrong,
    required this.hairline,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.accent,
    required this.accentCool,
    required this.success,
    required this.warning,
    required this.danger,
    required this.focusRing,
    required this.focusFill,
    required this.shadow,
    required this.cardRadius,
    required this.panelRadius,
    required this.pillRadius,
    required this.pageInset,
    required this.sectionGap,
    required this.focusOverscanHorizontal,
    required this.focusOverscanVertical,
    required this.motionFast,
    required this.motionMedium,
    required this.motionSlow,
    required this.enterCurve,
    required this.exitCurve,
  });

  final Color canvas;
  final Color surface;
  final Color surfaceRaised;
  final Color glass;
  final Color glassStrong;
  final Color hairline;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color accent;
  final Color accentCool;
  final Color success;
  final Color warning;
  final Color danger;
  final Color focusRing;
  final Color focusFill;
  final Color shadow;
  final BorderRadius cardRadius;
  final BorderRadius panelRadius;
  final BorderRadius pillRadius;
  final double pageInset;
  final double sectionGap;
  final double focusOverscanHorizontal;
  final double focusOverscanVertical;
  final Duration motionFast;
  final Duration motionMedium;
  final Duration motionSlow;
  final Curve enterCurve;
  final Curve exitCurve;

  static TvDesignSystem of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<TvDesignSystem>() ??
        (theme.brightness == Brightness.dark ? dark : light);
  }

  LinearGradient get ambientBackdrop => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color.alphaBlend(accent.withValues(alpha: 0.065), canvas),
      canvas,
      Color.alphaBlend(accentCool.withValues(alpha: 0.045), canvas),
    ],
    stops: const [0.0, 0.52, 1.0],
  );

  LinearGradient get navigationScrim => LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [
      Color.alphaBlend(glassStrong.withValues(alpha: 0.68), canvas),
      Color.alphaBlend(glass.withValues(alpha: 0.42), canvas),
      canvas.withValues(alpha: 0.16),
    ],
    stops: const [0.0, 0.62, 1.0],
  );

  LinearGradient get railScrim => LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [
      canvas.withValues(alpha: 0.82),
      canvas.withValues(alpha: 0.58),
      canvas.withValues(alpha: 0.0),
    ],
    stops: const [0.0, 0.78, 1.0],
  );

  LinearGradient get brandGlow => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [accent, accentCool],
  );

  @override
  TvDesignSystem copyWith({
    Color? canvas,
    Color? surface,
    Color? surfaceRaised,
    Color? glass,
    Color? glassStrong,
    Color? hairline,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? accent,
    Color? accentCool,
    Color? success,
    Color? warning,
    Color? danger,
    Color? focusRing,
    Color? focusFill,
    Color? shadow,
    BorderRadius? cardRadius,
    BorderRadius? panelRadius,
    BorderRadius? pillRadius,
    double? pageInset,
    double? sectionGap,
    double? focusOverscanHorizontal,
    double? focusOverscanVertical,
    Duration? motionFast,
    Duration? motionMedium,
    Duration? motionSlow,
    Curve? enterCurve,
    Curve? exitCurve,
  }) {
    return TvDesignSystem(
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      surfaceRaised: surfaceRaised ?? this.surfaceRaised,
      glass: glass ?? this.glass,
      glassStrong: glassStrong ?? this.glassStrong,
      hairline: hairline ?? this.hairline,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      accent: accent ?? this.accent,
      accentCool: accentCool ?? this.accentCool,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      danger: danger ?? this.danger,
      focusRing: focusRing ?? this.focusRing,
      focusFill: focusFill ?? this.focusFill,
      shadow: shadow ?? this.shadow,
      cardRadius: cardRadius ?? this.cardRadius,
      panelRadius: panelRadius ?? this.panelRadius,
      pillRadius: pillRadius ?? this.pillRadius,
      pageInset: pageInset ?? this.pageInset,
      sectionGap: sectionGap ?? this.sectionGap,
      focusOverscanHorizontal:
          focusOverscanHorizontal ?? this.focusOverscanHorizontal,
      focusOverscanVertical:
          focusOverscanVertical ?? this.focusOverscanVertical,
      motionFast: motionFast ?? this.motionFast,
      motionMedium: motionMedium ?? this.motionMedium,
      motionSlow: motionSlow ?? this.motionSlow,
      enterCurve: enterCurve ?? this.enterCurve,
      exitCurve: exitCurve ?? this.exitCurve,
    );
  }

  @override
  TvDesignSystem lerp(TvDesignSystem? other, double t) {
    if (other == null) return this;
    return TvDesignSystem(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceRaised: Color.lerp(surfaceRaised, other.surfaceRaised, t)!,
      glass: Color.lerp(glass, other.glass, t)!,
      glassStrong: Color.lerp(glassStrong, other.glassStrong, t)!,
      hairline: Color.lerp(hairline, other.hairline, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentCool: Color.lerp(accentCool, other.accentCool, t)!,
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      focusRing: Color.lerp(focusRing, other.focusRing, t)!,
      focusFill: Color.lerp(focusFill, other.focusFill, t)!,
      shadow: Color.lerp(shadow, other.shadow, t)!,
      cardRadius: BorderRadius.lerp(cardRadius, other.cardRadius, t)!,
      panelRadius: BorderRadius.lerp(panelRadius, other.panelRadius, t)!,
      pillRadius: BorderRadius.lerp(pillRadius, other.pillRadius, t)!,
      pageInset: lerpDouble(pageInset, other.pageInset, t)!,
      sectionGap: lerpDouble(sectionGap, other.sectionGap, t)!,
      focusOverscanHorizontal: lerpDouble(
        focusOverscanHorizontal,
        other.focusOverscanHorizontal,
        t,
      )!,
      focusOverscanVertical: lerpDouble(
        focusOverscanVertical,
        other.focusOverscanVertical,
        t,
      )!,
      motionFast: Duration(
        microseconds: lerpDouble(
          motionFast.inMicroseconds,
          other.motionFast.inMicroseconds,
          t,
        )!.round(),
      ),
      motionMedium: Duration(
        microseconds: lerpDouble(
          motionMedium.inMicroseconds,
          other.motionMedium.inMicroseconds,
          t,
        )!.round(),
      ),
      motionSlow: Duration(
        microseconds: lerpDouble(
          motionSlow.inMicroseconds,
          other.motionSlow.inMicroseconds,
          t,
        )!.round(),
      ),
      enterCurve: t < 0.5 ? enterCurve : other.enterCurve,
      exitCurve: t < 0.5 ? exitCurve : other.exitCurve,
    );
  }

  static const dark = TvDesignSystem(
    canvas: _Palette.ink04,
    surface: _Palette.ink08,
    surfaceRaised: _Palette.ink14,
    glass: _Palette.frost08,
    glassStrong: _Palette.frost14,
    hairline: _Palette.frost22,
    textPrimary: _Palette.paper95,
    textSecondary: _Palette.mist72,
    textMuted: _Palette.mist54,
    accent: _Palette.coral58,
    accentCool: _Palette.rose72,
    success: _Palette.mint68,
    warning: _Palette.amber74,
    danger: _Palette.red66,
    focusRing: _Palette.paper95,
    focusFill: _Palette.paper95,
    shadow: _Palette.black,
    cardRadius: BorderRadius.all(Radius.circular(12)),
    panelRadius: BorderRadius.all(Radius.circular(18)),
    pillRadius: BorderRadius.all(Radius.circular(999)),
    pageInset: 52,
    sectionGap: 16,
    focusOverscanHorizontal: 48,
    focusOverscanVertical: 24,
    motionFast: Duration(milliseconds: 180),
    motionMedium: Duration(milliseconds: 240),
    motionSlow: Duration(milliseconds: 320),
    enterCurve: Curves.easeOutCubic,
    exitCurve: Curves.easeInCubic,
  );

  static const light = TvDesignSystem(
    canvas: _Palette.paper97,
    surface: _Palette.paper94,
    surfaceRaised: _Palette.white,
    glass: _Palette.inkGlass08,
    glassStrong: _Palette.inkGlass14,
    hairline: _Palette.ink22,
    textPrimary: _Palette.ink10,
    textSecondary: _Palette.ink46,
    textMuted: _Palette.ink60,
    accent: _Palette.coral52,
    accentCool: _Palette.rose52,
    success: _Palette.mint40,
    warning: _Palette.amber45,
    danger: _Palette.red50,
    focusRing: _Palette.ink10,
    focusFill: _Palette.white,
    shadow: _Palette.ink24,
    cardRadius: BorderRadius.all(Radius.circular(12)),
    panelRadius: BorderRadius.all(Radius.circular(18)),
    pillRadius: BorderRadius.all(Radius.circular(999)),
    pageInset: 52,
    sectionGap: 16,
    focusOverscanHorizontal: 48,
    focusOverscanVertical: 24,
    motionFast: Duration(milliseconds: 180),
    motionMedium: Duration(milliseconds: 240),
    motionSlow: Duration(milliseconds: 320),
    enterCurve: Curves.easeOutCubic,
    exitCurve: Curves.easeInCubic,
  );
}

/// Resolves a design motion token against the platform reduced-motion setting.
Duration resolveTvMotion(BuildContext context, Duration duration) {
  return MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;
}

abstract final class _Palette {
  static const black = Color(0xFF000000);
  static const white = Color(0xFFFFFFFF);
  static const ink04 = Color(0xFF090907);
  static const ink08 = Color(0xFF11110E);
  static const ink10 = Color(0xFF171713);
  static const ink14 = Color(0xFF1D1C18);
  static const ink22 = Color(0x381C1B17);
  static const ink24 = Color(0xFF292721);
  static const ink46 = Color(0xFF716D64);
  static const ink60 = Color(0xFF958E82);
  static const inkGlass08 = Color(0x14181712);
  static const inkGlass14 = Color(0x24181712);
  static const frost08 = Color(0x14F4F2EC);
  static const frost14 = Color(0x24F4F2EC);
  static const frost22 = Color(0x38F4F2EC);
  static const paper94 = Color(0xFFEDEAE2);
  static const paper95 = Color(0xFFF4F2EC);
  static const paper97 = Color(0xFFFAF8F3);
  static const mist72 = Color(0xFFC4BDB0);
  static const mist54 = Color(0xFF928B7F);
  static const coral58 = Color(0xFFFF6688);
  static const coral52 = Color(0xFFD93F65);
  static const rose72 = Color(0xFFF2A6B7);
  static const rose52 = Color(0xFFB94B69);
  static const mint68 = Color(0xFF93D9B2);
  static const mint40 = Color(0xFF187A50);
  static const amber74 = Color(0xFFE5C46E);
  static const amber45 = Color(0xFF8D6500);
  static const red66 = Color(0xFFFF8A80);
  static const red50 = Color(0xFFB3261E);
}
