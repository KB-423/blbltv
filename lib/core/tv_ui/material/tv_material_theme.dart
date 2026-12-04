import 'package:flutter/widgets.dart';

@immutable
class TvMaterialColorScheme {
  final Color primary;
  final Color onPrimary;
  final Color surface;
  final Color onSurface;
  final Color surfaceVariant;
  final Color onSurfaceVariant;
  final Color outline;
  final Color focus;
  final Color disabledContainer;
  final Color disabledContent;

  const TvMaterialColorScheme({
    required this.primary,
    required this.onPrimary,
    required this.surface,
    required this.onSurface,
    required this.surfaceVariant,
    required this.onSurfaceVariant,
    required this.outline,
    required this.focus,
    required this.disabledContainer,
    required this.disabledContent,
  });

  static const dark = TvMaterialColorScheme(
    primary: Color(0xFFFB7299),
    onPrimary: Color(0xFFFFFFFF),
    surface: Color(0xFF171922),
    onSurface: Color(0xFFFFFFFF),
    surfaceVariant: Color(0xFF252836),
    onSurfaceVariant: Color(0xFFC9CCD8),
    outline: Color(0x66FFFFFF),
    focus: Color(0xFFFFFFFF),
    disabledContainer: Color(0xFF242631),
    disabledContent: Color(0x66FFFFFF),
  );

  static const light = TvMaterialColorScheme(
    primary: Color(0xFFB21D58),
    onPrimary: Color(0xFFFFFFFF),
    surface: Color(0xFFF9F9FF),
    onSurface: Color(0xFF171922),
    surfaceVariant: Color(0xFFE8E9F2),
    onSurfaceVariant: Color(0xFF434653),
    outline: Color(0x33000000),
    focus: Color(0xFF171922),
    disabledContainer: Color(0xFFE1E2EB),
    disabledContent: Color(0x66000000),
  );
}

@immutable
class TvMaterialTypography {
  final TextStyle displayLarge;
  final TextStyle headlineSmall;
  final TextStyle titleLarge;
  final TextStyle bodyLarge;
  final TextStyle bodyMedium;
  final TextStyle labelLarge;

  const TvMaterialTypography({
    required this.displayLarge,
    required this.headlineSmall,
    required this.titleLarge,
    required this.bodyLarge,
    required this.bodyMedium,
    required this.labelLarge,
  });

  static const standard = TvMaterialTypography(
    displayLarge: TextStyle(
      fontSize: 48,
      fontWeight: FontWeight.w700,
      height: 1.1,
    ),
    headlineSmall: TextStyle(
      fontSize: 28,
      fontWeight: FontWeight.w700,
      height: 1.2,
    ),
    titleLarge: TextStyle(
      fontSize: 20,
      fontWeight: FontWeight.w600,
      height: 1.25,
    ),
    bodyLarge: TextStyle(
      fontSize: 16,
      fontWeight: FontWeight.w400,
      height: 1.45,
    ),
    bodyMedium: TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w400,
      height: 1.4,
    ),
    labelLarge: TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      height: 1.2,
    ),
  );
}

@immutable
class TvMaterialShapes {
  final BorderRadius small;
  final BorderRadius medium;
  final BorderRadius large;
  final BorderRadius extraLarge;

  const TvMaterialShapes({
    required this.small,
    required this.medium,
    required this.large,
    required this.extraLarge,
  });

  static const rounded = TvMaterialShapes(
    small: BorderRadius.all(Radius.circular(8)),
    medium: BorderRadius.all(Radius.circular(14)),
    large: BorderRadius.all(Radius.circular(20)),
    extraLarge: BorderRadius.all(Radius.circular(28)),
  );
}

@immutable
class TvMaterialThemeData {
  final TvMaterialColorScheme colorScheme;
  final TvMaterialTypography typography;
  final TvMaterialShapes shapes;
  final double focusScale;
  final double pressedScale;
  final double focusGlowBlur;
  final double focusGlowAlpha;
  final Duration animationDuration;
  final Curve animationCurve;

  const TvMaterialThemeData({
    required this.colorScheme,
    required this.typography,
    required this.shapes,
    this.focusScale = 1.04,
    this.pressedScale = 0.98,
    this.focusGlowBlur = 18,
    this.focusGlowAlpha = 0.28,
    this.animationDuration = const Duration(milliseconds: 220),
    this.animationCurve = Curves.easeOutCubic,
  });

  static const dark = TvMaterialThemeData(
    colorScheme: TvMaterialColorScheme.dark,
    typography: TvMaterialTypography.standard,
    shapes: TvMaterialShapes.rounded,
  );

  static const light = TvMaterialThemeData(
    colorScheme: TvMaterialColorScheme.light,
    typography: TvMaterialTypography.standard,
    shapes: TvMaterialShapes.rounded,
  );

  TvMaterialThemeData copyWith({
    TvMaterialColorScheme? colorScheme,
    TvMaterialTypography? typography,
    TvMaterialShapes? shapes,
    double? focusScale,
    double? pressedScale,
    double? focusGlowBlur,
    double? focusGlowAlpha,
    Duration? animationDuration,
    Curve? animationCurve,
  }) {
    return TvMaterialThemeData(
      colorScheme: colorScheme ?? this.colorScheme,
      typography: typography ?? this.typography,
      shapes: shapes ?? this.shapes,
      focusScale: focusScale ?? this.focusScale,
      pressedScale: pressedScale ?? this.pressedScale,
      focusGlowBlur: focusGlowBlur ?? this.focusGlowBlur,
      focusGlowAlpha: focusGlowAlpha ?? this.focusGlowAlpha,
      animationDuration: animationDuration ?? this.animationDuration,
      animationCurve: animationCurve ?? this.animationCurve,
    );
  }
}

class TvMaterialTheme extends InheritedWidget {
  final TvMaterialThemeData data;

  const TvMaterialTheme({super.key, required this.data, required super.child});

  static TvMaterialThemeData of(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<TvMaterialTheme>()
            ?.data ??
        TvMaterialThemeData.dark;
  }

  @override
  bool updateShouldNotify(TvMaterialTheme oldWidget) {
    return data != oldWidget.data;
  }
}
