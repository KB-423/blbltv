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
    primary: Color(0xFFFF6688),
    onPrimary: Color(0xFF171210),
    surface: Color(0xFF11110E),
    onSurface: Color(0xFFF4F2EC),
    surfaceVariant: Color(0xFFF4F2EC),
    onSurfaceVariant: Color(0xFFC4BDB0),
    outline: Color(0x38F4F2EC),
    focus: Color(0xFFF4F2EC),
    disabledContainer: Color(0xFF1D1C18),
    disabledContent: Color(0xFF928B7F),
  );

  static const light = TvMaterialColorScheme(
    primary: Color(0xFFD93F65),
    onPrimary: Color(0xFFFFFFFF),
    surface: Color(0xFFFAF8F3),
    onSurface: Color(0xFF171713),
    surfaceVariant: Color(0xFFFFFFFF),
    onSurfaceVariant: Color(0xFF716D64),
    outline: Color(0x381C1B17),
    focus: Color(0xFF171713),
    disabledContainer: Color(0xFFEDEAE2),
    disabledContent: Color(0x66958E82),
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
  final BorderRadius pill;

  const TvMaterialShapes({
    required this.small,
    required this.medium,
    required this.large,
    required this.extraLarge,
    required this.pill,
  });

  static const rounded = TvMaterialShapes(
    small: BorderRadius.all(Radius.circular(12)),
    medium: BorderRadius.all(Radius.circular(12)),
    large: BorderRadius.all(Radius.circular(12)),
    extraLarge: BorderRadius.all(Radius.circular(18)),
    pill: BorderRadius.all(Radius.circular(999)),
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
    this.focusScale = 1.02,
    this.pressedScale = 0.99,
    this.focusGlowBlur = 26,
    this.focusGlowAlpha = 0.24,
    this.animationDuration = const Duration(milliseconds: 240),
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
