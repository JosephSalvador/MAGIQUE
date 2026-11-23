import 'package:flutter/material.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/models/app_models.dart';
import '../../../../core/state/app_state.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tokens/design_tokens.dart';
import '../../../../shared/widgets/common_widgets.dart';

class AssetCardItem extends StatelessWidget {
  final AssetItem asset;
  final VoidCallback onPrintLabel;
  final VoidCallback? onQuickDispatch;
  final VoidCallback onViewAudit;
  final AppLanguage language;

  const AssetCardItem({
    super.key,
    required this.asset,
    required this.onPrintLabel,
    this.onQuickDispatch,
    required this.onViewAudit,
    this.language = AppLanguage.english,
  });

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(language);
    final isBulk = asset.trackingType == AssetTrackingType.bulkQuantity;
    final isDamaged = asset.damagePendingAssessment || asset.status == 'AtWorkshopRepair';

    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardSurface,
        borderRadius: AppRadius.radiusLg,
        border: Border.all(
          color: isDamaged ? AppColors.dangerRed.withValues(alpha: 0.4) : AppColors.borderLight,
          width: isDamaged ? 1.5 : 1,
        ),
        boxShadow: AppShadows.card,
      ),
      child: Padding(
        padding: AppSpacing.paddingBase,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Row: Short Tag, Asset Class Badge & Status Badge
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xxs + 1),
                        decoration: BoxDecoration(
                          color: AppColors.primaryBlueTint,
                          borderRadius: AppRadius.radiusXs,
                          border: Border.all(color: AppColors.primaryBlue.withValues(alpha: 0.3)),
                        ),
                        child: Text(
                          asset.displayTag,
                          style: const TextStyle(
                            color: AppColors.primaryBlue,
                            fontWeight: FontWeight.w900,
                            fontSize: 12,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.subtleSurface,
                            borderRadius: AppRadius.radiusXs,
                            border: Border.all(color: AppColors.borderLight),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(_classIcon(asset.assetClass), size: 10, color: AppColors.textSecondary),
                              const SizedBox(width: 3),
                              Flexible(
                                child: Text(
                                  s.assetClassLabel(asset.assetClass),
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                StatusBadge(status: asset.status),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),

            // Asset Title
            Text(
              asset.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: AppSpacing.xxs),

            // Metadata / Serial
            Row(
              children: [
                Icon(
                  isBulk ? Icons.inventory_2_outlined : Icons.qr_code_2_rounded,
                  size: 13,
                  color: AppColors.textMuted,
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    isBulk
                        ? '${s.bulkItemBadge} • ${asset.availableQuantity}/${asset.totalQuantity}'
                        : 'S/N: ${asset.serialNumber} • ${asset.category}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),

            // Location
            Row(
              children: [
                const Icon(Icons.location_on_outlined, size: 13, color: AppColors.textMuted),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    '${asset.officeLocation} (${asset.storageLocationNote ?? (language == AppLanguage.swahili ? "Stoo" : "Store")})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                  ),
                ),
              ],
            ),

            // Class-Specific Dynamic Attributes Pill
            if (asset.classAttributes.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xs),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.subtleSurface,
                  borderRadius: AppRadius.radiusXs,
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Text(
                  _formatClassAttributes(asset.classAttributes),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.primaryBlue),
                ),
              ),
            ],

            // Active Custody Banner (if checked out)
            if (asset.assignedTo != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
                decoration: BoxDecoration(
                  color: AppColors.subtleSurface,
                  borderRadius: AppRadius.radiusSm,
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.person_pin, size: 14, color: AppColors.primaryBlue),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        '${s.custodianPrefix(asset.assignedTo!)}${asset.currentProjectName != null ? " [${asset.currentProjectName}]" : ""}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // Damage Alert (if damaged)
            if (isDamaged) ...[
              const SizedBox(height: AppSpacing.sm),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
                decoration: BoxDecoration(
                  color: AppColors.dangerBg,
                  borderRadius: AppRadius.radiusSm,
                ),
                child: Row(
                  children: [
                    const Icon(Icons.report_problem_outlined, size: 14, color: AppColors.dangerRed),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        asset.pendingRepairNotes ?? s.repairPendingNote,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.dangerRed,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const Spacer(),
            const Divider(color: AppColors.borderLight, height: 1),
            const SizedBox(height: AppSpacing.sm),

            // Bottom Actions & Valuation
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      formatTzs(asset.valueTzs),
                      style: const TextStyle(
                        color: AppColors.primaryBlue,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (asset.currentBookValueTzs < asset.valueTzs)
                      Text(
                        '${s.bookValueLabel}: ${formatTzs(asset.currentBookValueTzs)}',
                        style: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.history_rounded, size: 18, color: AppColors.textSecondary),
                      tooltip: s.tooltipAudit,
                      onPressed: onViewAudit,
                    ),
                    IconButton(
                      icon: const Icon(Icons.print_outlined, size: 18, color: AppColors.textSecondary),
                      tooltip: s.tooltipPrint,
                      onPressed: onPrintLabel,
                    ),
                    if (asset.availableQuantity > 0 && onQuickDispatch != null)
                      IconButton(
                        icon: const Icon(Icons.send_rounded, size: 18, color: AppColors.primaryBlue),
                        tooltip: s.tooltipQuickDispatch,
                        onPressed: onQuickDispatch,
                      ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  IconData _classIcon(AssetClass ac) {
    switch (ac) {
      case AssetClass.all:
      case AssetClass.mediaAndProduction:
        return Icons.videocam_rounded;
      case AssetClass.itAndOffice:
        return Icons.laptop_mac_rounded;
      case AssetClass.hospitalityAndMachinery:
        return Icons.precision_manufacturing_rounded;
      case AssetClass.vehiclesAndFleet:
        return Icons.directions_car_rounded;
      case AssetClass.bulkAndConsumables:
        return Icons.inventory_2_rounded;
    }
  }

  String _formatClassAttributes(Map<String, dynamic> attrs) {
    final parts = <String>[];
    if (attrs.containsKey('plateNumber')) parts.add('Plate: ${attrs['plateNumber']}');
    if (attrs.containsKey('mileageKm')) parts.add('${attrs['mileageKm']} km');
    if (attrs.containsKey('processor')) parts.add('${attrs['processor']}');
    if (attrs.containsKey('ram')) parts.add('RAM: ${attrs['ram']}');
    if (attrs.containsKey('storage')) parts.add('${attrs['storage']}');
    if (attrs.containsKey('voltage')) parts.add('${attrs['voltage']}');
    if (attrs.containsKey('refrigerant')) parts.add('Gas: ${attrs['refrigerant']}');
    if (attrs.containsKey('lensMount')) parts.add('Mount: ${attrs['lensMount']}');
    if (attrs.containsKey('batchNumber')) parts.add('Batch: ${attrs['batchNumber']}');
    if (attrs.containsKey('flightCase')) parts.add('Case: ${attrs['flightCase']}');
    return parts.join(' • ');
  }
}
