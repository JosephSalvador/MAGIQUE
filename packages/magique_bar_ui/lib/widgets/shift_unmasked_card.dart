import 'package:flutter/material.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import '../bar_ui_kit.dart';

/// Card showing the unmasked theoretical expected vs counted stock variance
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
    final costLoss = (data['totalVarianceCostTzs'] as num?)?.toDouble() ?? 0;
    final retailLoss = (data['totalVarianceRetailTzs'] as num?)?.toDouble() ?? 0;
    final lines = (data['lines'] as List<dynamic>?) ?? [];

    return BarClassic.card(
      padding: const EdgeInsets.all(16),
      color: isClean ? AppColors.successBg : AppColors.dangerBg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${data['shiftCode']} · ${isClean ? (sw ? 'SHIFT SAFI' : 'CLEAN CLOSURE') : (sw ? 'UPUNGUFU UMEGUNDULIKA' : 'SHORTAGE DETECTED')}',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: isClean ? AppColors.successGreen : AppColors.dangerRed,
                ),
              ),
              if (!isClean)
                Text(
                  'Cost: ${BarClassic.tzs(costLoss)} · Retail: ${BarClassic.tzs(retailLoss)}',
                  style: AppTypography.tabularStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.dangerRed,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          ...lines.map((l) {
            final m = l as Map<String, dynamic>;
            final v = (m['varianceUnits'] as num?)?.toDouble() ?? 0;
            final tol = m['withinTolerance'] == true;
            return Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '${m['productName']}: Expected ${m['expectedSealedUnits']} (+${((m['expectedOpenFraction'] as num? ?? 0) * 100).round()}%)  vs  Counted ${m['countedSealedUnits']} (+${((m['countedOpenFraction'] as num? ?? 0) * 100).round()}%)  →  Δ ${v.toStringAsFixed(2)} ${tol ? '(OK)' : '(FLAGGED)'}',
                style: const TextStyle(fontSize: 12, color: BarClassic.ink),
              ),
            );
          }),
        ],
      ),
    );
  }
}
