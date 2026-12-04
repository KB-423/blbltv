import 'package:flutter/material.dart';

import '../tv_ui/material/tv_material_theme.dart';
import 'tv_design_system.dart';

/// TV application theme.
///
/// The exposed static colors remain for compatibility with the existing page
/// set. New components should read [TvDesignSystem] through [of] so light/dark
/// switching and theme auditing stay centralized.
class TvTheme {
  TvTheme._();

  static TvDesignSystem of(BuildContext context) => TvDesignSystem.of(context);

  static const TvDesignSystem tokens = TvDesignSystem.dark;

  // Compatibility aliases retained for the current feature surface.
  static const Color biliPink = Color(0xFFFF6688);
  static const Color biliPinkLight = Color(0xFFFF98AD);
  static const Color biliPinkDark = Color(0xFFE24A70);
  static const Color biliBlue = Color(0xFFF2A6B7);
  static const Color biliBlueLight = Color(0xFFF8C5D0);
  static const Color vipGold = Color(0xFFE5C46E);

  static const Color tvBackground = Color(0xFF090907);
  static const Color tvSurface = Color(0xFF11110E);
  static const Color tvSurfaceLight = Color(0xFF1D1C18);
  static const Color tvSurfaceElevated = Color(0xFF25231D);

  static const Color tvGlassBackground = Color(0x14F4F2EC);
  static const Color tvGlassSurface = Color(0x24F4F2EC);
  static const Color tvGlassSurfaceFocused = Color(0xFFF4F2EC);
  static const Color tvFocusOnLight = Color(0xFF1D1C18);
  static const Color tvGlassBorder = Color(0x38F4F2EC);
  static const Color tvGlassBorderSubtle = Color(0x24F4F2EC);
  static const Color tvGlassBorderActive = Color(0xFFF4F2EC);
  static const Color tvGlowWhite = Color(0x3DF4F2EC);

  static const Color tvCardBorder = tvGlassBorder;
  static const Color tvCardBorderFocused = tvGlassBorderActive;
  static const Color tvFocusBorder = tvGlassBorderActive;
  static const Color tvFocusGlow = tvGlowWhite;
  static const Color tvDivider = Color(0x24F4F2EC);

  static const Color tvTextPrimary = Color(0xFFF4F2EC);
  static const Color tvTextSecondary = Color(0xFFC4BDB0);
  static const Color tvTextTertiary = Color(0xFF928B7F);
  static const Color tvTextDisabled = Color(0xFF6E685E);

  static const double radiusCard = 12.0;
  static const double radiusPill = 999.0;
  static const double radiusCapsule = 999.0;
  static const double radiusTile = 10.0;

  static const LinearGradient biliPinkGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFF6688), Color(0xFFF2A6B7)],
  );

  static const LinearGradient biliBlueGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFD94D6A), Color(0xFFF2A6B7)],
  );

  static const LinearGradient vipGoldGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFD6B15E), Color(0xFFF0CF87)],
  );

  static const LinearGradient cardSurfaceGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0x1FF4F2EC), Color(0x0A11110E)],
  );

  static const LinearGradient navRailGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0x1FF4F2EC), Color(0x0A11110E)],
  );

  /// Poster surface with a measured focus ring rather than a white inverse slab.
  static BoxDecoration cinemaPosterDecoration({
    required bool isFocused,
    double radius = radiusCard,
  }) {
    return BoxDecoration(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: isFocused ? tvGlassBorderActive : tvGlassBorderSubtle,
        width: isFocused ? 1.8 : 1,
      ),
      boxShadow: isFocused
          ? [
              BoxShadow(
                color: tvGlassBorderActive.withValues(alpha: 0.22),
                blurRadius: 26,
                spreadRadius: 1,
              ),
            ]
          : null,
    );
  }

  /// Compact navigation/action surface.
  static BoxDecoration cinemaPillDecoration({
    required bool isFocused,
    bool isSelected = false,
    bool transparentAtRest = false,
    double radius = radiusPill,
  }) {
    final fill = isFocused
        ? tvGlassSurfaceFocused
        : isSelected
        ? tvGlassSurface
        : transparentAtRest
        ? Colors.transparent
        : tvGlassBackground;
    final border = isFocused
        ? tvGlassBorderActive
        : isSelected
        ? biliPink.withValues(alpha: 0.48)
        : tvGlassBorderSubtle;
    return BoxDecoration(
      color: fill,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: border, width: isFocused ? 1.6 : 1),
      boxShadow: isFocused
          ? [
              BoxShadow(
                color: tvGlassBorderActive.withValues(alpha: 0.22),
                blurRadius: 24,
                spreadRadius: 1,
              ),
            ]
          : null,
    );
  }

  /// Broad glass panel for rails, drawers and settings groups.
  static BoxDecoration cinemaGlassPanelDecoration({
    required bool isFocused,
    bool isSelected = false,
    double radius = radiusCard,
  }) {
    return BoxDecoration(
      color: isFocused
          ? tvGlassSurfaceFocused
          : isSelected
          ? Color.alphaBlend(biliPink.withValues(alpha: 0.08), tvSurface)
          : tvGlassBackground,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: isFocused
            ? tvGlassBorderActive
            : isSelected
            ? biliPink.withValues(alpha: 0.34)
            : tvGlassBorderSubtle,
        width: isFocused ? 1.6 : 1,
      ),
      boxShadow: isFocused
          ? [
              BoxShadow(
                color: tvGlassBorderActive.withValues(alpha: 0.22),
                blurRadius: 26,
                spreadRadius: 1,
              ),
            ]
          : null,
    );
  }

  static TvMaterialThemeData get materialTheme {
    final tokens = TvDesignSystem.dark;
    return TvMaterialThemeData(
      colorScheme: TvMaterialColorScheme(
        primary: tokens.accent,
        onPrimary: tokens.canvas,
        surface: tokens.surface,
        onSurface: tokens.textPrimary,
        surfaceVariant: tokens.focusFill,
        onSurfaceVariant: tokens.textSecondary,
        outline: tokens.hairline,
        focus: tokens.focusRing,
        disabledContainer: Color.alphaBlend(
          tokens.textMuted.withValues(alpha: 0.12),
          tokens.surface,
        ),
        disabledContent: tokens.textMuted,
      ),
      typography: const TvMaterialTypography(
        displayLarge: TextStyle(
          fontSize: 54,
          fontWeight: FontWeight.w700,
          height: 1.05,
          letterSpacing: -1.2,
        ),
        headlineSmall: TextStyle(
          fontSize: 30,
          fontWeight: FontWeight.w700,
          height: 1.15,
          letterSpacing: -0.4,
        ),
        titleLarge: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          height: 1.3,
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
          height: 1.25,
          letterSpacing: 0.1,
        ),
      ),
      shapes: TvMaterialShapes(
        small: tokens.cardRadius,
        medium: tokens.cardRadius,
        large: tokens.cardRadius,
        extraLarge: tokens.panelRadius,
        pill: tokens.pillRadius,
      ),
      focusScale: 1.02,
      pressedScale: 0.99,
      focusGlowBlur: 26,
      focusGlowAlpha: 0.24,
      animationDuration: tokens.motionMedium,
      animationCurve: tokens.enterCurve,
    );
  }

  static ThemeData get darkTheme {
    const tokens = TvDesignSystem.dark;
    final scheme = ColorScheme.dark(
      primary: tokens.accent,
      onPrimary: tokens.canvas,
      secondary: tokens.accentCool,
      onSecondary: tokens.canvas,
      surface: tokens.surface,
      onSurface: tokens.textPrimary,
      surfaceContainerHighest: tokens.focusFill,
      onSurfaceVariant: tokens.textSecondary,
      outline: tokens.hairline,
      outlineVariant: tokens.glass,
      error: tokens.danger,
      onError: tokens.canvas,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: tvBackground,
      colorScheme: scheme,
      fontFamily: 'sans-serif',
      dividerColor: tvDivider,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      splashColor: Colors.transparent,
      extensions: const [tokens],
      textTheme: TextTheme(
        displayLarge: TextStyle(
          fontSize: 54,
          fontWeight: FontWeight.w700,
          color: tokens.textPrimary,
          height: 1.05,
          letterSpacing: -1.2,
        ),
        headlineLarge: TextStyle(
          fontSize: 34,
          fontWeight: FontWeight.w700,
          color: tokens.textPrimary,
          height: 1.14,
          letterSpacing: -0.5,
        ),
        headlineMedium: TextStyle(
          fontSize: 27,
          fontWeight: FontWeight.w700,
          color: tokens.textPrimary,
          height: 1.2,
          letterSpacing: -0.2,
        ),
        titleLarge: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: tokens.textPrimary,
        ),
        titleMedium: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: tokens.textPrimary,
        ),
        bodyLarge: TextStyle(
          fontSize: 15,
          color: tokens.textPrimary,
          height: 1.45,
        ),
        bodyMedium: TextStyle(
          fontSize: 13,
          color: tokens.textSecondary,
          height: 1.4,
        ),
        labelLarge: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: tokens.textPrimary,
          height: 1.25,
        ),
      ),
    );
  }
}
