import 'package:flutter/material.dart';
import 'package:magique_core/core/localization/app_strings.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';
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
    final isSwahili = language == AppLanguage.swahili;
    final isBulk = asset.trackingType == AssetTrackingType.bulkQuantity;
    final isDamaged = asset.isUnderRepair;
    final tone = isDamaged
        ? TrafficLightTone.red
        : MagiqueStatusBadge.toneForStatus(asset.normalizedStatus);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardSurface,
        borderRadius: AppRadius.radiusLg,
        border: Border.all(
          color: isDamaged
              ? AppColors.dangerRed.withValues(alpha: 0.45)
              : AppColors.borderLight,
          width: isDamaged ? 1.5 : 1,
        ),
        boxShadow: AppShadows.card,
      ),
      child: Padding(
        padding: AppSpacing.paddingBase,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Icon-first Header Row: Category Icon + Tag + Traffic-Light Status
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: tone.background,
                    borderRadius: AppRadius.radiusMd,
                    border: Border.all(color: tone.foreground.withValues(alpha: 0.25)),
                  ),
                  child: Icon(_classIcon(asset.assetClass), size: 20, color: tone.foreground),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          AssetTagBadge(tag: asset.displayTag, fontSize: 11.5),
                          Text(
                            s.assetClassLabel(asset.assetClass),
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                MagiqueStatusBadge.trafficLight(
                  status: _localizedStatus(asset.normalizedStatus, s),
                  tone: tone,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),

            // Asset Name
            Text(
              asset.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: AppSpacing.xxs),

            // Serial / Quantity + Location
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
                        : '${asset.serialNumber} • ${asset.category}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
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
            if (asset.classAttributes.isNotEmpty && _formatClassAttributes(asset.classAttributes).isNotEmpty) ...[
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

            // Active Custody Pill
            if (asset.assignedTo != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
                decoration: BoxDecoration(
                  color: AppColors.warningAmberBg,
                  borderRadius: AppRadius.radiusSm,
                  border: Border.all(color: AppColors.warningAmber.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.person_pin, size: 14, color: AppColors.warningAmber),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        '${s.custodianPrefix(asset.assignedTo!)}${asset.currentProjectName != null ? " · ${asset.currentProjectName}" : ""}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // Damage Alert
            if (isDamaged) ...[
              const SizedBox(height: AppSpacing.sm),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
                decoration: BoxDecoration(
                  color: AppColors.dangerRedBg,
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

            const SizedBox(height: AppSpacing.sm),
            const Divider(color: AppColors.borderLight, height: 1),
            const SizedBox(height: AppSpacing.xs),

            // Bottom Actions & Value
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    formatTzs(asset.valueTzs),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.primaryBlue,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.history_rounded, size: 20, color: AppColors.textSecondary),
                      tooltip: s.tooltipAudit,
                      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                      onPressed: onViewAudit,
                    ),
                    IconButton(
                      icon: const Icon(Icons.print_outlined, size: 20, color: AppColors.textSecondary),
                      tooltip: s.tooltipPrint,
                      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                      onPressed: onPrintLabel,
                    ),
                    if (asset.isAvailableInStore) ...[
                      if (onQuickDispatch != null)
                        IconButton(
                          icon: const Icon(Icons.send_rounded, size: 20, color: AppColors.primaryBlue),
                          tooltip: s.tooltipQuickDispatch,
                          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                          onPressed: onQuickDispatch,
                        )
                      else if (onRequest != null) ...[
                        const SizedBox(width: 4),
                        SizedBox(
                          height: 48,
                          child: ElevatedButton.icon(
                            onPressed: onRequest,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primaryBlue,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                            ),
                            icon: const Icon(Icons.touch_app_rounded, size: 15),
                            label: Text(
                              isSwahili ? 'Omba' : 'Request',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                            ),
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

  String _localizedStatus(String normalized, AppStrings s) {
    final lower = normalized.trim().toLowerCase();
    if (lower == 'in store' || lower == 'available') return s.statusInStore;
    if (lower == 'at event' || lower == 'on location (gig)' || lower == 'in use') return s.statusAtEvent;
    if (lower == 'with staff' || lower == 'personal custody') return s.statusWithStaff;
    if (lower == 'in repair' ||
        lower == 'workshop repair' ||
        lower == 'maintenance' ||
        lower == 'damaged') {
      return s.statusInRepair;
    }
    if (lower == 'reserved' || lower == 'booked') {
      return s.isSwahili ? 'Imehifadhiwa' : 'Reserved';
    }
    if (lower == 'retired') {
      return s.isSwahili ? 'Imestaafu' : 'Retired';
    }
    return StatusBadge.formatStatusText(normalized);
  }

  IconData _classIcon(AssetClass ac) {
    switch (ac) {
      case AssetClass.all:
      case AssetClass.mediaAndProduction:
        return Icons.movie_creation_outlined;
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
    if (attrs.containsKey('plateNumber')) parts.add('${attrs['plateNumber']}');
    if (attrs.containsKey('mileageKm')) parts.add('${attrs['mileageKm']} km');
    if (attrs.containsKey('processor')) parts.add('${attrs['processor']}');
    if (attrs.containsKey('ram')) parts.add('${attrs['ram']}');
    if (attrs.containsKey('storage')) parts.add('${attrs['storage']}');
    if (attrs.containsKey('voltage')) parts.add('${attrs['voltage']}');
    if (attrs.containsKey('refrigerant')) parts.add('${attrs['refrigerant']}');
    if (attrs.containsKey('lensMount')) parts.add('${attrs['lensMount']}');
    if (attrs.containsKey('batchNumber')) parts.add('${attrs['batchNumber']}');
    if (attrs.containsKey('flightCase')) parts.add('${attrs['flightCase']}');
    return parts.join(' • ');
  }
}
