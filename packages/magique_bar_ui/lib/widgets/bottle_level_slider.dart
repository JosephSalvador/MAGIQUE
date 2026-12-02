import 'package:flutter/material.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import '../bar_ui_kit.dart';

/// Discrete bottle level slider (0%, 25%, 50%, 75%, 100%)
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
    return Row(
      children: [
        Text(
          isSwahili ? 'Chupa Iliyo Wazi:' : 'Open Bottle Level:',
          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: BarClassic.muted),
        ),
        const SizedBox(width: 8),
        Wrap(
          spacing: 4,
          children: [
            _chip('0% Tupu', 0.0),
            _chip('¼ Robo', 0.25),
            _chip('½ Nusu', 0.50),
            _chip('¾ Robo 3', 0.75),
            _chip('100% Full', 1.0),
          ],
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Slider(
            value: fraction,
            min: 0.0,
            max: 1.0,
            divisions: 4,
            activeColor: BarClassic.ink,
            inactiveColor: BarClassic.border,
            label: '${(fraction * 100).round()}%',
            onChanged: onChanged,
          ),
        ),
        SizedBox(
          width: 44,
          child: Text(
            '${(fraction * 100).round()}%',
            textAlign: TextAlign.right,
            style: AppTypography.tabularStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }

  Widget _chip(String label, double value) {
    final selected = (fraction - value).abs() < 0.05;
    return InkWell(
      onTap: () => onChanged(value),
      borderRadius: BorderRadius.circular(4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(
          color: selected ? BarClassic.ink : BarClassic.subtleSurface,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: selected ? BarClassic.ink : BarClassic.border),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : BarClassic.ink,
          ),
        ),
      ),
    );
  }
}
