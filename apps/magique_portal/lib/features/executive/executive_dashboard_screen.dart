import 'package:flutter/material.dart';
import 'package:magique_bar_ui/widgets/management_sales_dashboard.dart';
import 'package:magique_bar_ui/widgets/sales_chart.dart';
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

    final assetValuesByCategory = <String, double>{};
    for (final asset in state.assets) {
      final category = asset.category.trim().isEmpty
          ? (isSwahili ? 'Nyingine' : 'Other')
          : asset.category.trim();
      assetValuesByCategory.update(
        category,
        (value) => value + asset.valueTzs,
        ifAbsent: () => asset.valueTzs,
      );
    }
    final sortedAssetCategories = assetValuesByCategory.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final assetChartEntries = sortedAssetCategories.take(6).toList();
    if (sortedAssetCategories.length > 6) {
      final otherValue = sortedAssetCategories.skip(6).fold<double>(
            0,
            (sum, entry) => sum + entry.value,
          );
      assetChartEntries.add(MapEntry(isSwahili ? 'Nyingine' : 'Other', otherValue));
    }

    final invoiceCountsByStatus = <String, int>{};
    final invoiceValuesByDay = <DateTime, double>{};
    final now = DateTime.now();
    for (var dayOffset = 29; dayOffset >= 0; dayOffset--) {
      final day = DateTime(now.year, now.month, now.day - dayOffset);
      invoiceValuesByDay[day] = 0;
    }
    var hasInvoiceInPeriod = false;
    for (final invoice in state.invoices) {
      final status = invoice.status.trim().toLowerCase();
      if (status == 'draft' || status == 'void') continue;
      final statusLabel = status == 'paid'
          ? (isSwahili ? 'Imelipwa' : 'Paid')
          : status == 'overdue'
              ? (isSwahili ? 'Imechelewa' : 'Overdue')
              : (isSwahili ? 'Inasubiri' : 'Pending');
      invoiceCountsByStatus.update(statusLabel, (count) => count + 1, ifAbsent: () => 1);

      final issueDate = DateTime.tryParse(invoice.issueDate)?.toLocal();
      if (issueDate != null) {
        final issueDay = DateTime(issueDate.year, issueDate.month, issueDate.day);
        if (invoiceValuesByDay.containsKey(issueDay)) {
          hasInvoiceInPeriod = true;
          invoiceValuesByDay.update(
            issueDay,
            (value) => value + invoice.totalAmount,
          );
        }
      }
    }
    final invoiceStatusEntries = invoiceCountsByStatus.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final invoiceDayEntries = hasInvoiceInPeriod
        ? invoiceValuesByDay.entries.toList()
        : <MapEntry<DateTime, double>>[];

    // Real pending action queues
    final pendingRequests = state.assetRequests.where((r) => r.status.toLowerCase() == 'pending').toList();
    final overdueInvoices = state.invoices.where((i) => i.status.toLowerCase() == 'overdue').toList();
    final pendingEmployees = state.employees.where((e) => e.status.toLowerCase() == 'pendingactivation').toList();
    final totalPendingCount = pendingRequests.length + overdueInvoices.length + pendingEmployees.length;

    Widget buildBarChartCard({
      required String title,
      required List<String> labels,
      required List<double> values,
      required List<String> details,
      required Color color,
      required String emptyMessage,
      bool trend = false,
    }) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              if (values.isEmpty)
                SizedBox(
                  height: 140,
                  child: Center(
                    child: Text(
                      emptyMessage,
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                )
              else
                SalesChart(
                  labels: labels,
                  values: values,
                  details: details,
                  trend: trend,
                  color: color,
                ),
            ],
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: Responsive.pagePadding(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          ModulePageHeader(
            title: s.execTitle,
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

          if (state.currentPersona.isGroupOwner ||
              state.currentRole == UserRole.barOperationsManager ||
              state.currentRole == UserRole.barSupervisor)
            SizedBox(height: 560, child: ManagementSalesDashboard(
              venue: state.selectedBusinessUnitId, isSwahili: isSwahili,
            )),

          if (state.isSyncingLiveData && state.assets.isEmpty) ...[
            ResponsiveGrid(
              desktopColumns: 2,
              tabletColumns: 2,
              mobileColumns: 1,
              spacing: 16,
              runSpacing: 16,
              children: const [
                MagiqueChartSkeleton(height: 180, bars: 7),
                MagiqueChartSkeleton(height: 150, bars: 6),
                MagiqueChartSkeleton(height: 150, bars: 6),
              ],
            ),
          ] else
            ResponsiveGrid(
              desktopColumns: 2,
              tabletColumns: 2,
              mobileColumns: 1,
              spacing: 16,
              runSpacing: 16,
              children: [
                buildBarChartCard(
                  title: isSwahili ? 'Thamani ya vifaa kwa kundi' : 'Asset value by category',
                  labels: assetChartEntries.map((entry) => entry.key).toList(),
                  values: assetChartEntries.map((entry) => entry.value).toList(),
                  details: assetChartEntries
                      .map((entry) => '${entry.key}: ${_formatCurrency(entry.value)}')
                      .toList(),
                  color: AppColors.primaryBlue,
                  emptyMessage: isSwahili ? 'Hakuna vifaa vya kuonyesha.' : 'No asset data to display.',
                ),
                buildBarChartCard(
                  title: isSwahili ? 'Idadi ya ankara kwa hali' : 'Invoice count by status',
                  labels: invoiceStatusEntries.map((entry) => entry.key).toList(),
                  values: invoiceStatusEntries.map((entry) => entry.value.toDouble()).toList(),
                  details: invoiceStatusEntries
                      .map((entry) => '${entry.key}: ${entry.value}')
                      .toList(),
                  color: AppColors.successGreen,
                  emptyMessage: isSwahili ? 'Hakuna ankara za kuonyesha.' : 'No invoices to display.',
                ),
                buildBarChartCard(
                  title: isSwahili
                      ? 'Thamani ya ankara zilizotolewa siku 30 zilizopita'
                      : 'Invoice value issued in the last 30 days',
                  labels: invoiceDayEntries
                      .map((entry) => '${entry.key.day.toString().padLeft(2, '0')}/${entry.key.month.toString().padLeft(2, '0')}')
                      .toList(),
                  values: invoiceDayEntries.map((entry) => entry.value).toList(),
                  details: invoiceDayEntries
                      .map((entry) => '${entry.key.day}/${entry.key.month}: ${_formatCurrency(entry.value)}')
                      .toList(),
                  color: AppColors.warningAmber,
                  emptyMessage: isSwahili ? 'Hakuna ankara za kuonyesha.' : 'No invoices to display.',
                  trend: true,
                ),
              ],
            ),

          const SizedBox(height: 20),

          // Pending actions
          ResponsiveGrid(
            desktopColumns: 1,
            tabletColumns: 1,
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
                            s.statusWaitingApproval,
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: totalPendingCount > 0 ? AppColors.dangerRedBg : AppColors.successGreenBg,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '$totalPendingCount',
                              style: TextStyle(
                                color: totalPendingCount > 0 ? AppColors.dangerRed : AppColors.successGreen,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      if (totalPendingCount == 0)
                        Container(
                          padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: AppColors.subtleSurface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.borderLight),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.check_circle_outline, color: AppColors.successGreen, size: 32),
                              const SizedBox(height: 8),
                              Text(
                                isSwahili ? 'Yote sawa' : 'All clear',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        )
                      else ...[
                        for (final req in pendingRequests.take(2)) ...[
                          _buildPendingActionItem(
                            title: '${s.gearRequestLabel}: ${req.assetName}',
                            subtitle: '${req.requesterName} · ${req.requestCode}',
                            icon: Icons.inventory_2_outlined,
                            iconColor: AppColors.warningAmber,
                            iconBg: AppColors.warningAmberBg,
                            actionLabel: isSwahili ? 'Kagua' : 'Review',
                            onTap: () => state.navigateToModule(AppModule.assetManagement),
                          ),
                          const SizedBox(height: 10),
                        ],
                        for (final inv in overdueInvoices.take(1)) ...[
                          _buildPendingActionItem(
                            title: '${s.statusOverdue}: ${inv.invoiceNumber}',
                            subtitle: '${inv.clientName} · ${_formatCurrency(inv.totalAmount)}',
                            icon: Icons.receipt_long_outlined,
                            iconColor: AppColors.dangerRed,
                            iconBg: AppColors.dangerRedBg,
                            actionLabel: isSwahili ? 'Ona' : 'View',
                            onTap: () => state.navigateToModule(AppModule.invoiceManagement),
                          ),
                          const SizedBox(height: 10),
                        ],
                        for (final emp in pendingEmployees.take(1)) ...[
                          _buildPendingActionItem(
                            title: '${s.usersTabPending}: ${emp.name}',
                            subtitle: '${emp.department} · ${emp.code}',
                            icon: Icons.person_add_outlined,
                            iconColor: AppColors.warningAmber,
                            iconBg: AppColors.warningAmberBg,
                            actionLabel: isSwahili ? 'Kubali' : 'Approve',
                            onTap: () => state.navigateToModule(AppModule.usersAccess),
                          ),
                          const SizedBox(height: 10),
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
}
