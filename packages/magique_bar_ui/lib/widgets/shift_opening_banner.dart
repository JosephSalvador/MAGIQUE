import 'package:flutter/material.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import '../bar_ui_kit.dart';

/// Banner notifying of Overnight Leakage or clean opening reconciliation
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

    return BarClassic.card(
      padding: const EdgeInsets.all(16),
      color: hasLeakage ? AppColors.dangerBg : AppColors.successBg,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            hasLeakage ? Icons.warning_amber_rounded : Icons.check_circle_outline_rounded,
            color: hasLeakage ? AppColors.dangerRed : AppColors.successGreen,
            size: 24,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hasLeakage
                      ? (sw ? 'TAHADHARI YA LEAKAGE: PENGO LA MZIGO USIKU' : 'OVERNIGHT SHORTAGE / LEAKAGE DETECTED')
                      : (sw ? 'SHIFT IMEFUNGULIWA SALAMA' : 'SHIFT OPENED CLEAN'),
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: hasLeakage ? AppColors.dangerRed : AppColors.successGreen,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  hasLeakage
                      ? (sw
                          ? 'Kuna upotevu wa chupa ${leakageUnits.abs().toStringAsFixed(1)} (Gharama: ${BarClassic.tzs(leakageCost)}) uliotokea usiku wakati bar imefungwa. Taarifa hii imerekodiwa kwa mmiliki na mkaguzi kabla ya kuanza kuhudumia.'
                          : 'Overnight variance of ${leakageUnits.abs().toStringAsFixed(1)} unit(s) (${BarClassic.tzs(leakageCost)}) occurred while bar was closed. This audit trail is logged to Group Owner & Auditor before sales start.')
                      : (sw
                          ? 'Hesabu ya asubuhi inalingana 100% na chupa zilizofungwa jana usiku. Chenji ya drooni imethibitishwa.'
                          : 'Morning physical count matches previous shift closing snapshot. Cash float confirmed.'),
                  style: const TextStyle(fontSize: 12, color: BarClassic.ink),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
