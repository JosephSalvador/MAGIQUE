import 'package:flutter/material.dart';
import '../../../../core/state/app_state.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tokens/design_tokens.dart';
import '../../../../core/utils/responsive.dart';
import '../../../../shared/widgets/common_widgets.dart';

class HoldingPortfolioTab extends StatelessWidget {
  final AppState state;

  const HoldingPortfolioTab({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final double totalHoldingValue = state.assets.fold(0.0, (acc, a) => acc + a.valueTzs);
    final int totalHoldingAssets = state.assets.length;
    final int inFieldCount = state.assets.where((a) => a.availableQuantity < a.totalQuantity).length;
    final int repairCount = state.assets.where((a) => a.damagePendingAssessment || a.status == 'Workshop Repair').length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Executive KPI Metrics
        ResponsiveGrid(
          desktopColumns: 4,
          tabletColumns: 2,
          mobileColumns: 1,
          spacing: AppSpacing.base,
          runSpacing: AppSpacing.base,
          children: [
            KpiMetricCard(
              icon: Icons.account_balance_outlined,
              iconColor: AppColors.primaryBlue,
              iconBg: AppColors.primaryBlueTint,
              label: 'Thamani ya Vifaa Vyote',
              value: formatTzs(totalHoldingValue),
              subtitle: 'Jumla ya makampuni yote',
            ),
            KpiMetricCard(
              icon: Icons.inventory_2_outlined,
              iconColor: AppColors.tealAccent,
              iconBg: AppColors.tealTint,
              label: 'Jumla ya Vifaa Stoo',
              value: '$totalHoldingAssets Items',
              subtitle: 'Vifaa vyote vinavyofuatiliwa',
            ),
            KpiMetricCard(
              icon: Icons.local_shipping_outlined,
              iconColor: AppColors.warningAmber,
              iconBg: AppColors.warningBg,
              label: 'Vifaa Vilivyopo Kazini',
              value: '$inFieldCount In Custody',
              subtitle: 'Kwenye shoo, matukio & wafanyakazi',
            ),
            KpiMetricCard(
              icon: Icons.build_circle_outlined,
              iconColor: repairCount > 0 ? AppColors.dangerRed : AppColors.successGreen,
              iconBg: repairCount > 0 ? AppColors.dangerBg : AppColors.successBg,
              label: 'Vifaa Vilivyopo kwa Fundi',
              value: '$repairCount Flagged',
              subtitle: repairCount > 0 ? 'Vibovu vinavyotengenezwa' : 'Vifaa vyote ni vizima',
              subtitleColor: repairCount > 0 ? AppColors.dangerRed : AppColors.successGreen,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),

        const Text(
          'Mgawanyo wa Vifaa Kwenye Kampuni Zetu',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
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
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Catalogued', style: TextStyle(color: AppColors.textMuted, fontSize: 11)),
                              Text(
                                '${buAssets.length} Assets',
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                              ),
                            ],
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              const Text('Valuation', style: TextStyle(color: AppColors.textMuted, fontSize: 11)),
                              Text(
                                formatTzs(buTotalVal),
                                style: const TextStyle(
                                  color: AppColors.primaryBlue,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                ),
                              ),
                            ],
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
