import 'package:flutter/material.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/models/app_models.dart';
import '../../../../core/state/app_state.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tokens/design_tokens.dart';
import '../../../../shared/design_system/magique_ui_components.dart';
import '../../../../shared/widgets/common_widgets.dart';
import 'audit_timeline_dialog.dart';

class AssetDetailDrawer {
  static Future<void> show(
    BuildContext context, {
    required AssetItem asset,
    required AppLanguage language,
    required VoidCallback onPrintLabel,
    VoidCallback? onQuickDispatch,
    VoidCallback? onRequest,
  }) {
    final s = AppStrings.of(language);
    final isSwahili = language == AppLanguage.swahili;
    final canDispatch = onQuickDispatch != null && asset.isAvailableInStore;

    return MagiqueDetailDrawer.show(
      context,
      title: asset.name,
      subtitle: '${asset.displayTag} · ${asset.category}',
      icon: Icons.inventory_2_rounded,
      iconColor: AppColors.primaryBlue,
      badge: StatusBadge(status: asset.normalizedStatus),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Financial & Stock Quick Strip
          Row(
            children: [
              Expanded(
                child: _MetricTile(
                  label: isSwahili ? 'THAMANI (TZS)' : 'PURCHASE VALUE',
                  value: formatTzs(asset.valueTzs),
                  valueColor: AppColors.textPrimary,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _MetricTile(
                  label: isSwahili ? 'THAMANI SASA' : 'BOOK VALUE',
                  value: formatTzs(asset.currentBookValueTzs),
                  valueColor: AppColors.primaryBlue,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _MetricTile(
                  label: isSwahili ? 'STOO' : 'AVAILABLE',
                  value: '${asset.computedAvailableQuantity} / ${asset.totalQuantity}',
                  valueColor: asset.computedAvailableQuantity > 0 ? AppColors.successGreen : AppColors.dangerRed,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),

          // Identification & Custody
          MagiqueDetailSection(
            title: isSwahili ? 'Utambulisho na Umiliki' : 'Identification & Custody',
            children: [
              MagiqueDetailKeyValueRow(
                label: s.auditBarcodeLabel,
                value: asset.code,
                isTabular: true,
              ),
              MagiqueDetailKeyValueRow(
                label: isSwahili ? 'Namba ya Stika' : 'Short Tag',
                value: asset.displayTag,
                isTabular: true,
                valueColor: AppColors.primaryBlue,
              ),
              MagiqueDetailKeyValueRow(
                label: isSwahili ? 'Serial Number' : 'Serial Number',
                value: asset.isBulk ? s.bulkItemBadge : asset.serialNumber,
                isTabular: !asset.isBulk,
              ),
              MagiqueDetailKeyValueRow(
                label: isSwahili ? 'Kundi la Kifaa' : 'Asset Class',
                value: s.assetClassLabel(asset.assetClass),
              ),
              MagiqueDetailKeyValueRow(
                label: isSwahili ? 'Kampuni / Tawi' : 'Business Unit',
                value: asset.businessUnitName,
              ),
              MagiqueDetailKeyValueRow(
                label: isSwahili ? 'Ofisi / Stoo' : 'Office Location',
                value: asset.storageLocationNote != null && asset.storageLocationNote!.isNotEmpty
                    ? '${asset.officeLocation} (${asset.storageLocationNote})'
                    : asset.officeLocation,
              ),
              MagiqueDetailKeyValueRow(
                label: s.colCustodian,
                value: asset.assignedTo != null
                    ? '${asset.assignedTo}${asset.currentProjectName != null ? " · ${asset.currentProjectName}" : ""}'
                    : s.inStoreStatus,
                valueColor: asset.assignedTo != null ? AppColors.primaryBlue : AppColors.textMuted,
                showDivider: false,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),

          // Financial & Depreciation Metadata
          MagiqueDetailSection(
            title: isSwahili ? 'Mchanganuo wa Thamani & Uchakavu' : 'Valuation & Wear Breakdown',
            children: [
              MagiqueDetailKeyValueRow(
                label: isSwahili ? 'Gharama ya Kununua' : 'Original Purchase Cost',
                value: formatTzs(asset.valueTzs),
                isTabular: true,
              ),
              MagiqueDetailKeyValueRow(
                label: isSwahili ? 'Muda wa Matumizi (Useful Life)' : 'Useful Lifespan',
                value: isSwahili ? '${asset.usefulLifeMonths} Miezi' : '${asset.usefulLifeMonths} Months',
                isTabular: true,
              ),
              MagiqueDetailKeyValueRow(
                label: isSwahili ? 'Kiwango cha Uchakavu / Mwezi' : 'Monthly Wear Rate',
                value: formatTzs(asset.monthlyDepreciationTzs),
                isTabular: true,
              ),
              MagiqueDetailKeyValueRow(
                label: isSwahili ? 'Thamani Halisi ya Sasa' : 'Current Book Value',
                value: formatTzs(asset.currentBookValueTzs),
                isTabular: true,
                valueColor: AppColors.primaryBlue,
              ),
              MagiqueDetailKeyValueRow(
                label: isSwahili ? 'Njia ya Hesabu' : 'Calculation Method',
                value: _formatDepreciation(asset.depreciationMethod),
                showDivider: false,
              ),
              const SizedBox(height: AppSpacing.sm),
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.primaryBlueTint.withValues(alpha: 0.35),
                  borderRadius: AppRadius.radiusMd,
                  border: Border.all(color: AppColors.primaryBlue.withValues(alpha: 0.2)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.info_outline_rounded, size: 16, color: AppColors.primaryBlue),
                        const SizedBox(width: 6),
                        Text(
                          isSwahili ? 'Vigezo vya Thamani ya Sasa' : 'Valuation Criteria Explained',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.primaryBlueDark),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      isSwahili
                          ? 'Kifaa hiki kilinunuliwa kwa ${formatTzs(asset.valueTzs)}. Thamani yake hupungua kwa ${formatTzs(asset.monthlyDepreciationTzs)} kila mwezi kulingana na muda wa huduma (${asset.usefulLifeMonths} miezi). Thamani yake ya sasa kwenye vitabu vya kampuni ni ${formatTzs(asset.currentBookValueTzs)}.'
                          : 'Purchased for ${formatTzs(asset.valueTzs)}. Depreciates by ${formatTzs(asset.monthlyDepreciationTzs)}/month over ${asset.usefulLifeMonths} months of useful life. Resulting current company book value is ${formatTzs(asset.currentBookValueTzs)}.',
                      style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary, height: 1.4),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),

          // Embedded Movement / Audit Timeline
          MagiqueDetailSection(
            title: s.auditTimelineHeader,
            children: [
              _DrawerTimelineItem(
                title: isSwahili ? 'Kusajiliwa Kifaa Stoo' : 'Initial Store Registration',
                timestamp: '2026-11-15 08:30 EAT',
                actor: isSwahili ? 'Joseph M. (Mweka Stoo)' : 'Joseph M. (Storekeeper)',
                details: isSwahili
                    ? 'Serial #: ${asset.serialNumber} · ${asset.officeLocation}'
                    : 'S/N: ${asset.serialNumber} · ${asset.officeLocation}',
                dotColor: AppColors.successGreen,
                showConnector: asset.assignedTo != null || asset.damagePendingAssessment,
              ),
              if (asset.assignedTo != null)
                _DrawerTimelineItem(
                  title: isSwahili ? 'Kutolewa Kwenda Kazini' : 'Issued Out for Job',
                  timestamp: '2026-11-16 14:15 EAT',
                  actor: asset.assignedTo!,
                  details:
                      '${isSwahili ? "Kazi" : "Job"}: ${asset.currentProjectName ?? (isSwahili ? "Kazi ya Nje" : "Field Job")} · ${isSwahili ? "PIN Imethibitishwa" : "PIN Verified"}',
                  dotColor: AppColors.primaryBlue,
                  showConnector: asset.damagePendingAssessment,
                ),
              if (asset.damagePendingAssessment)
                _DrawerTimelineItem(
                  title: isSwahili ? 'Kimerudi Kibovu: Kwa Fundi' : 'Returned Damaged: Fundi Queue',
                  timestamp: '2026-11-16 23:45 EAT',
                  actor: isSwahili ? 'Mkaguzi wa Stoo' : 'Store Inspector',
                  details: asset.pendingRepairNotes ?? s.repairPendingNote,
                  dotColor: AppColors.dangerRed,
                  showConnector: false,
                ),
            ],
          ),
        ],
      ),
      footerActions: [
        OutlinedButton.icon(
          onPressed: () {
            Navigator.of(context).pop();
            AuditTimelineDialog.show(context, asset, language: language);
          },
          icon: const Icon(Icons.history_rounded, size: 16),
          label: Text(s.tooltipAudit, style: const TextStyle(fontSize: 12)),
        ),
        OutlinedButton.icon(
          onPressed: () {
            Navigator.of(context).pop();
            onPrintLabel();
          },
          icon: const Icon(Icons.print_outlined, size: 16),
          label: Text(s.tooltipPrint, style: const TextStyle(fontSize: 12)),
        ),
        if (canDispatch)
          ElevatedButton.icon(
            onPressed: () {
              Navigator.of(context).pop();
              onQuickDispatch();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryBlue,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.send_rounded, size: 15),
            label: Text(s.tooltipQuickDispatch, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
          )
        else if (onRequest != null && asset.isAvailableInStore)
          ElevatedButton.icon(
            onPressed: () {
              Navigator.of(context).pop();
              onRequest();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryBlue,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.touch_app_rounded, size: 15),
            label: Text(
              isSwahili ? 'Omba Kifaa Hiki' : 'Request Equipment',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
      ],
    );
  }

  static String _formatDepreciation(DepreciationMethod method) {
    switch (method) {
      case DepreciationMethod.straightLine:
        return 'Straight-Line';
      case DepreciationMethod.decliningBalance:
        return 'Declining Balance';
      case DepreciationMethod.unitsOfUsage:
        return 'Units of Usage';
      case DepreciationMethod.none:
        return 'Non-Depreciable';
    }
  }
}

class _MetricTile extends StatelessWidget {
  final String label;
  final String value;
  final Color valueColor;

  const _MetricTile({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: AppSpacing.paddingMd,
      decoration: BoxDecoration(
        color: AppColors.subtleSurface,
        borderRadius: AppRadius.radiusMd,
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              color: AppColors.textMuted,
              letterSpacing: 0.6,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: AppTypography.tabularStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: valueColor,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _DrawerTimelineItem extends StatelessWidget {
  final String title;
  final String timestamp;
  final String actor;
  final String details;
  final Color dotColor;
  final bool showConnector;

  const _DrawerTimelineItem({
    required this.title,
    required this.timestamp,
    required this.actor,
    required this.details,
    required this.dotColor,
    required this.showConnector,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Container(
              width: 12,
              height: 12,
              margin: const EdgeInsets.only(top: 3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: dotColor,
              ),
            ),
            if (showConnector)
              Container(
                width: 1.5,
                height: 36,
                color: AppColors.borderLight,
              ),
          ],
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: showConnector ? AppSpacing.sm : 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                      ),
                    ),
                    Text(
                      timestamp,
                      style: AppTypography.tabularStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  actor,
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.primaryBlue),
                ),
                Text(
                  details,
                  style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
