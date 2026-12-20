import 'package:flutter/material.dart';
import 'package:magique_bar_ui/widgets/sales_chart.dart';
import 'package:magique_core/core/localization/app_strings.dart';
import 'package:magique_core/core/services/csv_export_service.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/core/utils/responsive.dart';
import 'package:magique_ui/shared/widgets/magique_skeleton.dart';
import 'package:magique_ui/shared/widgets/top_header_bar.dart';

class HoldingPortfolioTab extends StatelessWidget {
  final AppState state;

  const HoldingPortfolioTab({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(state.currentLanguage);
    final isSwahili = state.isSwahili;
    final unitAssets = state.businessUnits
        .map((unit) => MapEntry(
              unit.name,
              state.assets.where((asset) => asset.businessUnitId == unit.id).toList(),
            ))
        .toList();
    if (unitAssets.isEmpty && state.assets.isNotEmpty) {
      unitAssets.add(MapEntry(isSwahili ? 'Nyingine' : 'Other', state.assets));
    }

    final assetValuesByUnit = unitAssets
        .map((entry) => MapEntry(
              entry.key,
              entry.value.fold<double>(0, (sum, asset) => sum + asset.valueTzs),
            ))
        .toList();
    final bookValuesByUnit = unitAssets
        .map((entry) => MapEntry(
              entry.key,
              entry.value.fold<double>(0, (sum, asset) => sum + asset.currentBookValueTzs),
            ))
        .toList();
    final depreciationByUnit = unitAssets
        .map((entry) => MapEntry(
              entry.key,
              entry.value.fold<double>(0, (sum, asset) => sum + asset.monthlyDepreciationTzs),
            ))
        .toList();

    final healthCounts = <String, int>{
      isSwahili ? 'Vipo tayari' : 'Available': 0,
      isSwahili ? 'Viko nje' : 'In field': 0,
      isSwahili ? 'Matengenezo' : 'Repair': 0,
      isSwahili ? 'Huduma inahitajika' : 'Service due': 0,
    };
    for (final asset in state.assets) {
      final status = asset.damagePendingAssessment || asset.status == 'Workshop Repair'
          ? (isSwahili ? 'Matengenezo' : 'Repair')
          : asset.isServiceDue
              ? (isSwahili ? 'Huduma inahitajika' : 'Service due')
              : asset.availableQuantity < asset.totalQuantity
                  ? (isSwahili ? 'Viko nje' : 'In field')
                  : (isSwahili ? 'Vipo tayari' : 'Available');
      healthCounts[status] = healthCounts[status]! + 1;
    }

    Widget chartCard({
      required String title,
      required List<String> labels,
      required List<double> values,
      required List<String> details,
      required Color color,
    }) {
      return Card(
        child: Padding(
          padding: AppSpacing.paddingLg,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: AppSpacing.md),
              if (values.isEmpty)
                SizedBox(
                  height: 140,
                  child: Center(
                    child: Text(isSwahili ? 'Hakuna taarifa za kuonyesha.' : 'No data to display.'),
                  ),
                )
              else
                SalesChart(
                  labels: labels,
                  values: values,
                  details: details,
                  trend: false,
                  color: color,
                ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state.isSyncingLiveData && state.assets.isEmpty)
          ResponsiveGrid(
            desktopColumns: 2,
            tabletColumns: 2,
            mobileColumns: 1,
            spacing: AppSpacing.base,
            runSpacing: AppSpacing.base,
            children: const [
              MagiqueChartSkeleton(height: 180, bars: 7),
              MagiqueChartSkeleton(height: 150, bars: 6),
              MagiqueChartSkeleton(height: 150, bars: 6),
              MagiqueChartSkeleton(height: 150, bars: 5),
            ],
          )
        else
          ResponsiveGrid(
            desktopColumns: 2,
            tabletColumns: 2,
            mobileColumns: 1,
            spacing: AppSpacing.base,
            runSpacing: AppSpacing.base,
            children: [
              chartCard(
                title: isSwahili ? 'Thamani ya mali kwa kampuni' : 'Asset value by company',
                labels: assetValuesByUnit.map((entry) => entry.key).toList(),
                values: assetValuesByUnit.map((entry) => entry.value).toList(),
                details: assetValuesByUnit
                    .map((entry) => '${entry.key}: ${formatTzs(entry.value)}')
                    .toList(),
                color: AppColors.primaryBlue,
              ),
              chartCard(
                title: isSwahili ? 'Thamani ya vitabu kwa kampuni' : 'Book value by company',
                labels: bookValuesByUnit.map((entry) => entry.key).toList(),
                values: bookValuesByUnit.map((entry) => entry.value).toList(),
                details: bookValuesByUnit
                    .map((entry) => '${entry.key}: ${formatTzs(entry.value)}')
                    .toList(),
                color: AppColors.successGreen,
              ),
              chartCard(
                title: isSwahili ? 'Upungufu wa thamani kwa mwezi' : 'Monthly depreciation by company',
                labels: depreciationByUnit.map((entry) => entry.key).toList(),
                values: depreciationByUnit.map((entry) => entry.value).toList(),
                details: depreciationByUnit
                    .map((entry) => '${entry.key}: ${formatTzs(entry.value)}')
                    .toList(),
                color: AppColors.warningAmber,
              ),
              chartCard(
                title: isSwahili ? 'Hali ya vifaa' : 'Asset status',
                labels: healthCounts.keys.toList(),
                values: healthCounts.values.map((count) => count.toDouble()).toList(),
                details: healthCounts.entries
                    .map((entry) => '${entry.key}: ${entry.value}')
                    .toList(),
                color: AppColors.primaryBlue,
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
