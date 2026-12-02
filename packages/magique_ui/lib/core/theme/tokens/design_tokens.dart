// Enterprise Design Tokens: Magique Business OS
// Global standard spacing, border radii, elevations, and typography scale.

import 'package:flutter/material.dart';
import '../app_theme.dart';

class AppSpacing {
  static const double xxs = 2.0;
  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double md = 12.0;
  static const double base = 16.0;
  static const double lg = 20.0;
  static const double xl = 24.0;
  static const double xxl = 32.0;
  static const double xxxl = 48.0;

  // Standard EdgeInsets shortcuts
  static const EdgeInsets zero = EdgeInsets.zero;
  static const EdgeInsets paddingXs = EdgeInsets.all(xs);
  static const EdgeInsets paddingSm = EdgeInsets.all(sm);
  static const EdgeInsets paddingMd = EdgeInsets.all(md);
  static const EdgeInsets paddingBase = EdgeInsets.all(base);
  static const EdgeInsets paddingLg = EdgeInsets.all(lg);
  static const EdgeInsets paddingXl = EdgeInsets.all(xl);

  // Horizontal / Vertical shortcuts
  static const EdgeInsets horizontalSm = EdgeInsets.symmetric(horizontal: sm);
  static const EdgeInsets horizontalBase = EdgeInsets.symmetric(horizontal: base);
  static const EdgeInsets horizontalLg = EdgeInsets.symmetric(horizontal: lg);
  static const EdgeInsets verticalSm = EdgeInsets.symmetric(vertical: sm);
  static const EdgeInsets verticalBase = EdgeInsets.symmetric(vertical: base);
}

class AppRadius {
  static const double xs = 4.0;
  static const double sm = 6.0;
  static const double md = 8.0;
  static const double lg = 10.0;
  static const double xl = 14.0;
  static const double xxl = 20.0;
  static const double pill = 999.0;

  // BorderRadius objects
  static final BorderRadius radiusXs = BorderRadius.circular(xs);
  static final BorderRadius radiusSm = BorderRadius.circular(sm);
  static final BorderRadius radiusMd = BorderRadius.circular(md);
  static final BorderRadius radiusLg = BorderRadius.circular(lg);
  static final BorderRadius radiusXl = BorderRadius.circular(xl);
  static final BorderRadius radiusPill = BorderRadius.circular(pill);
}

class AppShadows {
  /// Stripe-style dual-layer navy-tinted card elevation
  static final List<BoxShadow> card = [
    BoxShadow(
      color: const Color(0xFF0F2544).withValues(alpha: 0.045),
      blurRadius: 14,
      offset: const Offset(0, 4),
    ),
    BoxShadow(
      color: const Color(0xFF0F2544).withValues(alpha: 0.025),
      blurRadius: 3,
      offset: const Offset(0, 1),
    ),
  ];

  static final List<BoxShadow> modal = [
    BoxShadow(
      color: const Color(0xFF0A1628).withValues(alpha: 0.20),
      blurRadius: 32,
      offset: const Offset(-4, 12),
    ),
  ];

  static final List<BoxShadow> hover = [
    BoxShadow(
      color: AppColors.primaryBlue.withValues(alpha: 0.14),
      blurRadius: 18,
      offset: const Offset(0, 6),
    ),
  ];
}

class AppTypography {
  /// Tabular numeric style for financial figures (TZS), counts, dates, and codes
  /// so digits align vertically across table rows.
  static TextStyle tabularStyle({
    double fontSize = 12.5,
    FontWeight fontWeight = FontWeight.w600,
    Color color = AppColors.textPrimary,
    double? letterSpacing,
  }) {
    return TextStyle(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: letterSpacing,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }
}

