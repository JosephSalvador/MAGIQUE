import 'package:flutter/material.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_core/core/models/bar_models.dart';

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

  /// Minimalist 4-digit Step-Up PIN dialog.
  static Future<String?> promptPin(
    BuildContext context, {
    required String title,
    required String subtitle,
    bool isSwahili = false,
  }) async {
    final ctrl = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: surface,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.radiusMd,
          side: const BorderSide(color: border),
        ),
        title: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: ink)),
        content: SizedBox(
          width: 340,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(subtitle, style: const TextStyle(fontSize: 12.5, color: muted)),
              const SizedBox(height: 14),
              TextField(
                controller: ctrl,
                obscureText: true,
                keyboardType: TextInputType.number,
                maxLength: 4,
                autofocus: true,
                textAlign: TextAlign.center,
                style: AppTypography.tabularStyle(fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: 10),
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
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(isSwahili ? 'Ghairi' : 'Cancel', style: const TextStyle(color: muted)),
          ),
          ElevatedButton(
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
            child: Text(isSwahili ? 'Thibitisha' : 'Confirm'),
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
