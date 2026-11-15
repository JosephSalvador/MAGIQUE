import 'package:flutter/material.dart';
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
    return SingleChildScrollView(
      padding: Responsive.pagePadding(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          ModulePageHeader(
            eyebrow: 'EXECUTIVE OVERVIEW',
            title: "Director's Dashboard",
            subtitle: 'Real-time performance, asset health, and risk indicators',
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.calendar_today_outlined, color: AppColors.textSecondary, size: 14),
                  SizedBox(width: 8),
                  Text(
                    'Last 30 days',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  SizedBox(width: 4),
                  Icon(Icons.keyboard_arrow_down, color: AppColors.textSecondary, size: 16),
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
                label: 'Total Asset Value',
                value: 'TZS 428.6M',
                subtitle: '+4.8% vs last month',
                subtitleColor: AppColors.successGreen,
              ),
              KpiMetricCard(
                icon: Icons.trending_up_rounded,
                iconColor: AppColors.tealAccent,
                iconBg: AppColors.tealTint,
                label: 'Current Month Revenue',
                value: 'TZS 86.4M',
                subtitle: '+12.6% vs last month',
                subtitleColor: AppColors.successGreen,
              ),
              KpiMetricCard(
                icon: Icons.receipt_long_outlined,
                iconColor: AppColors.warningAmber,
                iconBg: AppColors.warningBg,
                label: 'Unpaid Invoices',
                value: 'TZS 31.2M',
                subtitle: '8 invoices · 3 overdue',
                subtitleColor: AppColors.warningAmber,
              ),
              KpiMetricCard(
                icon: Icons.local_bar_outlined,
                iconColor: AppColors.dangerRed,
                iconBg: AppColors.dangerBg,
                label: 'Stock Variance / Losses',
                value: 'TZS 1.48M',
                subtitle: '-2.3% requires review',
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
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Bar Sales vs Physical Stock Variance',
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Daily financial performance over the last 30 days',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          _buildLegendDot(AppColors.primaryBlue, 'Bar sales'),
                          const SizedBox(width: 14),
                          _buildLegendDot(AppColors.dangerRed, 'Stock variance'),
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
                      if (isNarrow) {
                        return const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _ChartStat(label: 'AVERAGE DAILY SALES', value: 'TZS 3.82M'),
                            SizedBox(height: 8),
                            _ChartStat(
                              label: 'NET STOCK VARIANCE',
                              value: '− TZS 1.48M',
                              valueColor: AppColors.dangerRed,
                            ),
                            SizedBox(height: 8),
                            _ChartStat(
                              label: 'RECONCILIATION RATE',
                              value: '97.6%',
                              valueColor: AppColors.successGreen,
                            ),
                          ],
                        );
                      }
                      return const Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _ChartStat(label: 'AVERAGE DAILY SALES', value: 'TZS 3.82M'),
                          _ChartStat(
                            label: 'NET STOCK VARIANCE',
                            value: '− TZS 1.48M',
                            valueColor: AppColors.dangerRed,
                          ),
                          _ChartStat(
                            label: 'RECONCILIATION RATE',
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
                          const Text(
                            'Pending Actions',
                            style: TextStyle(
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
                      const Text(
                        'Items requiring your attention',
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 12.5,
                        ),
                      ),
                      const SizedBox(height: 16),
                      _buildPendingActionItem(
                        title: 'Approve Camera Request',
                        subtitle: 'Sony Alpha A7 IV · Joel Mrema · 38 min ago',
                        icon: Icons.photo_camera_back_outlined,
                        iconColor: AppColors.primaryBlue,
                        iconBg: AppColors.primaryBlueTint,
                        actionLabel: 'Review',
                        onTap: () => state.navigateToModule(AppModule.assetManagement),
                      ),
                      const SizedBox(height: 10),
                      _buildPendingActionItem(
                        title: 'Review Shift Handover',
                        subtitle: 'Front Bar · Evening Shift · Variance detected',
                        icon: Icons.warning_amber_rounded,
                        iconColor: AppColors.warningAmber,
                        iconBg: AppColors.warningBg,
                        actionLabel: 'Inspect',
                        onTap: () => state.navigateToModule(AppModule.barInventory),
                      ),
                      const SizedBox(height: 10),
                      _buildPendingActionItem(
                        title: '2 Overdue Invoices',
                        subtitle: 'Total outstanding: TZS 14.8M · Overdue by 14 days',
                        icon: Icons.receipt_long_outlined,
                        iconColor: AppColors.dangerRed,
                        iconBg: AppColors.dangerBg,
                        actionLabel: 'View AR',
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
                      const Text(
                        'Revenue Mix',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Current month performance across business units',
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 12.5,
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Center(
                        child: Column(
                          children: [
                            Text(
                              'TZS 86.4M',
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.8,
                              ),
                            ),
                            Text(
                              'TOTAL CONSOLIDATED REVENUE',
                              style: TextStyle(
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
                        title: 'Production & Media (Commercial Films & Live Stream)',
                        percentage: '61%',
                        amount: 'TZS 52.7M',
                        ratio: 0.61,
                        color: AppColors.primaryBlue,
                      ),
                      const SizedBox(height: 16),
                      _buildProgressBar(
                        title: 'Bar & Hospitality Operations',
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
      mainAxisSize: MainAxisSize.min,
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
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: iconColor, size: 18),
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
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: onTap,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              actionLabel,
              style: const TextStyle(
                color: AppColors.primaryBlue,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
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
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '$amount ($percentage)',
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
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
            backgroundColor: AppColors.subtleSurface,
            valueColor: AlwaysStoppedAnimation<Color>(color),
            minHeight: 8,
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
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.textMuted,
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.1,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            color: valueColor ?? AppColors.textPrimary,
            fontSize: 15,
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
    final bluePaint = Paint()
      ..color = AppColors.primaryBlue
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;

    final redPaint = Paint()
      ..color = AppColors.dangerRed
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    final areaPaint = Paint()
      ..shader = LinearGradient(
        colors: [
          AppColors.primaryBlue.withOpacity(0.18),
          AppColors.primaryBlue.withOpacity(0.0),
        ],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height))
      ..style = PaintingStyle.fill;

    final gridPaint = Paint()
      ..color = AppColors.borderLight
      ..strokeWidth = 1;

    // Draw horizontal guidelines
    const steps = 4;
    for (int i = 0; i <= steps; i++) {
      final y = size.height * (i / steps);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // Smooth wave for Sales
    final salesPoints = [
      Offset(0, size.height * 0.7),
      Offset(size.width * 0.18, size.height * 0.65),
      Offset(size.width * 0.36, size.height * 0.35),
      Offset(size.width * 0.54, size.height * 0.55),
      Offset(size.width * 0.72, size.height * 0.25),
      Offset(size.width * 0.90, size.height * 0.40),
      Offset(size.width, size.height * 0.18),
    ];

    final path = Path()..moveTo(salesPoints[0].dx, salesPoints[0].dy);
    for (int i = 0; i < salesPoints.length - 1; i++) {
      final p0 = salesPoints[i];
      final p1 = salesPoints[i + 1];
      final controlPoint = Offset((p0.dx + p1.dx) / 2, (p0.dy + p1.dy) / 2);
      path.quadraticBezierTo(p0.dx, p0.dy, controlPoint.dx, controlPoint.dy);
    }
    path.lineTo(salesPoints.last.dx, salesPoints.last.dy);

    final areaPath = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.drawPath(areaPath, areaPaint);
    canvas.drawPath(path, bluePaint);

    // Subtle line for stock variance
    final variancePath = Path()
      ..moveTo(0, size.height * 0.85)
      ..lineTo(size.width * 0.25, size.height * 0.88)
      ..lineTo(size.width * 0.50, size.height * 0.82)
      ..lineTo(size.width * 0.75, size.height * 0.90)
      ..lineTo(size.width, size.height * 0.84);

    canvas.drawPath(variancePath, redPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
