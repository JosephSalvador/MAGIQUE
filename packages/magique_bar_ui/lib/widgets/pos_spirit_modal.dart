import 'package:flutter/material.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import '../bar_ui_kit.dart';

/// Lightweight 3-button modal for selecting Tot or Whole Bottle servings.
class PosSpiritModal {
  static void show(
    BuildContext context, {
    required BarCatalogItem product,
    required bool isSwahili,
    required void Function(String saleMode, String label, double unitPrice) onSelect,
  }) {
    final p = product;
    final sw = isSwahili;
    final style = BarClassic.categoryStyle(p.category);
    final singlePrice = p.totSellingPriceTzs > 0
        ? p.totSellingPriceTzs
        : (p.priceTzs / (p.totsPerBottle > 0 ? p.totsPerBottle : 1)).roundToDouble();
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
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: style.tint,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(style.icon, size: 22, color: style.accent),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.name,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: BarClassic.ink),
                      ),
                      Text(
                        '${p.stationName} · ${p.counterStockFormatted}',
                        style: const TextStyle(fontSize: 12, color: BarClassic.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _servingBtn(
                    icon: Icons.local_bar_rounded,
                    label: sw ? 'Tot Moja' : '1 Tot',
                    price: singlePrice,
                    onTap: () {
                      Navigator.pop(ctx);
                      onSelect('SingleTot', sw ? '${p.name} (Tot 1)' : '${p.name} (1 Tot)', singlePrice);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _servingBtn(
                    icon: Icons.wine_bar_rounded,
                    label: sw ? 'Tot Mbili' : '2 Tots',
                    price: doublePrice,
                    onTap: () {
                      Navigator.pop(ctx);
                      onSelect('DoubleTot', sw ? '${p.name} (Tot 2)' : '${p.name} (2 Tots)', doublePrice);
                    },
                  ),
                ),
                if (p.allowWholeBottleSale) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: _servingBtn(
                      icon: Icons.liquor_rounded,
                      label: sw ? 'Chupa' : 'Bottle',
                      price: p.priceTzs,
                      onTap: () {
                        Navigator.pop(ctx);
                        onSelect('WholeUnit', sw ? '${p.name} (Chupa)' : '${p.name} (Bottle)', p.priceTzs);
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
    required IconData icon,
    required String label,
    required double price,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        constraints: const BoxConstraints(minHeight: 76),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: BarClassic.subtleSurface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: BarClassic.border),
        ),
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 22, color: AppColors.primaryBlue),
            const SizedBox(height: 4),
            Text(
              label,
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: BarClassic.ink),
            ),
            const SizedBox(height: 2),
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
