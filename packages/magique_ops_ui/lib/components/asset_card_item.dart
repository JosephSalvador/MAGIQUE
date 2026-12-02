import 'package:flutter/material.dart';
import 'package:magique_core/core/localization/app_strings.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/shared/widgets/common_widgets.dart';

class AssetCardItem extends StatelessWidget {
  final AssetItem asset;
  final VoidCallback onPrintLabel;
  final VoidCallback? onQuickDispatch;
  final VoidCallback? onRequest;
  final VoidCallback onViewAudit;
  final AppLanguage language;

  const AssetCardItem({
    super.key,
    required this.asset,
    required this.onPrintLabel,
    this.onQuickDispatch,
    this.onRequest,
    required this.onViewAudit,
    this.language = AppLanguage.english,
  });

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(language);
    final isBulk = asset.trackingType == AssetTrackingType.bulkQuantity;
    final isDamaged = asset.isUnderRepair;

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
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Row: Short Tag, Asset Class Badge & Status Badge
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xxs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      AssetTagBadge(tag: asset.displayTag, fontSize: 11.5),
                      Container(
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
                    ],
                  ),
                  StatusBadge(status: asset.normalizedStatus),
                ],
              ),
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
                        ? '${s.bulkItemBadge} • ${asset.computedAvailableQuantity}/${asset.totalQuantity}'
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
                    (asset.storageLocationNote != null && asset.storageLocationNote!.trim().isNotEmpty)
                        ? '${asset.officeLocation} (${asset.storageLocationNote})'
                        : asset.officeLocation,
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

            const SizedBox(height: AppSpacing.md),
            const Divider(color: AppColors.borderLight, height: 1),
            const SizedBox(height: AppSpacing.sm),

            // Bottom Actions & Valuation
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        formatTzs(asset.valueTzs),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.primaryBlue,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (asset.currentBookValueTzs < asset.valueTzs)
                        Text(
                          '${s.bookValueLabel}: ${formatTzs(asset.currentBookValueTzs)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.history_rounded, size: 18, color: AppColors.textSecondary),
                      tooltip: s.tooltipAudit,
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.all(4),
                      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                      onPressed: onViewAudit,
                    ),
                    IconButton(
                      icon: const Icon(Icons.print_outlined, size: 18, color: AppColors.textSecondary),
                      tooltip: s.tooltipPrint,
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.all(4),
                      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                      onPressed: onPrintLabel,
                    ),
                    if (asset.isAvailableInStore) ...[
                      if (onQuickDispatch != null)
                        IconButton(
                          icon: const Icon(Icons.send_rounded, size: 18, color: AppColors.primaryBlue),
                          tooltip: s.tooltipQuickDispatch,
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.all(4),
                          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                          onPressed: onQuickDispatch,
                        )
                      else if (onRequest != null) ...[
                        const SizedBox(width: 4),
                        ElevatedButton.icon(
                          onPressed: onRequest,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primaryBlue,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                            visualDensity: VisualDensity.compact,
                          ),
                          icon: const Icon(Icons.touch_app_rounded, size: 13),
                          label: Text(
                            language == AppLanguage.swahili ? 'Omba' : 'Request',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ],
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
