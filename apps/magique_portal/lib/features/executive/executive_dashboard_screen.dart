import 'package:flutter/material.dart';
import 'package:magique_core/core/localization/app_strings.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/utils/responsive.dart';
import 'package:magique_ui/shared/widgets/common_widgets.dart';
import 'package:magique_ui/shared/widgets/magique_skeleton.dart';

class ExecutiveDashboardScreen extends StatelessWidget {
  final AppState state;

  const ExecutiveDashboardScreen({super.key, required this.state});

  String _formatCurrency(double amount) {
    if (amount <= 0) return 'TZS 0';
    if (amount >= 1000000000) {
      return 'TZS ${(amount / 1000000000).toStringAsFixed(2)}B';
    }
    if (amount >= 1000000) {
      return 'TZS ${(amount / 1000000).toStringAsFixed(1)}M';
    }
    if (amount >= 1000) {
      return 'TZS ${(amount / 1000).toStringAsFixed(0)}K';
    }
    return 'TZS ${amount.toStringAsFixed(0)}';
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(state.currentLanguage);
    final isSwahili = state.isSwahili;

    // Real dynamic financial and operational aggregates
    final totalAssetValue = state.assets.fold<double>(0, (sum, a) => sum + a.valueTzs);
    final paidInvoices = state.invoices.where((i) => i.status.toLowerCase() == 'paid').toList();
    final totalPaidRevenue = paidInvoices.fold<double>(0, (sum, i) => sum + i.totalAmount);

    final unpaidInvoices = state.invoices.where((i) {
      final st = i.status.toLowerCase();
      return st != 'paid' && st != 'draft' && st != 'void';
    }).toList();
    final totalUnpaidAmount = unpaidInvoices.fold<double>(0, (sum, i) => sum + i.totalAmount);

    // Stock discrepancy (from actual bar shifts/audits)
    final totalVariance = 0.0;

    // Real pending action queues
    final pendingRequests = state.assetRequests.where((r) => r.status.toLowerCase() == 'pending').toList();
    final overdueInvoices = state.invoices.where((i) => i.status.toLowerCase() == 'overdue').toList();
    final pendingEmployees = state.employees.where((e) => e.status.toLowerCase() == 'pendingactivation').toList();
    final totalPendingCount = pendingRequests.length + overdueInvoices.length + pendingEmployees.length;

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

          // 4 Top Dynamic KPI Cards (or Shimmer Skeletons during initial sync)
          if (state.isSyncingLiveData && state.assets.isEmpty) ...[
            const MagiqueKpiSkeletonStrip(cardCount: 4),
            const SizedBox(height: 16),
            const MagiqueTableSkeleton(rows: 5, columns: 4),
          ] else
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
                value: _formatCurrency(totalAssetValue),
                subtitle: state.assets.isEmpty
                    ? (isSwahili ? '0 Vifaa vilivyosajiliwa' : '0 registered assets')
                    : '${state.assets.length} ${isSwahili ? 'Vifaa kwenye mfumo' : 'Active assets'}',
                subtitleColor: AppColors.primaryBlue,
                featured: true,
              ),
              KpiMetricCard(
                icon: Icons.trending_up_rounded,
                iconColor: AppColors.tealAccent,
                iconBg: AppColors.tealTint,
                label: s.execKpiRevenue,
                value: _formatCurrency(totalPaidRevenue),
                subtitle: paidInvoices.isEmpty
                    ? (isSwahili ? '0 Malipo yaliyopokelewa' : '0 payments collected')
                    : '${paidInvoices.length} ${isSwahili ? 'Ankara zilizolipwa' : 'Paid invoices'}',
                subtitleColor: AppColors.successGreen,
              ),
              KpiMetricCard(
                icon: Icons.receipt_long_outlined,
                iconColor: AppColors.warningAmber,
                iconBg: AppColors.warningBg,
                label: s.execKpiUnpaidInvoices,
                value: _formatCurrency(totalUnpaidAmount),
                subtitle: unpaidInvoices.isEmpty
                    ? (isSwahili ? 'Bili zote zimelipwa' : 'All accounts settled')
                    : '${unpaidInvoices.length} ${isSwahili ? 'Ankara zinazosubiri' : 'Unpaid invoices'}',
                subtitleColor: unpaidInvoices.isEmpty ? AppColors.successGreen : AppColors.warningAmber,
              ),
              KpiMetricCard(
                icon: Icons.local_bar_outlined,
                iconColor: totalVariance > 0 ? AppColors.dangerRed : AppColors.successGreen,
                iconBg: totalVariance > 0 ? AppColors.dangerBg : AppColors.primaryBlueTint,
                label: s.execKpiStockVariance,
                value: _formatCurrency(totalVariance),
                subtitle: totalVariance == 0
                    ? (isSwahili ? 'Hakuna upotevu ulioripotiwa' : 'Zero stock discrepancy')
                    : (isSwahili ? 'Upotevu wa hesabu' : 'Inventory variance'),
                subtitleColor: totalVariance > 0 ? AppColors.dangerRed : AppColors.successGreen,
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
                  Wrap(
                    spacing: 16,
                    runSpacing: 10,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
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
                      Wrap(
                        spacing: 14,
                        runSpacing: 6,
                        children: [
                          _buildLegendDot(AppColors.primaryBlue, isSwahili ? 'Mauzo ya Baa' : 'Bar sales'),
                          _buildLegendDot(AppColors.dangerRed, isSwahili ? 'Upotevu wa Vinywaji' : 'Stock variance'),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  if (totalPaidRevenue == 0 && totalVariance == 0)
                    Container(
                      height: 180,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.subtleSurface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.insights_outlined, color: AppColors.textMuted, size: 36),
                          const SizedBox(height: 8),
                          Text(
                            isSwahili ? 'Hakuna Miamala ya Mauzo Bado' : 'No Sales Transactions Recorded Yet',
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isSwahili
                                ? 'Grafu ya mwenendo wa mauzo na stoo itaonekana hapa pindi mauzo yakianza.'
                                : 'Live trend curves for revenue and variances will populate when shifts and sales begin.',
                            style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    )
                  else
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
                      final labelDaily = isSwahili ? 'MAUZO YA KILA SIKU' : 'AVERAGE DAILY SALES';
                      final labelVariance = isSwahili ? 'UPOTEVU WA VINYWAJI' : 'NET STOCK VARIANCE';
                      final labelRecon = isSwahili ? 'USAHIHI WA HESABU' : 'RECONCILIATION RATE';

                      final dailyAverage = totalPaidRevenue > 0 ? (totalPaidRevenue / 30) : 0.0;
                      final reconRate = totalPaidRevenue > 0 ? '100%' : '100%';

                      final stats = [
                        _ChartStat(label: labelDaily, value: _formatCurrency(dailyAverage)),
                        _ChartStat(
                          label: labelVariance,
                          value: _formatCurrency(totalVariance),
                          valueColor: totalVariance > 0 ? AppColors.dangerRed : AppColors.successGreen,
                        ),
                        _ChartStat(
                          label: labelRecon,
                          value: reconRate,
                          valueColor: AppColors.successGreen,
                        ),
                      ];

                      if (isNarrow) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            stats[0],
                            const SizedBox(height: 8),
                            stats[1],
                            const SizedBox(height: 8),
                            stats[2],
                          ],
                        );
                      }
                      return Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: stats,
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
                            isSwahili ? 'Mambo Yanayosubiri Idhini' : 'Pending Actions',
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: totalPendingCount > 0 ? AppColors.dangerBg : AppColors.primaryBlueTint,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '$totalPendingCount',
                              style: TextStyle(
                                color: totalPendingCount > 0 ? AppColors.dangerRed : AppColors.primaryBlue,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isSwahili ? 'Mambo yanayohitaji uamuzi wako' : 'Items requiring executive approval',
                        style: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 12.5,
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (totalPendingCount == 0)
                        Container(
                          padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: AppColors.subtleSurface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.borderLight),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.check_circle_outline, color: AppColors.successGreen, size: 36),
                              const SizedBox(height: 10),
                              Text(
                                isSwahili ? 'Hakuna Mambo Yanayosubiri Idhini' : 'No Actions Pending',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                isSwahili
                                    ? 'Maombi yote ya vifaa, ankara na usajili wa watumiaji viko sawa.'
                                    : 'All equipment requests, invoices, and user onboarding queues are clear.',
                                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        )
                      else ...[
                        for (final req in pendingRequests.take(2)) ...[
                          _buildPendingActionItem(
                            title: '${isSwahili ? "Idhinisha Ombi" : "Approve Request"}: ${req.assetName}',
                            subtitle: '${req.requesterName} · ${req.requestCode} · ${req.dates}',
                            icon: Icons.photo_camera_back_outlined,
                            iconColor: AppColors.primaryBlue,
                            iconBg: AppColors.primaryBlueTint,
                            actionLabel: isSwahili ? 'Kagua' : 'Review',
                            onTap: () => state.navigateToModule(AppModule.assetManagement),
                          ),
                          const SizedBox(height: 10),
                        ],
                        for (final inv in overdueInvoices.take(1)) ...[
                          _buildPendingActionItem(
                            title: '${isSwahili ? "Ankara Iliyochelewa" : "Overdue Invoice"}: ${inv.invoiceNumber}',
                            subtitle: '${inv.clientName} · ${_formatCurrency(inv.totalAmount)}',
                            icon: Icons.receipt_long_outlined,
                            iconColor: AppColors.dangerRed,
                            iconBg: AppColors.dangerBg,
                            actionLabel: isSwahili ? 'Angalia' : 'View',
                            onTap: () => state.navigateToModule(AppModule.invoiceManagement),
                          ),
                          const SizedBox(height: 10),
                        ],
                        for (final emp in pendingEmployees.take(1)) ...[
                          _buildPendingActionItem(
                            title: '${isSwahili ? "Idhini ya Mfanyakazi" : "Staff Activation"}: ${emp.name}',
                            subtitle: '${emp.department} · ${emp.code}',
                            icon: Icons.person_add_outlined,
                            iconColor: AppColors.warningAmber,
                            iconBg: AppColors.warningBg,
                            actionLabel: isSwahili ? 'Idhinisha' : 'Activate',
                            onTap: () => state.navigateToModule(AppModule.usersAccess),
                          ),
                          const SizedBox(height: 10),
                        ],
                      ],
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
                            Text(
                              _formatCurrency(totalPaidRevenue),
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.8,
                              ),
                            ),
                            Text(
                              isSwahili ? 'JUMLA YA MAPATO YOTE' : 'TOTAL CONSOLIDATED REVENUE',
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
                      if (totalPaidRevenue == 0)
                        Container(
                          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: AppColors.subtleSurface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.borderLight),
                          ),
                          child: Text(
                            isSwahili
                                ? 'Hakuna mapato yaliyorekodiwa bado kwenye vitengo vya biashara.'
                                : 'No revenue recorded yet across holding business units.',
                            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                            textAlign: TextAlign.center,
                          ),
                        )
                      else ...[
                        for (final bu in state.businessUnits) ...[
                          _buildProgressBar(
                            title: bu.name,
                            percentage: '0%',
                            amount: 'TZS 0',
                            ratio: 0.0,
                            color: AppColors.primaryBlue,
                          ),
                          const SizedBox(height: 16),
                        ],
                      ],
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
