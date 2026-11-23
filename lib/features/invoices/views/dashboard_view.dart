import 'package:flutter/material.dart';
import '../../../core/models/invoice_models.dart';
import '../../../core/state/invoice_state.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/responsive.dart';
import '../../../shared/widgets/common_widgets.dart';

class InvoiceDashboardView extends StatelessWidget {
  final InvoiceState state;

  const InvoiceDashboardView({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ResponsiveGrid(
          desktopColumns: 4,
          tabletColumns: 2,
          mobileColumns: 1,
          spacing: 16,
          runSpacing: 16,
          children: [
            KpiMetricCard(
              icon: Icons.account_balance_wallet_outlined,
              iconColor: AppColors.primaryBlue,
              iconBg: AppColors.primaryBlueTint,
              label: 'Total Receivable (TZS Equiv)',
              value: formatTzs(state.totalOutstandingBalance),
              subtitle: 'Active invoices',
            ),
            KpiMetricCard(
              icon: Icons.error_outline_rounded,
              iconColor: AppColors.dangerRed,
              iconBg: AppColors.dangerBg,
              label: 'Overdue Balances (TZS Equiv)',
              value: formatTzs(state.overdueInvoicesCount.toDouble()),
              subtitle: 'Requires follow-up',
              subtitleColor: AppColors.dangerRed,
            ),
            KpiMetricCard(
              icon: Icons.edit_note_rounded,
              iconColor: AppColors.warningAmber,
              iconBg: AppColors.warningBg,
              label: 'Draft / Pro-Forma (TZS Equiv)',
              value: formatTzs(state.proFormaCount.toDouble()),
              subtitle: 'Not yet billed',
            ),
            KpiMetricCard(
              icon: Icons.store_mall_directory_outlined,
              iconColor: AppColors.successGreen,
              iconBg: AppColors.successBg,
              label: 'Active Context',
              value: state.activeBusinessUnitName.split(' ').first,
              subtitle: 'Filtered Data',
            ),
          ],
        ),
        const SizedBox(height: 20),

        // Collection Urgency Alert Bar
        _buildCollectionUrgencyBanner(context),

        const SizedBox(height: 20),

        // Accounts Receivable Aging & Largest Clients
        ResponsiveGrid(
          desktopColumns: 2,
          tabletColumns: 1,
          mobileColumns: 1,
          spacing: 16,
          runSpacing: 16,
          children: [
            // AR Aging Matrix (Placeholder UI)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Accounts Receivable Aging',
                      style: TextStyle(color: AppColors.textPrimary, fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Outstanding balances grouped by age',
                      style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                    ),
                    const SizedBox(height: 18),
                    _buildAgingBar('Current', 'TZS 12.4M', 40, AppColors.successGreen),
                    const SizedBox(height: 12),
                    _buildAgingBar('1–30 days', 'TZS 4.0M', 13, AppColors.primaryBlue),
                    const SizedBox(height: 12),
                    _buildAgingBar('31–60 days', 'TZS 6.8M', 22, AppColors.warningAmber),
                    const SizedBox(height: 12),
                    _buildAgingBar('61–90 days', 'TZS 5.1M', 16, AppColors.warningAmber),
                    const SizedBox(height: 12),
                    _buildAgingBar('90+ days', 'TZS 2.9M', 9, AppColors.dangerRed),
                  ],
                ),
              ),
            ),
            // Top Debtor Clients
            Card(
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Largest Outstanding Clients',
                      style: TextStyle(color: AppColors.textPrimary, fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Immediate collection priorities for current BU',
                      style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                    ),
                    const SizedBox(height: 18),
                    if (state.activeInvoices.isEmpty)
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24.0),
                          child: Text('No outstanding clients', style: TextStyle(color: AppColors.textMuted)),
                        ),
                      )
                    else
                      ...state.activeInvoices.take(3).map((inv) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _buildClientDebtorItem(
                          name: inv.clientDisplayName,
                          subtitle: inv.isOverdue ? 'Overdue' : 'Current',
                          amount: inv.currencyCode == 'TZS' ? formatTzs(inv.balanceDue) : '${inv.currencyCode} ${inv.balanceDue.toStringAsFixed(2)}',
                          isOverdue: inv.isOverdue,
                        ),
                      )),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildCollectionUrgencyBanner(BuildContext context) {
    final now = DateTime.now();
    final dueSoonCount = state.activeInvoices.where((i) =>
        i.balanceDue > 0 &&
        !i.isOverdue &&
        i.dueDate.difference(now).inDays <= 3 &&
        i.status != InvoiceStatus.draft &&
        i.status != InvoiceStatus.proForma).length;

    final criticalOverdueCount = state.activeInvoices.where((i) =>
        i.balanceDue > 0 &&
        now.difference(i.dueDate).inDays > 30).length;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.subtleSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Row(
        children: [
          const Icon(Icons.shield_outlined, color: AppColors.primaryBlue, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Collection Urgency & AR Risk Monitor',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                ),
                Text(
                  '$dueSoonCount invoices due in next 72 hrs | $criticalOverdueCount invoices overdue > 30 days',
                  style: const TextStyle(color: AppColors.textMuted, fontSize: 11.5),
                ),
              ],
            ),
          ),
          Wrap(
            spacing: 8,
            children: [
              Chip(
                avatar: const Icon(Icons.timer_outlined, size: 14, color: AppColors.warningAmber),
                label: Text('$dueSoonCount Due Soon', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                backgroundColor: AppColors.warningBg,
                side: BorderSide.none,
              ),
              Chip(
                avatar: const Icon(Icons.warning_amber_rounded, size: 14, color: AppColors.dangerRed),
                label: Text('$criticalOverdueCount Critical Overdue', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.dangerRed)),
                backgroundColor: AppColors.dangerBg,
                side: BorderSide.none,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAgingBar(String label, String amount, int pct, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5)),
            Text('$amount ($pct%)', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: pct / 100,
            backgroundColor: AppColors.subtleSurface,
            valueColor: AlwaysStoppedAnimation<Color>(color),
            minHeight: 7,
          ),
        ),
      ],
    );
  }

  Widget _buildClientDebtorItem({
    required String name,
    required String subtitle,
    required String amount,
    required bool isOverdue,
  }) {
    return Row(
      children: [
        CircleAvatar(
          radius: 14,
          backgroundColor: isOverdue ? AppColors.dangerBg : AppColors.primaryBlueTint,
          child: Icon(
            isOverdue ? Icons.warning_amber_rounded : Icons.person_outline,
            size: 14,
            color: isOverdue ? AppColors.dangerRed : AppColors.primaryBlue,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              Text(subtitle, style: const TextStyle(color: AppColors.textMuted, fontSize: 11.5)),
            ],
          ),
        ),
        Text(
          amount,
          style: TextStyle(
            color: isOverdue ? AppColors.dangerRed : AppColors.textPrimary,
            fontWeight: FontWeight.w800,
            fontSize: 13,
          ),
        ),
      ],
    );
  }
}
