import 'package:flutter/material.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';
import '../bar_ui_kit.dart';

/// Visual-first product tile with photo/icon first, traffic-light stock dot,
/// and bold tabular TZS price.
class PosProductTile extends StatelessWidget {
  final BarCatalogItem product;
  final VoidCallback onTap;
  final bool darkMode;
  final int inCartQuantity;
  final bool isSwahili;
  final bool largeArtwork;
  final bool emergencyEnabled;

  const PosProductTile({
    super.key,
    required this.product,
    required this.onTap,
    this.darkMode = false,
    this.inCartQuantity = 0,
    this.isSwahili = false,
    this.largeArtwork = false,
    this.emergencyEnabled = false,
  });

  @override
  Widget build(BuildContext context) {
    final p = product;
    final palette = BarPosPalette.of(darkMode);
    final style = BarClassic.categoryStyle(p.category);
    final isLowStock = p.counterSealedUnits <= p.minReorderPoint && !p.isPortion;
    final isOut = p.isOutOfStock && !emergencyEnabled;
    final hasInCart = inCartQuantity > 0;
    final stockTone = isOut
        ? TrafficLightTone.red
        : (isLowStock ? TrafficLightTone.amber : TrafficLightTone.green);

    return Material(
      color: isOut ? palette.subtleSurface : palette.surface,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: isOut ? null : onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          constraints: const BoxConstraints(minHeight: 96),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isOut
                  ? TrafficLightTone.red.foreground.withValues(alpha: 0.6)
                  : (hasInCart ? AppColors.primaryBlue : palette.border),
              width: hasInCart ? 2.0 : 1.1,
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
              Container(height: 4, color: isOut ? TrafficLightTone.red.foreground : style.accent),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(11, 9, 11, 9),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Top row: Photo/Icon first + Stock/Cart badge
                      Row(
                        children: [
                          Container(
                            width: largeArtwork ? 64 : 34,
                            height: largeArtwork ? 64 : 34,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [style.tint, palette.surface],
                              ),
                              borderRadius: BorderRadius.circular(largeArtwork ? 12 : 8),
                            ),
                            child: (p.imageUrl != null && p.imageUrl!.trim().isNotEmpty)
                                ? ClipRRect(
                                    borderRadius: BorderRadius.circular(largeArtwork ? 12 : 8),
                                    child: Image.network(
                                      p.imageUrl!.trim(),
                                      width: largeArtwork ? 64 : 34,
                                      height: largeArtwork ? 64 : 34,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => Icon(
                                        style.icon,
                                        size: largeArtwork ? 40 : 22,
                                        color: style.accent,
                                      ),
                                    ),
                                  )
                                : Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      if (largeArtwork)
                                        Positioned(
                                          right: -8,
                                          bottom: -12,
                                          child: Icon(
                                            style.icon,
                                            size: 58,
                                            color: style.accent.withValues(alpha: 0.10),
                                          ),
                                        ),
                                      Icon(
                                        style.icon,
                                        size: largeArtwork ? 38 : 22,
                                        color: style.accent,
                                      ),
                                    ],
                                  ),
                          ),
                          const Spacer(),
                          if (hasInCart)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                              decoration: BoxDecoration(
                                color: AppColors.primaryBlue,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '${inCartQuantity}x',
                                style: AppTypography.tabularStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            )
                          else if (!p.isPortion)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                              decoration: BoxDecoration(
                                color: stockTone.background,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                isOut ? '0' : '${p.counterSealedUnits}',
                                style: AppTypography.tabularStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: stockTone.foreground,
                                ),
                              ),
                            ),
                        ],
                      ),
                      Text(
                        p.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: palette.ink,
                          height: 1.15,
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
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w900,
                                  color: darkMode ? const Color(0xFF60A5FA) : style.accent,
                                ),
                              ),
                            ),
                          ),
                          if (p.allowTotSale) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                              decoration: BoxDecoration(
                                color: palette.subtleSurface,
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(color: palette.border),
                              ),
                              child: Text(
                                'TOT',
                                style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: palette.muted),
                              ),
                            ),
                          ],
                          const SizedBox(width: 6),
                          Container(
                            width: 27,
                            height: 27,
                            decoration: BoxDecoration(
                              color: hasInCart ? AppColors.primaryBlue : style.accent,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.add_rounded, size: 19, color: Colors.white),
                          ),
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
