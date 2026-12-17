import 'package:flutter/material.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import '../bar_ui_kit.dart';

/// Ultra-simple visual 5-level bottle selector (Tupu · ¼ · ½ · ¾ · Imejaa)
/// designed so any bartender can record open spirit levels in 1 tap without typing ml.
class BottleLevelSlider extends StatelessWidget {
  final double fraction;
  final bool isSwahili;
  final ValueChanged<double> onChanged;

  const BottleLevelSlider({
    super.key,
    required this.fraction,
    required this.isSwahili,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final sw = isSwahili;
    final options = <(String, String, double)>[
      (sw ? 'Tupu' : 'Empty', '0%', 0.0),
      ('¼', '25%', 0.25),
      ('½', '50%', 0.50),
      ('¾', '75%', 0.75),
      (sw ? 'Imejaa' : 'Full', '100%', 1.0),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.liquor_rounded, size: 15, color: AppColors.primaryBlue),
            const SizedBox(width: 6),
            Text(
              sw ? 'Kiwango cha Chupa Iliyofunguliwa' : 'Open Bottle Level',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: BarClassic.muted,
              ),
            ),
            const Spacer(),
            Text(
              '${(fraction * 100).round()}%',
              style: AppTypography.tabularStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: AppColors.primaryBlue,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (int i = 0; i < options.length; i++) ...[
              Expanded(
                child: _bottleTile(options[i].$1, options[i].$2, options[i].$3),
              ),
              if (i < options.length - 1) const SizedBox(width: 6),
            ],
          ],
        ),
      ],
    );
  }

  Widget _bottleTile(String label, String pct, double value) {
    final selected = (fraction - value).abs() < 0.05;
    return InkWell(
      onTap: () => onChanged(value),
      borderRadius: BorderRadius.circular(8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        decoration: BoxDecoration(
          color: selected ? AppColors.primaryBlue : BarClassic.subtleSurface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? AppColors.primaryBlue : BarClassic.border,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Mini visual bottle fill bar
            Container(
              width: 14,
              height: 22,
              decoration: BoxDecoration(
                color: selected
                    ? Colors.white.withValues(alpha: 0.22)
                    : Colors.white,
                borderRadius: BorderRadius.circular(3),
                border: Border.all(
                  color: selected ? Colors.white : BarClassic.muted,
                  width: 1.2,
                ),
              ),
              alignment: Alignment.bottomCenter,
              child: FractionallySizedBox(
                heightFactor: value.clamp(0.0, 1.0),
                widthFactor: 1.0,
                child: Container(
                  decoration: BoxDecoration(
                    color: selected ? Colors.white : AppColors.primaryBlue,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 5),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: selected ? Colors.white : BarClassic.ink,
              ),
            ),
            Text(
              pct,
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w600,
                color: selected ? Colors.white70 : BarClassic.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
