import 'package:flutter/material.dart';
import 'package:magique_core/core/localization/app_strings.dart';
import 'package:magique_core/core/services/csv_export_service.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/core/utils/responsive.dart';
import 'package:magique_ui/shared/widgets/common_widgets.dart';
import 'package:magique_ui/shared/widgets/top_header_bar.dart';

class HoldingPortfolioTab extends StatelessWidget {
  final AppState state;

  const HoldingPortfolioTab({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(state.currentLanguage);
    final isSwahili = state.isSwahili;
    final double totalHoldingValue = state.assets.fold(0.0, (acc, a) => acc + a.valueTzs);
    final double totalBookValue = state.assets.fold(0.0, (acc, a) => acc + a.currentBookValueTzs);
    final double totalMonthlyDepreciation = state.assets.fold(0.0, (acc, a) => acc + a.monthlyDepreciationTzs);
    final int totalHoldingAssets = state.assets.length;
    final int inFieldCount = state.assets.where((a) => a.availableQuantity < a.totalQuantity).length;
    final int repairCount = state.assets.where((a) => a.damagePendingAssessment || a.status == 'Workshop Repair').length;
    final int serviceDueCount = state.assets.where((a) => a.isServiceDue).length;
    final bool hasRepair = repairCount > 0;
    final bool hasServiceDue = serviceDueCount > 0;
    final Color healthColor = hasRepair
        ? AppColors.dangerRed
        : (hasServiceDue ? AppColors.warningAmber : AppColors.successGreen);
    final Color healthBg = hasRepair
        ? AppColors.dangerBg
        : (hasServiceDue ? AppColors.warningBg : AppColors.successBg);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Asset Value Summary KPIs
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
            ),
            KpiMetricCard(
              icon: Icons.auto_graph_rounded,
              iconColor: AppColors.successGreen,
              iconBg: AppColors.successGreenBg,
              label: s.currentBookValueLabel,
              value: formatTzs(totalBookValue),
            ),
            KpiMetricCard(
              icon: Icons.trending_down_rounded,
              iconColor: AppColors.warningAmber,
              iconBg: AppColors.warningAmberBg,
              label: s.monthlyWearLabel,
              value: formatTzs(totalMonthlyDepreciation),
            ),
            KpiMetricCard(
              icon: Icons.inventory_2_outlined,
              iconColor: AppColors.primaryBlue,
              iconBg: AppColors.primaryBlueTint,
              label: s.kpiTotalCount,
              value: '$totalHoldingAssets',
            ),
            KpiMetricCard(
              icon: Icons.local_shipping_outlined,
              iconColor: AppColors.warningAmber,
              iconBg: AppColors.warningAmberBg,
              label: s.kpiInField,
              value: '$inFieldCount',
            ),
            KpiMetricCard(
              icon: Icons.build_circle_outlined,
              iconColor: healthColor,
              iconBg: healthBg,
              label: isSwahili ? 'Hali ya Vifaa' : 'Asset Health',
              value: hasRepair
                  ? '$repairCount ${s.statusInRepair}'
                  : (hasServiceDue
                      ? '$serviceDueCount ${isSwahili ? 'Matunzo' : 'Service Due'}'
                      : s.kpiInRepairSubOk),
              subtitleColor: healthColor,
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
                      '← ${s.allCompaniesHolding}',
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
                      SnackBar(
                        content: Text(isSwahili ? 'Orodha imepakuliwa' : 'List exported'),
                        backgroundColor: AppColors.successGreen,
                      ),
                    );
                  },
                  icon: const Icon(Icons.table_chart_rounded, size: 16, color: AppColors.tealAccent),
                  label: Text(isSwahili ? 'Pakua Excel' : 'Export Excel'),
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
                        bu.officeLocation,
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
                                Text(
                                  isSwahili ? 'Vifaa' : 'Items',
                                  style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
                                ),
                                Text(
                                  '${buAssets.length}',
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
                                Text(
                                  isSwahili ? 'Thamani' : 'Value',
                                  style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
                                ),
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
