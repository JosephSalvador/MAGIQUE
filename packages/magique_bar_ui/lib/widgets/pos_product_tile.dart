import 'package:flutter/material.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_core/core/models/bar_models.dart';
import '../bar_ui_kit.dart';

/// Square / Toast POS inspired visual beverage & food tile with category accent strip,
/// crisp stock indicator, tot/bottle mode badge, and bold tabular TZS price.
class PosProductTile extends StatelessWidget {
  final BarCatalogItem product;
  final VoidCallback onTap;
  final bool darkMode;
  final int inCartQuantity;

  const PosProductTile({
    super.key,
    required this.product,
    required this.onTap,
    this.darkMode = false,
    this.inCartQuantity = 0,
  });

  ({Color accent, Color tint, IconData icon}) _styleForCategory(String cat) {
    final c = cat.toLowerCase();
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

  @override
  Widget build(BuildContext context) {
    final p = product;
    final palette = BarPosPalette.of(darkMode);
    final style = _styleForCategory(p.category);
    final isLowStock = p.counterSealedUnits <= p.minReorderPoint && !p.isPortion;
    final isOut = !p.isPortion && p.counterSealedUnits <= 0 && p.counterOpenFraction <= 0;
    final hasInCart = inCartQuantity > 0;

    return Material(
      color: palette.surface,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isOut
                  ? AppColors.dangerRed.withValues(alpha: 0.45)
                  : (hasInCart ? AppColors.primaryBlue : palette.border),
              width: hasInCart ? 1.8 : 1.1,
            ),
            boxShadow: darkMode
                ? null
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.03),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Category color bar (Square/Toast visual cue)
              Container(height: 4, color: isOut ? AppColors.dangerRed : style.accent),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(11, 9, 11, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                decoration: BoxDecoration(
                                  color: style.tint,
                                  borderRadius: BorderRadius.circular(5),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(style.icon, size: 11, color: style.accent),
                                    const SizedBox(width: 4),
                                    Flexible(
                                      child: Text(
                                        p.category.toUpperCase(),
                                        overflow: TextOverflow.ellipsis,
                                        maxLines: 1,
                                        style: TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.w800,
                                          color: style.accent,
                                          letterSpacing: 0.3,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          if (hasInCart) ...[
                            const SizedBox(width: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.primaryBlue,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                '${inCartQuantity}x',
                                style: AppTypography.tabularStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ] else if (!p.isPortion) ...[
                            const SizedBox(width: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                              decoration: BoxDecoration(
                                color: isOut || isLowStock ? AppColors.dangerBg : palette.subtleSurface,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                isOut ? 'OUT' : '${p.counterSealedUnits}',
                                style: AppTypography.tabularStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: isOut || isLowStock ? AppColors.dangerRed : palette.ink,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      Text(
                        p.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: palette.ink,
                          height: 1.2,
                        ),
                      ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                BarClassic.tzs(p.priceTzs),
                                style: AppTypography.tabularStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w900,
                                  color: darkMode ? const Color(0xFF60A5FA) : style.accent,
                                ),
                              ),
                            ),
                          ),
                          if (p.allowTotSale) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                              decoration: BoxDecoration(
                                color: palette.subtleSurface,
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(color: palette.border),
                              ),
                              child: Text(
                                'TOT',
                                style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.w800, color: palette.muted),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
