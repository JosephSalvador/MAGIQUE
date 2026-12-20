import 'package:flutter/material.dart';
import 'package:magique_ui/magique_ui.dart';

/// Magique Logo Brand Palette & Light/Dark Material Themes for Magique POS.
/// Derived directly from the Magique Business OS emblem:
/// - Midnight Navy: #0F2038
/// - Warm Gold: #D4AF37 / #E8C85A
class PosBrandTheme {
  static const Color logoNavy = Color(0xFF0F2038);
  static const Color logoNavyDeep = Color(0xFF071120);
  static const Color logoSapphire = Color(0xFF9C7820);
  static const Color logoBlue = Color(0xFFD4AF37);
  static const Color logoSky = Color(0xFFE8C85A);
  static const Color logoCyan = Color(0xFFD4AF37);

  static Color accent(bool isDark) => isDark ? AppColors.gold : logoSapphire;
  static Color accentSoft(bool isDark) => isDark ? AppColors.goldLight : logoBlue;
  static Color onAccent(bool isDark) => isDark ? AppColors.darkCanvas : Colors.white;
  static Color canvas(bool isDark) => isDark ? AppColors.darkCanvas : const Color(0xFFF3F7FD);
  static Color surface(bool isDark) => isDark ? AppColors.darkSurface : Colors.white;
  static Color border(bool isDark) => isDark ? AppColors.darkBorder : const Color(0xFFD6E2F5);
  static Color ink(bool isDark) => isDark ? AppColors.darkTextPrimary : const Color(0xFF0F172A);
  static Color muted(bool isDark) => isDark ? AppColors.darkTextSecondary : const Color(0xFF64748B);

  static ThemeData buildTheme({required bool isDark}) {
    final base = isDark ? ThemeData.dark(useMaterial3: true) : ThemeData.light(useMaterial3: true);
    final primary = accent(isDark);
    final secondary = accentSoft(isDark);
    final bg = canvas(isDark);
    final card = surface(isDark);
    final brd = border(isDark);
    final text = ink(isDark);

    return base.copyWith(
      scaffoldBackgroundColor: bg,
      colorScheme: (isDark ? const ColorScheme.dark() : const ColorScheme.light()).copyWith(
        primary: primary,
        onPrimary: onAccent(isDark),
        secondary: secondary,
        onSecondary: Colors.white,
        surface: card,
        onSurface: text,
        error: AppColors.dangerRed,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: logoNavy,
        foregroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: card,
        selectedIconTheme: IconThemeData(color: primary),
        selectedLabelTextStyle: TextStyle(color: primary, fontSize: 12, fontWeight: FontWeight.w800),
        unselectedIconTheme: IconThemeData(color: muted(isDark)),
        unselectedLabelTextStyle: TextStyle(color: muted(isDark), fontSize: 12, fontWeight: FontWeight.w600),
        indicatorColor: primary.withValues(alpha: isDark ? 0.18 : 0.12),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: card,
        indicatorColor: primary.withValues(alpha: isDark ? 0.2 : 0.14),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return IconThemeData(color: primary);
          }
          return IconThemeData(color: muted(isDark));
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return TextStyle(color: primary, fontSize: 11.5, fontWeight: FontWeight.w800);
          }
          return TextStyle(color: muted(isDark), fontSize: 11.5, fontWeight: FontWeight.w600);
        }),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: card,
        selectedColor: primary.withValues(alpha: isDark ? 0.24 : 0.14),
        side: BorderSide(color: brd),
        labelStyle: TextStyle(color: text, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.radiusLg,
          side: BorderSide(color: brd),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return primary;
            }
            return card;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return onAccent(isDark);
            }
            return text;
          }),
          side: WidgetStateProperty.all(BorderSide(color: brd)),
        ),
      ),
    );
  }
}
