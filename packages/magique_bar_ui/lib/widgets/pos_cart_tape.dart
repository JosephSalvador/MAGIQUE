import 'package:flutter/material.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import '../bar_ui_kit.dart';

class PosCartLineItem {
  final String key;
  final String? productId;
  final String? recipeId;
  final String saleMode;
  final String label;
  final String stationName;
  final double unitPriceTzs;
  int quantity;

  PosCartLineItem({
    required this.key,
    this.productId,
    this.recipeId,
    required this.saleMode,
    required this.label,
    required this.stationName,
    required this.unitPriceTzs,
    this.quantity = 1,
  });

  double get lineTotal => unitPriceTzs * quantity;
}

/// Minimalist Cart Tape & Fast Tender Actions
class PosCartTape extends StatelessWidget {
  final String tableLabel;
  final Map<String, PosCartLineItem> cart;
  final bool isSwahili;
  final bool submitting;
  final void Function(String key, int delta) onUpdateQty;
  final VoidCallback onClear;
  final void Function([double? cashGiven]) onPayAndPour;
  final VoidCallback onSendToTab;
  final bool darkMode;

  const PosCartTape({
    super.key,
    required this.tableLabel,
    required this.cart,
    required this.isSwahili,
    required this.submitting,
    required this.onUpdateQty,
    required this.onClear,
    required this.onPayAndPour,
    required this.onSendToTab,
    this.darkMode = false,
  });

  @override
  Widget build(BuildContext context) {
    final sw = isSwahili;
    final palette = BarPosPalette.of(darkMode);
    final total = cart.values.fold(0.0, (acc, e) => acc + e.lineTotal);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.receipt_long_rounded, size: 18, color: palette.ink),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '$tableLabel · ${cart.length} ${cart.length == 1 ? "item" : "items"}',
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: palette.ink),
                ),
              ),
              if (cart.isNotEmpty) ...[
                const SizedBox(width: 8),
                InkWell(
                  onTap: onClear,
                  child: Text(
                    sw ? 'Futa' : 'Clear',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.dangerRed,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ],
          ),
          Divider(height: 18, color: palette.border),

          if (cart.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 36),
              child: Center(
                child: Text(
                  sw
                      ? 'Kapu liko wazi.\nGusa vinywaji kushoto kuongeza.'
                      : 'Cart is empty.\nTap drinks on the left to add.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, color: palette.muted, height: 1.4),
                ),
              ),
            )
          else ...[
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 280),
              child: ListView(
                shrinkWrap: true,
                children: cart.values.map((item) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(item.label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: palette.ink)),
                              Text(BarClassic.tzs(item.unitPriceTzs), style: TextStyle(fontSize: 11, color: palette.muted)),
                            ],
                          ),
                        ),
                        Row(
                          children: [
                            InkWell(
                              onTap: () => onUpdateQty(item.key, -1),
                              child: Icon(Icons.remove_circle_outline, size: 22, color: palette.muted),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              child: Text(
                                '${item.quantity}',
                                style: AppTypography.tabularStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: palette.ink),
                              ),
                            ),
                            InkWell(
                              onTap: () => onUpdateQty(item.key, 1),
                              child: Icon(Icons.add_circle_outline, size: 22, color: palette.ink),
                            ),
                          ],
                        ),
                        const SizedBox(width: 12),
                        Text(
                          BarClassic.tzs(item.lineTotal),
                          style: AppTypography.tabularStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: palette.ink),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),

            Divider(height: 20, color: palette.border),

            // Grand Total
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(sw ? 'JUMLA' : 'TOTAL', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: palette.ink)),
                Text(
                  BarClassic.tzs(total),
                  style: AppTypography.tabularStyle(fontSize: 20, fontWeight: FontWeight.w900, color: palette.ink),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Quick Cash Tender presets (Exact, 10,000, 20,000, 50,000)
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [total, 10000.0, 20000.0, 50000.0].where((amt) => amt >= total).toSet().map((cashAmt) {
                return InkWell(
                  onTap: () => onPayAndPour(cashAmt),
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                    decoration: BoxDecoration(
                      color: palette.subtleSurface,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: palette.border),
                    ),
                    child: Text(
                      cashAmt == total ? (sw ? 'Pesa Kamili' : 'Exact') : BarClassic.tzs(cashAmt),
                      style: AppTypography.tabularStyle(fontSize: 11, fontWeight: FontWeight.w700, color: palette.ink),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),

            // Two primary buttons
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 46,
                    child: ElevatedButton.icon(
                      onPressed: submitting ? null : () => onPayAndPour(),
                      icon: const Icon(Icons.flash_on_rounded, size: 16),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.successGreen,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      label: Text(
                        sw ? 'Lipa & Toa' : 'Pay & Pour',
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SizedBox(
                    height: 46,
                    child: OutlinedButton(
                      onPressed: submitting ? null : onSendToTab,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: palette.ink,
                        side: BorderSide(color: palette.border, width: 1.3),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      child: Text(
                        submitting ? '...' : (sw ? 'Tuma Mezani' : 'Send to Tab'),
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
