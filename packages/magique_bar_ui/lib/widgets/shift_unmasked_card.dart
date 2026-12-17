import 'package:flutter/material.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';
import '../bar_ui_kit.dart';

/// Traffic-light summary card for shift closing count results.
class ShiftUnmaskedResultCard extends StatelessWidget {
  final Map<String, dynamic> data;
  final bool isSwahili;

  const ShiftUnmaskedResultCard({
    super.key,
    required this.data,
    required this.isSwahili,
  });

  @override
  Widget build(BuildContext context) {
    final sw = isSwahili;
    final status = (data['status'] ?? '').toString();
    final isClean = status == 'ClosedClean';
    final tone = isClean ? TrafficLightTone.green : TrafficLightTone.red;
    final costLoss = (data['totalVarianceCostTzs'] as num?)?.toDouble() ?? 0;
    final retailLoss = (data['totalVarianceRetailTzs'] as num?)?.toDouble() ?? 0;
    final lines = (data['lines'] as List<dynamic>?) ?? [];

    return BarClassic.card(
      padding: const EdgeInsets.all(14),
      color: tone.background,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isClean ? Icons.check_circle_rounded : Icons.error_rounded,
                color: tone.foreground,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${data['shiftCode'] ?? ''} · ${isClean ? (sw ? 'Zamu Salama' : 'Shift Balanced') : (sw ? 'Kuna Upungufu' : 'Shortage Found')}',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: tone.foreground,
                  ),
                ),
              ),
              if (!isClean)
                Text(
                  '${BarClassic.tzs(costLoss)} / ${BarClassic.tzs(retailLoss)}',
                  style: AppTypography.tabularStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: tone.foreground,
                  ),
                ),
            ],
          ),
          if (lines.isNotEmpty) const SizedBox(height: 10),
          ...lines.map((l) {
            final m = l as Map<String, dynamic>;
            final v = (m['varianceUnits'] as num?)?.toDouble() ?? 0;
            final tol = m['withinTolerance'] == true;
            final rowTone = tol ? TrafficLightTone.green : TrafficLightTone.red;
            return Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${m['productName']}',
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: BarClassic.ink),
                    ),
                  ),
                  Text(
                    '${m['countedSealedUnits']} / ${m['expectedSealedUnits']}',
                    style: AppTypography.tabularStyle(fontSize: 12, color: BarClassic.muted),
                  ),
                  const SizedBox(width: 8),
                  MagiqueStatusBadge.trafficLight(
                    status: tol
                        ? (sw ? 'Sawa' : 'OK')
                        : '${v >= 0 ? '+' : ''}${v.toStringAsFixed(1)}',
                    tone: rowTone,
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}
