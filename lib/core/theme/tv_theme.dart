import 'package:flutter/material.dart';

/// Bili for TV 现代大屏视觉与主题规范 (Cinema Liquid Glass v2 旗舰影院液态玻璃)
/// 遵循 10-foot 视觉层次、纯黑曜石影院基底、无边框大剧照与纯白漫反射唯一焦点体系
class TvTheme {
  TvTheme._();

  // Bilibili 标志性品牌色 (克制点缀：仅用于极细微播放状态点或精选标记)
  static const Color biliPink = Color(0xFFFF5C93);
  static const Color biliPinkLight = Color(0xFFFF85AD);
  static const Color biliPinkDark = Color(0xFFE0447C);
  static const Color biliBlue = Color(0xFF00AEEC);
  static const Color biliBlueLight = Color(0xFF33C2F7);
  static const Color vipGold = Color(0xFFF3D299);

  // 影院黑曜石基底与深空表面色阶
  static const Color tvBackground = Color(0xFF05060A);
  static const Color tvSurface = Color(0xFF0E1018);
  static const Color tvSurfaceLight = Color(0xFF161924);
  static const Color tvSurfaceElevated = Color(0xFF1F2333);

  // Cinema Liquid Glass v2 液态玻璃与唯一纯白焦点体系
  static const Color tvGlassBackground = Color(0x14FFFFFF); // 8% 静息玻璃
  static const Color tvGlassSurface = Color(0x22FFFFFF); // 13% 选中态玻璃
  static const Color tvGlassSurfaceFocused = Color(0xFFF7F8FC); // 实心象牙纯白获焦态
  static const Color tvFocusOnLight = Color(0xFF07090E); // 纯白获焦底上的深墨文字
  static const Color tvGlassBorder = Color(0x1EFFFFFF); // 12% 漫反射高光微边
  static const Color tvGlassBorderSubtle = Color(0x14FFFFFF); // 8% 极弱定界边
  static const Color tvGlassBorderActive = Color(0xFFFFFFFF); // 100% 亮白焦点边框
  static const Color tvGlowWhite = Color(0x38FFFFFF); // 柔和白色漫反射光晕

  // 边框与阴影色阶 (向下兼容)
  static const Color tvCardBorder = tvGlassBorder;
  static const Color tvCardBorderFocused = Colors.white;
  static const Color tvFocusBorder = Colors.white;
  static const Color tvFocusGlow = tvGlowWhite;
  static const Color tvDivider = Color(0x14FFFFFF);

  // 统一圆角规范
  static const double radiusCard = 14.0;
  static const double radiusPill = 999.0;
  static const double radiusCapsule = 999.0;
  static const double radiusTile = 12.0;

  // 大屏文字对比度标准 (符合 WCAG AA 级远距离观影标准)
  static const Color tvTextPrimary = Color(0xFFFAFAFD);
  static const Color tvTextSecondary = Color(0xFFA8B0C4);
  static const Color tvTextTertiary = Color(0xFF6E768C);
  static const Color tvTextDisabled = Color(0xFF4F5568);

  // 常用大屏质感渐变
  static const LinearGradient biliPinkGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFF5C93), Color(0xFFFF85AD)],
  );

  static const LinearGradient biliBlueGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF00AEEC), Color(0xFF33C2F7)],
  );

  static const LinearGradient vipGoldGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFE7BA73), Color(0xFFF6DCA8)],
  );

  static const LinearGradient cardSurfaceGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0x1CFFFFFF), Color(0x0CFFFFFF)],
  );

  static const LinearGradient navRailGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0x18FFFFFF), Color(0x0AFFFFFF)],
  );

  /// 统一 16:9 无边框影院大剧照装饰（卡片封面主体用，文字排在图外）
  static BoxDecoration cinemaPosterDecoration({
    required bool isFocused,
    double radius = radiusCard,
  }) {
    return BoxDecoration(
      color: tvSurface,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: isFocused
            ? tvGlassBorderActive
            : Colors.white.withValues(alpha: 0.10),
        width: isFocused ? 2.2 : 0.8,
      ),
      boxShadow: isFocused
          ? [
              BoxShadow(
                color: Colors.white.withValues(alpha: 0.28),
                blurRadius: 28,
                spreadRadius: 1,
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.80),
                blurRadius: 34,
                offset: const Offset(0, 14),
              ),
            ]
          : [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.48),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
    );
  }

  /// 统一胶囊按钮/Tab 装饰：静息通透无干扰，选中呈液态玻璃芯片，获焦反转象牙纯白
  static BoxDecoration cinemaPillDecoration({
    required bool isFocused,
    bool isSelected = false,
    bool transparentAtRest = false,
    double radius = radiusPill,
  }) {
    final Color bgColor;
    final Color borderColor;
    final double borderWidth;

    if (isFocused) {
      bgColor = tvGlassSurfaceFocused;
      borderColor = tvGlassBorderActive;
      borderWidth = 1.5;
    } else if (isSelected) {
      bgColor = Colors.white.withValues(alpha: 0.16);
      borderColor = Colors.white.withValues(alpha: 0.24);
      borderWidth = 1.0;
    } else {
      bgColor = transparentAtRest
          ? Colors.transparent
          : Colors.white.withValues(alpha: 0.08);
      borderColor = transparentAtRest
          ? Colors.transparent
          : Colors.white.withValues(alpha: 0.10);
      borderWidth = transparentAtRest ? 0.0 : 0.8;
    }

    return BoxDecoration(
      color: bgColor,
      borderRadius: BorderRadius.circular(radius),
      border: borderWidth > 0
          ? Border.all(color: borderColor, width: borderWidth)
          : null,
      boxShadow: isFocused
          ? [
              BoxShadow(
                color: Colors.white.withValues(alpha: 0.32),
                blurRadius: 20,
                spreadRadius: 1,
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.45),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ]
          : null,
    );
  }

  /// 统一液态玻璃面板/设置列表行装饰
  static BoxDecoration cinemaGlassPanelDecoration({
    required bool isFocused,
    bool isSelected = false,
    double radius = radiusCard,
  }) {
    return BoxDecoration(
      color: isFocused
          ? Colors.white.withValues(alpha: 0.15)
          : (isSelected
              ? Colors.white.withValues(alpha: 0.11)
              : Colors.white.withValues(alpha: 0.06)),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: isFocused
            ? tvGlassBorderActive
            : (isSelected
                ? Colors.white.withValues(alpha: 0.28)
                : tvGlassBorderSubtle),
        width: isFocused ? 2.0 : 1.0,
      ),
      boxShadow: isFocused
          ? [
              BoxShadow(
                color: Colors.white.withValues(alpha: 0.24),
                blurRadius: 22,
                spreadRadius: 1,
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.55),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ]
          : null,
    );
  }

  static ThemeData get darkTheme {
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: tvBackground,
      primaryColor: biliPink,
      colorScheme: const ColorScheme.dark(
        primary: biliPink,
        secondary: biliBlue,
        surface: tvSurface,
        onSurface: tvTextPrimary,
      ),
      fontFamily: 'sans-serif',
      dividerColor: tvDivider,
      textTheme: const TextTheme(
        headlineLarge: TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.bold,
          color: tvTextPrimary,
          letterSpacing: 0.2,
        ),
        headlineMedium: TextStyle(
          fontSize: 23,
          fontWeight: FontWeight.bold,
          color: tvTextPrimary,
          letterSpacing: 0.15,
        ),
        titleLarge: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: tvTextPrimary,
        ),
        titleMedium: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w500,
          color: tvTextPrimary,
        ),
        bodyLarge: TextStyle(
          fontSize: 15,
          color: tvTextPrimary,
          height: 1.35,
        ),
        bodyMedium: TextStyle(
          fontSize: 13,
          color: tvTextSecondary,
          height: 1.3,
        ),
        labelLarge: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: tvTextPrimary,
        ),
      ),
    );
  }
}
