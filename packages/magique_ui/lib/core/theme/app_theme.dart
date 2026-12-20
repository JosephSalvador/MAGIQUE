import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
export 'package:magique_core/core/utils/formatters.dart' show formatTzs;

/// Magique Business OS Palette — Stripe + Rippling Enterprise Color System:
/// Deep midnight-navy navigation chrome paired with cool blue-tinted neutrals
/// (eliminating flat dead grey), layered surface elevation, and distinct
/// multi-module semantic accents anchored by Magical Network Brand Blue.
class AppColors {
  // Deep Brand Chrome (Sidebar, Top Bar, Hero Gradients)
  static const Color sidebarBg = Color(0xFF0A1628); // Deep midnight navy
  static const Color sidebarCardBg = Color(0xFF122642); // Elevated navy chrome
  static const Color sidebarBorder = Color(0xFF1E3A5F);
  static const Color heroGradientStart = Color(0xFF06101F);
  static const Color heroGradientMid = Color(0xFF0F294D);
  static const Color heroGradientEnd = Color(0xFF1868DB);

  // Signature Brand Blue & Multi-Module Semantic Accents (90-8-2 Ratio)
  static const Color primaryBlue = Color(0xFF1868DB);
  static const Color primaryBlueDark = Color(0xFF114EA8);
  static const Color primaryBlueTint = Color(0xFFE8F1FD);
  static const Color cyanAccent = Color(0xFF38BDF8); // Luminous sky/cyan on dark chrome
  static const Color tealAccent = Color(0xFF0D9488); // Operations / Bar / Stock Teal
  static const Color tealTint = Color(0xFFE6F7F5);
  static const Color purpleAccent = Color(0xFF6366F1); // Governance / Finance / RBAC Indigo
  static const Color purpleTint = Color(0xFFEEF2FF);

  // Cool Brand-Tinted Workspace Surfaces (Stripe-style depth, never dead grey)
  static const Color workspaceBg = Color(0xFFEFF3F9);
  static const Color workspaceGradientStart = Color(0xFFF5F8FD);
  static const Color workspaceGradientEnd = Color(0xFFEAEEF6);
  static const Color cardSurface = Color(0xFFFFFFFF);
  static const Color subtleSurface = Color(0xFFF5F8FC);
  static const Color tableHeaderBg = Color(0xFFF1F5FB);
  static const Color borderLight = Color(0xFFDCE4F0);
  static const Color borderMedium = Color(0xFFC3CFE0);

  // Typography (Deep Navy Ink instead of harsh pure black)
  static const Color textPrimary = Color(0xFF0B192C);
  static const Color textSecondary = Color(0xFF475569);
  static const Color textMuted = Color(0xFF64748B);
  static const Color sidebarTextMuted = Color(0xFF94A3B8);

  // Semantic Status Colors (Functional signals only)
  static const Color successGreen = Color(0xFF059669);
  static const Color successBg = Color(0xFFE6F9F0);
  static const Color successGreenBg = successBg;
  static const Color warningAmber = Color(0xFFD97706);
  static const Color warningBg = Color(0xFFFEF3C7);
  static const Color warningAmberBg = warningBg;
  static const Color dangerRed = Color(0xFFDC2626);
  static const Color dangerBg = Color(0xFFFEECEC);
  static const Color dangerRedBg = dangerBg;

  // Shared dark mode: midnight surfaces with restrained warm gold accents.
  static const Color darkCanvas = Color(0xFF0B0D10);
  static const Color darkSurface = Color(0xFF15181D);
  static const Color darkSurfaceRaised = Color(0xFF1D2229);
  static const Color darkBorder = Color(0xFF343A43);
  static const Color darkTextPrimary = Color(0xFFF5F3ED);
  static const Color darkTextSecondary = Color(0xFFB5B0A5);
  static const Color gold = Color(0xFFD4AF37);
  static const Color goldLight = Color(0xFFE8C85A);
  static const Color goldDeep = Color(0xFF9C7820);
}

class AppTheme {
  static ThemeData get lightTheme {
    final radius8 = BorderRadius.circular(8);
    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: AppColors.workspaceBg,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primaryBlue,
        primary: AppColors.primaryBlue,
        onPrimary: Colors.white,
        secondary: AppColors.tealAccent,
        tertiary: AppColors.purpleAccent,
        surface: AppColors.cardSurface,
        error: AppColors.dangerRed,
      ),
      textTheme: GoogleFonts.interTextTheme().apply(
        bodyColor: AppColors.textPrimary,
        displayColor: AppColors.textPrimary,
      ),
      dividerColor: AppColors.borderLight,
      dividerTheme: const DividerThemeData(color: AppColors.borderLight, space: 1),
      cardTheme: CardThemeData(
        color: AppColors.cardSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 1.5,
        shadowColor: const Color(0xFF0F2544).withValues(alpha: 0.08),
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: AppColors.borderLight, width: 1),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shadowColor: const Color(0xFF0F2544).withValues(alpha: 0.14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: AppColors.borderLight),
        ),
      ),
      drawerTheme: const DrawerThemeData(
        backgroundColor: AppColors.sidebarBg,
        surfaceTintColor: Colors.transparent,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.sidebarBg,
        contentTextStyle: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500),
        shape: RoundedRectangleBorder(borderRadius: radius8),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFFFAFBFD),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 13.5),
        border: OutlineInputBorder(
          borderRadius: radius8,
          borderSide: const BorderSide(color: AppColors.borderMedium),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: radius8,
          borderSide: const BorderSide(color: AppColors.borderLight),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: radius8,
          borderSide: const BorderSide(color: AppColors.primaryBlue, width: 1.8),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primaryBlue,
          foregroundColor: Colors.white,
          elevation: 1,
          shadowColor: AppColors.primaryBlue.withValues(alpha: 0.35),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          shape: RoundedRectangleBorder(borderRadius: radius8),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.textPrimary,
          backgroundColor: Colors.white,
          side: const BorderSide(color: AppColors.borderLight),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          shape: RoundedRectangleBorder(borderRadius: radius8),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.primaryBlue,
          shape: RoundedRectangleBorder(borderRadius: radius8),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: Colors.white,
        selectedColor: AppColors.primaryBlueTint,
        side: const BorderSide(color: AppColors.borderLight),
        shape: RoundedRectangleBorder(borderRadius: radius8),
        checkmarkColor: AppColors.primaryBlue,
        labelStyle: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w500),
      ),
    );
  }

  static ThemeData get darkTheme {
    final radius8 = BorderRadius.circular(8);
    final scheme = const ColorScheme.dark().copyWith(
      primary: AppColors.gold,
      onPrimary: AppColors.darkCanvas,
      secondary: AppColors.goldLight,
      onSecondary: AppColors.darkCanvas,
      tertiary: AppColors.tealAccent,
      surface: AppColors.darkSurface,
      onSurface: AppColors.darkTextPrimary,
      error: AppColors.dangerRed,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.darkCanvas,
      canvasColor: AppColors.darkCanvas,
      cardColor: AppColors.darkSurface,
      textTheme: GoogleFonts.interTextTheme(ThemeData.dark().textTheme).apply(
        bodyColor: AppColors.darkTextPrimary,
        displayColor: AppColors.darkTextPrimary,
      ),
      dividerColor: AppColors.darkBorder,
      dividerTheme: const DividerThemeData(color: AppColors.darkBorder, space: 1),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.darkSurface,
        foregroundColor: AppColors.darkTextPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: AppColors.darkSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 1,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: AppColors.darkBorder),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.darkSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: AppColors.darkBorder),
        ),
      ),
      drawerTheme: const DrawerThemeData(
        backgroundColor: AppColors.darkSurface,
        surfaceTintColor: Colors.transparent,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: AppColors.darkSurfaceRaised,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: AppColors.darkBorder),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.darkSurfaceRaised,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        hintStyle: const TextStyle(color: AppColors.darkTextSecondary, fontSize: 13.5),
        border: OutlineInputBorder(
          borderRadius: radius8,
          borderSide: const BorderSide(color: AppColors.darkBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: radius8,
          borderSide: const BorderSide(color: AppColors.darkBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: radius8,
          borderSide: const BorderSide(color: AppColors.gold, width: 1.8),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.gold,
          foregroundColor: AppColors.darkCanvas,
          elevation: 1,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          shape: RoundedRectangleBorder(borderRadius: radius8),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.darkTextPrimary,
          side: const BorderSide(color: AppColors.darkBorder),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          shape: RoundedRectangleBorder(borderRadius: radius8),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: AppColors.goldLight),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.darkSurfaceRaised,
        selectedColor: AppColors.gold.withValues(alpha: 0.22),
        side: const BorderSide(color: AppColors.darkBorder),
        checkmarkColor: AppColors.gold,
        labelStyle: const TextStyle(color: AppColors.darkTextPrimary, fontWeight: FontWeight.w500),
        shape: RoundedRectangleBorder(borderRadius: radius8),
      ),
      navigationRailTheme: const NavigationRailThemeData(
        backgroundColor: AppColors.darkSurface,
        selectedIconTheme: IconThemeData(color: AppColors.gold),
        unselectedIconTheme: IconThemeData(color: AppColors.darkTextSecondary),
      ),
    );
  }

  static TextStyle get monospace => GoogleFonts.jetBrainsMono(
    textStyle: const TextStyle(
      fontFamilyFallback: [
        'ui-monospace',
        'SFMono-Regular',
        'Menlo',
        'Monaco',
        'Consolas',
        'monospace'
      ],
    ),
  );
}
