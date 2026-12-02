import 'package:flutter/material.dart';
import 'package:magique_core/core/localization/app_strings.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/core/utils/responsive.dart';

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
            child: const Icon(Icons.verified_user_outlined, color: AppColors.primaryBlue, size: 20),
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
        width: Responsive.dialogWidth(context, maxWidth: 520),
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
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(s.auditCurrentStatusLabel, style: const TextStyle(fontSize: 9.5, color: AppColors.textMuted, fontWeight: FontWeight.w700)),
                      Text(asset.status.toUpperCase(), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.primaryBlue)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              s.auditTimelineHeader,
              style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: AppColors.textSecondary, letterSpacing: 0.8),
            ),
            const SizedBox(height: AppSpacing.md),
            _buildTimelineEntry(
              title: isSwahili ? 'Kusajiliwa Kifaa Stoo' : 'Initial Store Registration',
              timestamp: '2026-11-15 08:30 EAT',
              actor: isSwahili ? 'Joseph M. (Mweka Stoo)' : 'Joseph M. (Storekeeper)',
              details: isSwahili
                  ? 'Hali: Kizima / Kinafanya kazi vizuri • Serial #: ${asset.serialNumber} • Mahali: ${asset.officeLocation}'
                  : 'Condition: Good working order • S/N: ${asset.serialNumber} • Location: ${asset.officeLocation}',
              isFirst: true,
              isCompleted: true,
            ),
            if (asset.assignedTo != null) ...[
              _buildTimelineEntry(
                title: isSwahili ? 'Kutolewa Kwenda Kazini' : 'Issued Out for Job',
                timestamp: '2026-11-16 14:15 EAT',
                actor: '${asset.assignedTo} (${isSwahili ? "Mbeba Kifaa" : "Recipient"})',
                details: '${isSwahili ? "Kazi" : "Job"}: ${asset.currentProjectName ?? (isSwahili ? "Kazi ya Nje" : "Field Job")} • ${isSwahili ? "Imethibitishwa kwa PIN" : "PIN Confirmed"}',
                isCompleted: true,
              ),
            ],
            if (asset.damagePendingAssessment) ...[
              _buildTimelineEntry(
                title: isSwahili ? 'Kimerudi Kibovu: Kimepelekwa kwa Fundi' : 'Returned Damaged: Sent to Fundi',
                timestamp: '2026-11-16 23:45 EAT',
                actor: isSwahili ? 'Mkaguzi wa Stoo' : 'Store Inspector',
                details: asset.pendingRepairNotes ?? (isSwahili ? 'Kinangoja fundi akague na kutoa gharama.' : 'Awaiting fundi assessment and receipt.'),
                isAlert: true,
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(s.btnClose)),
      ],
    );
  }

  Widget _buildTimelineEntry({
    required String title,
    required String timestamp,
    required String actor,
    required String details,
    bool isFirst = false,
    bool isCompleted = false,
    bool isAlert = false,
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
                color: isAlert
                    ? AppColors.dangerRed
                    : isCompleted
                        ? AppColors.successGreen
                        : AppColors.primaryBlue,
              ),
              child: const Icon(Icons.check, size: 9, color: Colors.white),
            ),
            Container(
              width: 2,
              height: 36,
              color: AppColors.borderLight,
            ),
          ],
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                  Text(timestamp, style: const TextStyle(fontSize: 10, color: AppColors.textMuted)),
                ],
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text('Actor: $actor', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.primaryBlue)),
              Text(details, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
              const SizedBox(height: AppSpacing.sm),
            ],
          ),
        ),
      ],
    );
  }
}
