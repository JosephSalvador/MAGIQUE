import 'package:flutter/material.dart';
import 'package:magique_core/core/localization/app_strings.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/core/utils/responsive.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';

class AuditTimelineDialog extends StatelessWidget {
  final AssetItem asset;
  final AppLanguage language;

  const AuditTimelineDialog({
    super.key,
    required this.asset,
    this.language = AppLanguage.english,
  });

  static void show(BuildContext context, AssetItem asset, {AppLanguage language = AppLanguage.english}) {
    showDialog(
      context: context,
      builder: (ctx) => AuditTimelineDialog(asset: asset, language: language),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(language);
    final isSwahili = language == AppLanguage.swahili;
    final tone = MagiqueStatusBadge.toneForStatus(asset.normalizedStatus);

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: AppRadius.radiusXl),
      title: Row(
        children: [
          Container(
            padding: AppSpacing.paddingSm,
            decoration: BoxDecoration(
              color: AppColors.primaryBlueTint,
              borderRadius: AppRadius.radiusMd,
            ),
            child: const Icon(Icons.history_rounded, color: AppColors.primaryBlue, size: 20),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.auditDialogTitle(asset.displayTag),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                Text(
                  asset.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                ),
              ],
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: Responsive.dialogWidth(context, maxWidth: 480),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: AppSpacing.paddingMd,
              decoration: BoxDecoration(
                color: AppColors.subtleSurface,
                borderRadius: AppRadius.radiusMd,
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.auditBarcodeLabel, style: const TextStyle(fontSize: 9.5, color: AppColors.textMuted, fontWeight: FontWeight.w700)),
                      Text(asset.code, style: AppTheme.monospace.copyWith(fontSize: 12, fontWeight: FontWeight.w800)),
                    ],
                  ),
                  MagiqueStatusBadge.trafficLight(
                    status: asset.normalizedStatus,
                    tone: tone,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              isSwahili ? 'HISTORIA' : 'TIMELINE',
              style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: AppColors.textSecondary, letterSpacing: 0.8),
            ),
            const SizedBox(height: AppSpacing.md),
            _buildTimelineEntry(
              title: isSwahili ? 'Imesajiliwa' : 'Registered',
              actor: asset.businessUnitName,
              details: '${asset.serialNumber} • ${asset.officeLocation}',
              color: TrafficLightTone.green.foreground,
            ),
            if (asset.assignedTo != null)
              _buildTimelineEntry(
                title: isSwahili ? 'Imetolewa' : 'Checked Out',
                actor: asset.assignedTo!,
                details: asset.currentProjectName ?? (isSwahili ? 'Kwenye Kazi' : 'At Event'),
                color: TrafficLightTone.amber.foreground,
              ),
            if (asset.damagePendingAssessment || asset.isUnderRepair)
              _buildTimelineEntry(
                title: isSwahili ? 'Matengenezo' : 'In Repair',
                actor: isSwahili ? 'Fundi' : 'Workshop',
                details: asset.pendingRepairNotes ?? s.repairPendingNote,
                color: TrafficLightTone.red.foreground,
                isLast: true,
              ),
          ],
        ),
      ),
      actions: [
        SizedBox(
          height: 48,
          child: TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(s.btnClose),
          ),
        ),
      ],
    );
  }

  Widget _buildTimelineEntry({
    required String title,
    required String actor,
    required String details,
    required Color color,
    bool isLast = false,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color,
              ),
              child: const Icon(Icons.check, size: 9, color: Colors.white),
            ),
            if (!isLast)
              Container(
                width: 2,
                height: 30,
                color: AppColors.borderLight,
              ),
          ],
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
              Text(actor, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.primaryBlue)),
              Text(details, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
              const SizedBox(height: AppSpacing.sm),
            ],
          ),
        ),
      ],
    );
  }
}
