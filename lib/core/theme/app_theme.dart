import 'package:flutter/material.dart';

class AppColors {
  // Sidebar & Hero Dark Surfaces
  static const Color sidebarBg = Color(0xFF0A1628);
  static const Color sidebarCardBg = Color(0xFF112239);
  static const Color sidebarBorder = Color(0xFF1E3452);
  static const Color heroGradientStart = Color(0xFF071526);
  static const Color heroGradientMid = Color(0xFF0B2942);
  static const Color heroGradientEnd = Color(0xFF0D4459);

  // Brand Primary & Accents (Magical Network Blue + Cyan Accent)
  static const Color primaryBlue = Color(0xFF1868DB);
  static const Color primaryBlueDark = Color(0xFF1252B3);
  static const Color primaryBlueTint = Color(0xFFEFF6FF);
  static const Color cyanAccent = Color(0xFF38BDF8);
  static const Color tealAccent = Color(0xFF0FB5BA);
  static const Color tealTint = Color(0xFFE6FFFA);
  static const Color purpleAccent = Color(0xFF7C3AED);
  static const Color purpleTint = Color(0xFFF3E8FF);

  // Light Workspace Surfaces
  static const Color workspaceBg = Color(0xFFF4F7FA);
  static const Color cardSurface = Color(0xFFFFFFFF);
  static const Color subtleSurface = Color(0xFFF8FAFC);
  static const Color borderLight = Color(0xFFE2E8F0);
  static const Color borderMedium = Color(0xFFCBD5E1);

  // Typography Colors
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF64748B);
  static const Color textMuted = Color(0xFF94A3B8);
  static const Color sidebarTextMuted = Color(0xFF8BA1B7);

  // Semantic Status Colors
  static const Color successGreen = Color(0xFF10B981);
  static const Color successBg = Color(0xFFECFDF5);
  static const Color warningAmber = Color(0xFFF59E0B);
  static const Color warningBg = Color(0xFFFFFBEB);
  static const Color dangerRed = Color(0xFFEF4444);
  static const Color dangerBg = Color(0xFFFEF2F2);
}

class AppTheme {
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: AppColors.workspaceBg,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primaryBlue,
        primary: AppColors.primaryBlue,
        secondary: AppColors.tealAccent,
        surface: AppColors.cardSurface,
        error: AppColors.dangerRed,
      ),
      fontFamily: 'Segoe UI',
      dividerColor: AppColors.borderLight,
      cardTheme: CardThemeData(
        color: AppColors.cardSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.borderLight, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.cardSurface,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 13.5),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.borderLight),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.borderLight),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.primaryBlue, width: 1.5),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primaryBlue,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
        ),
      ),
    );
  }
}

String formatTzs(double amount, {bool compact = false}) {
  if (compact) {
    if (amount.abs() >= 1000000) {
      final m = amount / 1000000;
      return 'TZS ${m.toStringAsFixed(m.truncateToDouble() == m ? 0 : 1)}M';
    } else if (amount.abs() >= 1000) {
      final k = amount / 1000;
      return 'TZS ${k.toStringAsFixed(0)}K';
    }
  }
  final intVal = amount.round();
  final formatted = intVal.toString().replaceAllMapped(
        RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
        (Match m) => '${m[1]},',
      );
  return 'TZS $formatted';
}
