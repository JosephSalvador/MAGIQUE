import 'package:flutter/material.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_core/core/models/bar_models.dart';
import '../bar_ui_kit.dart';

/// Lightweight 3-button modal for selecting Tot or Whole Bottle servings
class PosSpiritModal {
  static void show(
    BuildContext context, {
    required BarCatalogItem product,
    required bool isSwahili,
    required void Function(String saleMode, String label, double unitPrice) onSelect,
  }) {
    final p = product;
    final sw = isSwahili;
    final singlePrice = p.totSellingPriceTzs > 0
        ? p.totSellingPriceTzs
        : (p.priceTzs / p.totsPerBottle).roundToDouble();
    final doublePrice = singlePrice * 2;

    showModalBottomSheet(
      context: context,
      backgroundColor: BarClassic.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              p.name,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: BarClassic.ink),
            ),
            Text(
              '${p.stationName} · ${p.counterStockFormatted}',
              style: const TextStyle(fontSize: 12, color: BarClassic.muted),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _servingBtn(
                    label: sw ? 'Tot Moja (30ml)' : 'Single Tot',
                    price: singlePrice,
                    onTap: () {
                      Navigator.pop(ctx);
                      onSelect('SingleTot', '${p.name} (1 Tot)', singlePrice);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _servingBtn(
                    label: sw ? 'Tot Mbili (60ml)' : 'Double Tot',
                    price: doublePrice,
                    onTap: () {
                      Navigator.pop(ctx);
                      onSelect('DoubleTot', '${p.name} (2 Tots)', doublePrice);
                    },
                  ),
                ),
                if (p.allowWholeBottleSale) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: _servingBtn(
                      label: sw ? 'Chupa Nzima' : 'Whole Bottle',
                      price: p.priceTzs,
                      onTap: () {
                        Navigator.pop(ctx);
                        onSelect('WholeUnit', '${p.name} (Chupa)', p.priceTzs);
                      },
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  static Widget _servingBtn({
    required String label,
    required double price,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        decoration: BoxDecoration(
          color: BarClassic.subtleSurface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: BarClassic.border),
        ),
        alignment: Alignment.center,
        child: Column(
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: BarClassic.ink),
            ),
            const SizedBox(height: 4),
            Text(
              BarClassic.tzs(price),
              style: AppTypography.tabularStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: AppColors.primaryBlue,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
