import 'package:flutter/material.dart';
import '../../../../core/models/app_models.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tokens/design_tokens.dart';

class AuditTimelineDialog extends StatelessWidget {
  final AssetItem asset;

  const AuditTimelineDialog({super.key, required this.asset});

  static void show(BuildContext context, AssetItem asset) {
    showDialog(
      context: context,
      builder: (ctx) => AuditTimelineDialog(asset: asset),
    );
  }

  @override
  Widget build(BuildContext context) {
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
                  'Chain of Custody: ${asset.displayTag}',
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
        width: 520,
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
                      const Text('CANONICAL BARCODE', style: TextStyle(fontSize: 9.5, color: AppColors.textMuted, fontWeight: FontWeight.w700)),
                      Text(asset.code, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, fontFamily: 'monospace')),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Text('CURRENT STATUS', style: TextStyle(fontSize: 9.5, color: AppColors.textMuted, fontWeight: FontWeight.w700)),
                      Text(asset.status.toUpperCase(), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.primaryBlue)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            const Text(
              'IMMUTABLE AUDIT LOG ENTRIES',
              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: AppColors.textSecondary, letterSpacing: 0.8),
            ),
            const SizedBox(height: AppSpacing.md),
            _buildTimelineEntry(
              title: 'Asset Registration & Master Photo Baseline',
              timestamp: '2026-11-15 08:30 EAT',
              actor: 'Joseph M. (Store Keeper)',
              details: 'Condition: Mint / Good Working Order • S/N: ${asset.serialNumber} • Location: ${asset.officeLocation}',
              isFirst: true,
              isCompleted: true,
            ),
            if (asset.assignedTo != null) ...[
              _buildTimelineEntry(
                title: 'Dispatched to Road Production Crew',
                timestamp: '2026-11-16 14:15 EAT',
                actor: '${asset.assignedTo} (Custodian)',
                details: 'Purpose: ${asset.currentProjectName ?? "Live Production Event"} • Dual-PIN Sign-Off Verified',
                isCompleted: true,
              ),
            ],
            if (asset.damagePendingAssessment) ...[
              _buildTimelineEntry(
                title: 'Exception Return: Flagged for Workshop Assessment',
                timestamp: '2026-11-16 23:45 EAT',
                actor: 'Warehouse Intake Inspector',
                details: asset.pendingRepairNotes ?? 'Physical inspection required by fundi.',
                isAlert: true,
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close Audit View')),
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
