import 'package:flutter/material.dart';
import '../../core/localization/app_strings.dart';
import '../../core/models/app_models.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/responsive.dart';
import '../../shared/widgets/common_widgets.dart';

class ExecutiveDashboardScreen extends StatelessWidget {
  final AppState state;

  const ExecutiveDashboardScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(state.currentLanguage);

    return SingleChildScrollView(
      padding: Responsive.pagePadding(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          ModulePageHeader(
            eyebrow: s.execEyebrow,
            title: s.execTitle,
            subtitle: s.execSubtitle,
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.calendar_today_outlined, color: AppColors.textSecondary, size: 14),
                  const SizedBox(width: 8),
                  Text(
                    s.execPeriodLast30,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.keyboard_arrow_down, color: AppColors.textSecondary, size: 16),
                ],
              ),
            ),
          ),

          // 4 Top KPI Cards
          ResponsiveGrid(
            desktopColumns: 4,
            tabletColumns: 2,
            mobileColumns: 1,
            spacing: 16,
            runSpacing: 16,
            children: [
              KpiMetricCard(
                icon: Icons.inventory_2_outlined,
                iconColor: AppColors.primaryBlue,
                iconBg: AppColors.primaryBlueTint,
                label: s.execKpiAssetValue,
                value: 'TZS 428.6M',
                subtitle: s.execKpiAssetValueSub,
                subtitleColor: AppColors.successGreen,
                featured: true,
              ),
              KpiMetricCard(
                icon: Icons.trending_up_rounded,
                iconColor: AppColors.tealAccent,
                iconBg: AppColors.tealTint,
                label: s.execKpiRevenue,
                value: 'TZS 86.4M',
                subtitle: s.execKpiRevenueSub,
                subtitleColor: AppColors.successGreen,
              ),
              KpiMetricCard(
                icon: Icons.receipt_long_outlined,
                iconColor: AppColors.warningAmber,
                iconBg: AppColors.warningBg,
                label: s.execKpiUnpaidInvoices,
                value: 'TZS 31.2M',
                subtitle: s.execKpiUnpaidInvoicesSub,
                subtitleColor: AppColors.warningAmber,
              ),
              KpiMetricCard(
                icon: Icons.local_bar_outlined,
                iconColor: AppColors.dangerRed,
                iconBg: AppColors.dangerBg,
                label: s.execKpiStockVariance,
                value: 'TZS 1.48M',
                subtitle: s.execKpiStockVarianceSub,
                subtitleColor: AppColors.dangerRed,
              ),
            ],
          ),

          const SizedBox(height: 20),

          // Sales vs Physical Stock Variance Chart Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.execChartTitle,
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            s.execChartSubtitle,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          _buildLegendDot(AppColors.primaryBlue, s.isSwahili ? 'Mauzo ya Baa' : 'Bar sales'),
                          const SizedBox(width: 14),
                          _buildLegendDot(AppColors.dangerRed, s.isSwahili ? 'Upotevu wa Vinywaji' : 'Stock variance'),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Area / Line Chart
                  SizedBox(
                    height: 200,
                    child: CustomPaint(
                      painter: _VarianceChartPainter(),
                      child: Container(),
                    ),
                  ),

                  const SizedBox(height: 14),
                  const Divider(color: AppColors.borderLight, height: 1),
                  const SizedBox(height: 14),

                  // Chart Metrics Summary Footer
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final isNarrow = constraints.maxWidth < 500;
                      final labelDaily = s.isSwahili ? 'MAUZO YA KILA SIKU' : 'AVERAGE DAILY SALES';
                      final labelVariance = s.isSwahili ? 'UPOTEVU WA VINYWAJI' : 'NET STOCK VARIANCE';
                      final labelRecon = s.isSwahili ? 'USAHIHI WA HESABU' : 'RECONCILIATION RATE';

                      if (isNarrow) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _ChartStat(label: labelDaily, value: 'TZS 3.82M'),
                            const SizedBox(height: 8),
                            _ChartStat(
                              label: labelVariance,
                              value: '− TZS 1.48M',
                              valueColor: AppColors.dangerRed,
                            ),
                            const SizedBox(height: 8),
                            _ChartStat(
                              label: labelRecon,
                              value: '97.6%',
                              valueColor: AppColors.successGreen,
                            ),
                          ],
                        );
                      }
                      return Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _ChartStat(label: labelDaily, value: 'TZS 3.82M'),
                          _ChartStat(
                            label: labelVariance,
                            value: '− TZS 1.48M',
                            valueColor: AppColors.dangerRed,
                          ),
                          _ChartStat(
                            label: labelRecon,
                            value: '97.6%',
                            valueColor: AppColors.successGreen,
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          // Two-Column Section: Pending Actions & Revenue Mix
          ResponsiveGrid(
            desktopColumns: 2,
            tabletColumns: 2,
            mobileColumns: 1,
            spacing: 16,
            runSpacing: 16,
            children: [
              // Pending Actions
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            s.isSwahili ? 'Mambo Yanayosubiri Idhini' : 'Pending Actions',
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppColors.dangerBg,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Text(
                              '3',
                              style: TextStyle(
                                color: AppColors.dangerRed,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        s.isSwahili ? 'Mambo yanayohitaji uamuzi wako' : 'Items requiring your attention',
                        style: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 12.5,
                        ),
                      ),
                      const SizedBox(height: 16),
                      _buildPendingActionItem(
                        title: s.isSwahili ? 'Idhinisha Ombi la Kamera' : 'Approve Camera Request',
                        subtitle: 'Sony Alpha A7 IV · Joel Mrema · 38 min ago',
                        icon: Icons.photo_camera_back_outlined,
                        iconColor: AppColors.primaryBlue,
                        iconBg: AppColors.primaryBlueTint,
                        actionLabel: s.isSwahili ? 'Kagua' : 'Review',
                        onTap: () => state.navigateToModule(AppModule.assetManagement),
                      ),
                      const SizedBox(height: 10),
                      _buildPendingActionItem(
                        title: s.isSwahili ? 'Kagua Hesabu ya Zamu ya Baa' : 'Review Shift Handover',
                        subtitle: 'Front Bar · Evening Shift · Variance detected',
                        icon: Icons.warning_amber_rounded,
                        iconColor: AppColors.warningAmber,
                        iconBg: AppColors.warningBg,
                        actionLabel: s.isSwahili ? 'Kagua' : 'Inspect',
                        onTap: () => state.navigateToModule(AppModule.barInventory),
                      ),
                      const SizedBox(height: 10),
                      _buildPendingActionItem(
                        title: s.isSwahili ? 'Bili 2 Zilizochelewa' : '2 Overdue Invoices',
                        subtitle: 'Total outstanding: TZS 14.8M · Overdue by 14 days',
                        icon: Icons.receipt_long_outlined,
                        iconColor: AppColors.dangerRed,
                        iconBg: AppColors.dangerBg,
                        actionLabel: s.isSwahili ? 'Angalia' : 'View AR',
                        onTap: () => state.navigateToModule(AppModule.invoiceManagement),
                      ),
                    ],
                  ),
                ),
              ),

              // Revenue Mix
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.execRevenueMixTitle,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        s.execRevenueMixSubtitle,
                        style: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 12.5,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Center(
                        child: Column(
                          children: [
                            const Text(
                              'TZS 86.4M',
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.8,
                              ),
                            ),
                            Text(
                              s.isSwahili ? 'JUMLA YA MAPATO YOTE' : 'TOTAL CONSOLIDATED REVENUE',
                              style: const TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.1,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      _buildProgressBar(
                        title: s.isSwahili
                            ? 'Magique Studios (Filamu & Matangazo)'
                            : 'Production & Media (Commercial Films & Live Stream)',
                        percentage: '61%',
                        amount: 'TZS 52.7M',
                        ratio: 0.61,
                        color: AppColors.primaryBlue,
                      ),
                      const SizedBox(height: 16),
                      _buildProgressBar(
                        title: s.isSwahili
                            ? 'Magique Lounge (Baa & Chakula)'
                            : 'Bar & Hospitality Operations',
                        percentage: '39%',
                        amount: 'TZS 33.7M',
                        ratio: 0.39,
                        color: AppColors.tealAccent,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLegendDot(Color color, String label) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildPendingActionItem({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required String actionLabel,
    required VoidCallback onTap,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.subtleSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          OutlinedButton(
            onPressed: onTap,
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              minimumSize: Size.zero,
            ),
            child: Text(actionLabel, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  Widget _buildProgressBar({
    required String title,
    required String percentage,
    required String amount,
    required double ratio,
    required Color color,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              amount,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: ratio,
            backgroundColor: AppColors.borderLight,
            valueColor: AlwaysStoppedAnimation<Color>(color),
            minHeight: 6,
          ),
        ),
      ],
    );
  }
}

class _ChartStat extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _ChartStat({
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.textMuted,
            fontSize: 9.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: TextStyle(
            color: valueColor ?? AppColors.textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _VarianceChartPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paintSales = Paint()
      ..color = AppColors.primaryBlue
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke;

    final paintVariance = Paint()
      ..color = AppColors.dangerRed
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;

    final salesPoints = [
      Offset(0, size.height * 0.7),
      Offset(size.width * 0.2, size.height * 0.6),
      Offset(size.width * 0.4, size.height * 0.4),
      Offset(size.width * 0.6, size.height * 0.5),
      Offset(size.width * 0.8, size.height * 0.3),
      Offset(size.width, size.height * 0.2),
    ];

    final variancePoints = [
      Offset(0, size.height * 0.85),
      Offset(size.width * 0.2, size.height * 0.82),
      Offset(size.width * 0.4, size.height * 0.78),
      Offset(size.width * 0.6, size.height * 0.8),
      Offset(size.width * 0.8, size.height * 0.75),
      Offset(size.width, size.height * 0.72),
    ];

    final pathSales = Path()..moveTo(salesPoints.first.dx, salesPoints.first.dy);
    for (var p in salesPoints.skip(1)) {
      pathSales.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(pathSales, paintSales);

    final pathVar = Path()..moveTo(variancePoints.first.dx, variancePoints.first.dy);
    for (var p in variancePoints.skip(1)) {
      pathVar.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(pathVar, paintVariance);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
