import 'package:flutter/material.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';
import '../bar_ui_kit.dart';

/// Concise traffic-light banner for shift opening check.
class ShiftOpeningBanner extends StatelessWidget {
  final Map<String, dynamic> data;
  final bool isSwahili;

  const ShiftOpeningBanner({
    super.key,
    required this.data,
    required this.isSwahili,
  });

  @override
  Widget build(BuildContext context) {
    final sw = isSwahili;
    final leakageUnits = (data['overnightVarianceUnits'] as num?)?.toDouble() ?? 0;
    final leakageCost = (data['overnightVarianceCostTzs'] as num?)?.toDouble() ?? 0;
    final hasLeakage = leakageCost > 0;
    final tone = hasLeakage ? TrafficLightTone.red : TrafficLightTone.green;

    return BarClassic.card(
      padding: const EdgeInsets.all(14),
      color: tone.background,
      child: Row(
        children: [
          Icon(
            hasLeakage ? Icons.warning_amber_rounded : Icons.check_circle_rounded,
            color: tone.foreground,
            size: 24,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hasLeakage
                      ? (sw ? 'Upungufu wa Stoo' : 'Stock Shortage')
                      : (sw ? 'Zamu Salama' : 'Shift Ready'),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: tone.foreground,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  hasLeakage
                      ? '-${leakageUnits.abs().toStringAsFixed(1)} · ${BarClassic.tzs(leakageCost)}'
                      : (sw ? 'Hesabu sawa' : 'Stock & cash match'),
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: BarClassic.ink),
                ),
              ],
            ),
          ),
          MagiqueStatusBadge.trafficLight(
            status: hasLeakage ? (sw ? 'Pungufu' : 'Short') : (sw ? 'Sawa' : 'Clean'),
            tone: tone,
          ),
        ],
      ),
    );
  }
}
