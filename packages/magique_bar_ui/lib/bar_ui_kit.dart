import 'package:flutter/material.dart';
import 'package:magique_core/core/localization/app_strings.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';

/// Toast/Square-inspired adaptive Night Bar (High-Contrast Dark) & Day Classic palette.
class BarPosPalette {
  final bool isDark;
  final Color canvas;
  final Color surface;
  final Color subtleSurface;
  final Color border;
  final Color ink;
  final Color muted;

  const BarPosPalette({
    required this.isDark,
    required this.canvas,
    required this.surface,
    required this.subtleSurface,
    required this.border,
    required this.ink,
    required this.muted,
  });

  static const BarPosPalette day = BarPosPalette(
    isDark: false,
    canvas: Color(0xFFF4F6FA),
    surface: Colors.white,
    subtleSurface: Color(0xFFF8FAFC),
    border: Color(0xFFE2E8F0),
    ink: Color(0xFF0F172A),
    muted: Color(0xFF64748B),
  );

  static const BarPosPalette night = BarPosPalette(
    isDark: true,
    canvas: Color(0xFF0D1117),
    surface: Color(0xFF161B22),
    subtleSurface: Color(0xFF21262D),
    border: Color(0xFF30363D),
    ink: Color(0xFFF8FAFC),
    muted: Color(0xFF94A3B8),
  );

  static BarPosPalette of(bool darkMode) => darkMode ? night : day;
}

/// Minimalist Classic formatting and atomic UI primitives for the BAR module.
class BarClassic {
  static const Color surface = Colors.white;
  static const Color subtleSurface = Color(0xFFF8FAFC);
  static const Color border = Color(0xFFE2E8F0);
  static const Color ink = Color(0xFF0F172A);
  static const Color muted = Color(0xFF64748B);

  static String tzs(num amount) {
    final rounded = amount.round();
    final negative = rounded < 0;
    final digits = rounded.abs().toString();
    final buf = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      final posFromRight = digits.length - i;
      buf.write(digits[i]);
      if (posFromRight > 1 && posFromRight % 3 == 1) {
        buf.write(',');
      }
    }
    return '${negative ? '-' : ''}${buf.toString()} TZS';
  }

  /// Crisp hairline bordered classic card — zero loud gradients or clutter.
  static Widget card({
    required Widget child,
    EdgeInsetsGeometry padding = const EdgeInsets.all(16),
    Color color = surface,
  }) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: AppRadius.radiusMd,
        border: Border.all(color: border),
      ),
      child: child,
    );
  }

  /// Minimal classic uppercase section label.
  static Widget sectionLabel(String text, {Widget? trailing}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            text.toUpperCase(),
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.9,
              color: muted,
            ),
          ),
          if (trailing != null) trailing,
        ],
      ),
    );
  }

  /// Restrained monochrome / semantic classic badge.
  static Widget tag(String text, {Color bg = subtleSurface, Color fg = ink, Color? borderColor}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: borderColor ?? border),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }

  static AppStrings strings(bool isSwahili) =>
      AppStrings.of(isSwahili ? AppLanguage.swahili : AppLanguage.english);

  /// Visual icon & accent color for bar product categories.
  static ({Color accent, Color tint, IconData icon}) categoryStyle(String cat) {
    final c = cat.toLowerCase();
    if (c.contains('coffee') || c.contains('tea') || c.contains('cafe')) {
      return (accent: const Color(0xFF8B5E3C), tint: const Color(0xFFF3E8DC), icon: Icons.coffee_rounded);
    }
    if (c.contains('whisky') || c.contains('cognac') || c.contains('spirit') || c.contains('wine')) {
      return (accent: AppColors.purpleAccent, tint: AppColors.purpleTint, icon: Icons.wine_bar_rounded);
    }
    if (c.contains('soft') || c.contains('soda') || c.contains('juice') || c.contains('water')) {
      return (accent: AppColors.tealAccent, tint: AppColors.tealTint, icon: Icons.local_drink_rounded);
    }
    if (c.contains('food') || c.contains('chips') || c.contains('shisha') || c.contains('grill')) {
      return (accent: AppColors.warningAmber, tint: AppColors.warningBg, icon: Icons.restaurant_rounded);
    }
    return (accent: AppColors.primaryBlue, tint: AppColors.primaryBlueTint, icon: Icons.sports_bar_rounded);
  }

  /// Minimalist 4-digit Step-Up PIN dialog.
  static Future<String?> promptPin(
    BuildContext context, {
    required String title,
    String subtitle = '',
    bool isSwahili = false,
  }) async {
    final s = strings(isSwahili);
    final ctrl = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: surface,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.radiusMd,
          side: const BorderSide(color: border),
        ),
        title: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: ink)),
        content: SizedBox(
          width: 320,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (subtitle.trim().isNotEmpty) ...[
                Text(subtitle, style: const TextStyle(fontSize: 12.5, color: muted)),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: ctrl,
                obscureText: true,
                keyboardType: TextInputType.number,
                maxLength: 4,
                autofocus: true,
                textAlign: TextAlign.center,
                style: AppTypography.tabularStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: 10),
                decoration: InputDecoration(
                  hintText: '••••',
                  counterText: '',
                  filled: true,
                  fillColor: subtleSurface,
                  border: OutlineInputBorder(
                    borderRadius: AppRadius.radiusSm,
                    borderSide: const BorderSide(color: border),
                  ),
                ),
                onSubmitted: (v) {
                  if (v.trim().length == 4) Navigator.pop(ctx, v.trim());
                },
              ),
            ],
          ),
        ),
        actions: [
          SizedBox(
            height: 48,
            child: TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(s.cancelLabel, style: const TextStyle(color: muted, fontWeight: FontWeight.w700)),
            ),
          ),
          SizedBox(
            height: 48,
            child: ElevatedButton(
              onPressed: () {
                final pin = ctrl.text.trim();
                if (pin.length == 4) Navigator.pop(ctx, pin);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: ink,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: AppRadius.radiusSm),
              ),
              child: Text(s.confirmLabel, style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
    ctrl.dispose();
    return result;
  }

  /// Empty offline snapshot with zero mock products or hardcoded orders.
  static BarWorkspaceSnapshot offlineFallback() {
    return const BarWorkspaceSnapshot(
      businessUnitId: null,
      stations: [],
      zones: [],
      products: [],
      recipes: [],
      grnReceipts: [],
      restockTransfers: [],
      activeOrders: [],
      stationTickets: [],
      breakages: [],
      recentShifts: [],
    );
  }
}

/// Pure stock math shared by both POS ordering screens.
///
/// POS sells from counter stock. Main-store units are replenishment stock and
/// must not be offered for immediate sale. Portion/service items are made to
/// order, so they are never blocked by this guard.
class PosStockGuard {
  const PosStockGuard._();

  static double availableUnits(BarCatalogItem product) {
    if (product.isPortion) return double.infinity;
    return product.counterSealedUnits + product.counterOpenFraction;
  }

  /// Converts a POS sale line into equivalent whole units/bottles consumed.
  static double unitsForSale(
    BarCatalogItem product,
    String saleMode,
    int quantity,
  ) {
    if (quantity <= 0 || product.isPortion) return 0;
    final totsPerBottle = product.totsPerBottle > 0 ? product.totsPerBottle : 25;
    switch (saleMode) {
      case 'SingleTot':
        return quantity / totsPerBottle;
      case 'DoubleTot':
        return quantity * 2 / totsPerBottle;
      default:
        return quantity.toDouble();
    }
  }

  static bool canAdd({
    required BarCatalogItem product,
    required String saleMode,
    required int quantity,
    required double alreadyCommitted,
  }) {
    if (product.isPortion) return true;
    final needed = alreadyCommitted + unitsForSale(product, saleMode, quantity);
    return needed <= availableUnits(product) + 0.0001;
  }

  static bool exceedsAvailable({
    required BarCatalogItem product,
    required String saleMode,
    required int quantity,
  }) {
    if (product.isPortion) return false;
    return unitsForSale(product, saleMode, quantity) >
        availableUnits(product) + 0.0001;
  }
}
