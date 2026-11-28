import 'package:flutter/material.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/services/csv_export_service.dart';
import '../../../../core/state/app_state.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tokens/design_tokens.dart';
import '../../../../core/utils/responsive.dart';
import '../../../../shared/widgets/common_widgets.dart';
import '../../../../shared/widgets/top_header_bar.dart';

class HoldingPortfolioTab extends StatelessWidget {
  final AppState state;

  const HoldingPortfolioTab({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(state.currentLanguage);
    final double totalHoldingValue = state.assets.fold(0.0, (acc, a) => acc + a.valueTzs);
    final double totalBookValue = state.assets.fold(0.0, (acc, a) => acc + a.currentBookValueTzs);
    final double totalMonthlyDepreciation = state.assets.fold(0.0, (acc, a) => acc + a.monthlyDepreciationTzs);
    final int totalHoldingAssets = state.assets.length;
    final int inFieldCount = state.assets.where((a) => a.availableQuantity < a.totalQuantity).length;
    final int repairCount = state.assets.where((a) => a.damagePendingAssessment || a.status == 'Workshop Repair').length;
    final int serviceDueCount = state.assets.where((a) => a.isServiceDue).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Executive KPI Metrics
        ResponsiveGrid(
          desktopColumns: 3,
          tabletColumns: 2,
          mobileColumns: 1,
          spacing: AppSpacing.base,
          runSpacing: AppSpacing.base,
          children: [
            KpiMetricCard(
              icon: Icons.account_balance_outlined,
              iconColor: AppColors.primaryBlue,
              iconBg: AppColors.primaryBlueTint,
              label: s.kpiTotalValue,
              value: formatTzs(totalHoldingValue),
              subtitle: 'Historical Acquisition Cost',
            ),
            KpiMetricCard(
              icon: Icons.auto_graph_rounded,
              iconColor: AppColors.tealAccent,
              iconBg: AppColors.tealTint,
              label: 'Current Total Value',
              value: formatTzs(totalBookValue),
              subtitle: 'Current Worth (After Usage Wear)',
            ),
            KpiMetricCard(
              icon: Icons.trending_down_rounded,
              iconColor: AppColors.purpleAccent,
              iconBg: AppColors.purpleTint,
              label: 'Monthly Depreciation Run-Rate',
              value: formatTzs(totalMonthlyDepreciation),
              subtitle: 'P&L Monthly Amortization Charge',
            ),
            KpiMetricCard(
              icon: Icons.inventory_2_outlined,
              iconColor: AppColors.cyanAccent,
              iconBg: AppColors.primaryBlueTint,
              label: s.kpiTotalCount,
              value: '$totalHoldingAssets Items',
              subtitle: s.kpiTotalCountSub,
            ),
            KpiMetricCard(
              icon: Icons.local_shipping_outlined,
              iconColor: AppColors.warningAmber,
              iconBg: AppColors.warningBg,
              label: s.kpiInField,
              value: '$inFieldCount In Custody',
              subtitle: s.kpiInFieldSub,
            ),
            KpiMetricCard(
              icon: Icons.build_circle_outlined,
              iconColor: (repairCount > 0 || serviceDueCount > 0) ? AppColors.dangerRed : AppColors.successGreen,
              iconBg: (repairCount > 0 || serviceDueCount > 0) ? AppColors.dangerBg : AppColors.successBg,
              label: 'Maintenance & Service Status',
              value: serviceDueCount > 0 ? '$serviceDueCount Service Due · $repairCount In Repair' : (repairCount > 0 ? '$repairCount Flagged' : 'All Healthy'),
              subtitle: (repairCount > 0 || serviceDueCount > 0) ? s.kpiInRepairSubAlert : s.kpiInRepairSubOk,
              subtitleColor: (repairCount > 0 || serviceDueCount > 0) ? AppColors.dangerRed : AppColors.successGreen,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),

        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.sm,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.subsidiariesTitle,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (state.selectedBusinessUnitId != null) ...[
                  const SizedBox(height: 2),
                  InkWell(
                    onTap: () => state.selectBusinessUnit(null),
                    child: Text(
                      state.isSwahili
                          ? '← Onyesha makampuni yote (Holding Overview)'
                          : '← Return to consolidated holding view',
                      style: const TextStyle(color: AppColors.primaryBlue, fontSize: 11.5, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ],
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () {
                    final timestamp = DateTime.now().toIso8601String().split('T').first;
                    CsvExportService.downloadFixedAssetRegisterCsv(
                      state.assets,
                      'Magique_Group_Asset_Register_$timestamp.csv',
                    );
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Exported Company Asset Inventory List!'),
                        backgroundColor: AppColors.successGreen,
                      ),
                    );
                  },
                  icon: const Icon(Icons.table_chart_rounded, size: 16, color: AppColors.tealAccent),
                  label: const Text('Export Inventory List (Excel)'),
                ),
                OutlinedButton.icon(
                  onPressed: () => showRegisterCompanyDialog(context, state),
                  icon: const Icon(Icons.add_business_rounded, size: 16, color: AppColors.primaryBlue),
                  label: Text(s.btnRegisterNewCompany),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),

        // Subsidiaries Grid
        ResponsiveGrid(
          desktopColumns: 3,
          tabletColumns: 1,
          mobileColumns: 1,
          spacing: AppSpacing.base,
          runSpacing: AppSpacing.base,
          children: state.businessUnits.map((bu) {
            final buAssets = state.assets.where((a) => a.businessUnitId == bu.id).toList();
            final double buTotalVal = buAssets.fold(0.0, (acc, a) => acc + a.valueTzs);
            final bool isSelected = state.selectedBusinessUnitId == bu.id;

            return InkWell(
              onTap: () {
                if (state.selectedBusinessUnitId == bu.id) {
                  state.selectBusinessUnit(null);
                } else {
                  state.selectBusinessUnit(bu.id);
                }
              },
              borderRadius: AppRadius.radiusLg,
              child: Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: AppRadius.radiusLg,
                  side: BorderSide(
                    color: isSelected ? AppColors.primaryBlue : AppColors.borderLight,
                    width: isSelected ? 2 : 1,
                  ),
                ),
                child: Padding(
                  padding: AppSpacing.paddingLg,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xxs + 1),
                            decoration: BoxDecoration(
                              color: AppColors.primaryBlueTint,
                              borderRadius: AppRadius.radiusXs,
                            ),
                            child: Text(
                              bu.code,
                              style: const TextStyle(
                                color: AppColors.primaryBlue,
                                fontWeight: FontWeight.w800,
                                fontSize: 11,
                              ),
                            ),
                          ),
                          if (isSelected)
                            const Icon(Icons.check_circle, color: AppColors.primaryBlue, size: 18),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        bu.name,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        'Location: ${bu.officeLocation}',
                        style: const TextStyle(color: AppColors.textMuted, fontSize: 11.5),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      const Divider(color: AppColors.borderLight, height: 1),
                      const SizedBox(height: AppSpacing.md),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Catalogued', style: TextStyle(color: AppColors.textMuted, fontSize: 11)),
                                Text(
                                  '${buAssets.length} Assets',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                const Text('Valuation', style: TextStyle(color: AppColors.textMuted, fontSize: 11)),
                                Text(
                                  formatTzs(buTotalVal),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.primaryBlue,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}
