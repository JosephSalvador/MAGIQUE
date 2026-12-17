import 'package:flutter/material.dart';
import 'package:magique_core/core/models/invoice_models.dart';
import 'package:magique_core/core/state/invoice_state.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/core/utils/responsive.dart';
import 'invoice_detail_drawer.dart';

class InvoiceDashboardView extends StatelessWidget {
  final InvoiceState state;

  const InvoiceDashboardView({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final sw = state.appState.isSwahili;
    final receivableInvoices = state.activeInvoices.where((i) => i.isReceivable).toList();
    final unpaidReceivables = receivableInvoices.where((i) => i.balanceDue > 0).toList()
      ..sort((a, b) => b.balanceDue.compareTo(a.balanceDue));

    final totalBilled = receivableInvoices.fold<double>(0.0, (s, i) => s + i.grandTotal);
    final totalCollected = receivableInvoices.fold<double>(0.0, (s, i) => s + i.amountPaid);
    final collectionRate = totalBilled > 0 ? ((totalCollected / totalBilled) * 100).clamp(0, 100) : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Collection Summary Strip
        _buildCollectionUrgencyBanner(context, receivableInvoices, sw),

        const SizedBox(height: 16),

        // 4 Summary Cards
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: ResponsiveGrid(
              desktopColumns: 4,
              tabletColumns: 2,
              mobileColumns: 1,
              spacing: 14,
              runSpacing: 12,
              children: [
                _buildKpiMiniCard(
                  label: sw ? 'IMELIPWA' : 'COLLECTED',
                  value: '${collectionRate.toStringAsFixed(1)}%',
                  sub: formatTzs(totalCollected),
                  color: collectionRate >= 75 ? AppColors.successGreen : AppColors.warningAmber,
                ),
                _buildKpiMiniCard(
                  label: sw ? 'JUMLA' : 'TOTAL BILLED',
                  value: formatTzs(totalBilled),
                  sub: '${receivableInvoices.length} ${sw ? "ankara" : "bills"}',
                  color: AppColors.textPrimary,
                ),
                _buildKpiMiniCard(
                  label: sw ? 'MADENI' : 'UNPAID BILLS',
                  value: formatTzs(state.totalOutstandingBalance),
                  sub: '${unpaidReceivables.length} ${sw ? "zinasubiri" : "unpaid"}',
                  color: state.totalOutstandingBalance > 0 ? AppColors.warningAmber : AppColors.successGreen,
                ),
                _buildKpiMiniCard(
                  label: sw ? 'NUKUU' : 'QUOTES',
                  value: '${state.activeInvoices.where((i) => i.status != InvoiceStatus.cancelled && (i.documentType == DocumentType.proForma || i.documentType == DocumentType.quotation)).length}',
                  sub: 'Pro-Forma',
                  color: AppColors.primaryBlue,
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 16),

        // Bill Age & Top Unpaid
        ResponsiveGrid(
          desktopColumns: 2,
          tabletColumns: 1,
          mobileColumns: 1,
          spacing: 16,
          runSpacing: 16,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: Builder(
                  builder: (context) {
                    final now = DateTime.now();
                    double currentBal = 0.0;
                    double days1to30 = 0.0;
                    double days31to60 = 0.0;
                    double days61to90 = 0.0;
                    double days90plus = 0.0;

                    for (final inv in unpaidReceivables) {
                      final overdueDays = now.difference(inv.dueDate).inDays;
                      if (overdueDays <= 0) {
                        currentBal += inv.balanceDue;
                      } else if (overdueDays <= 30) {
                        days1to30 += inv.balanceDue;
                      } else if (overdueDays <= 60) {
                        days31to60 += inv.balanceDue;
                      } else if (overdueDays <= 90) {
                        days61to90 += inv.balanceDue;
                      } else {
                        days90plus += inv.balanceDue;
                      }
                    }

                    final totalAr = currentBal + days1to30 + days31to60 + days61to90 + days90plus;
                    int pct(double val) => totalAr > 0 ? ((val / totalAr) * 100).round() : 0;

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          sw ? 'Umri wa Madeni' : 'Bill Age',
                          style: const TextStyle(color: AppColors.textPrimary, fontSize: 16, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 16),
                        if (totalAr <= 0)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 24),
                            child: Center(
                              child: Text(
                                sw ? 'Yote yamelipwa' : 'All paid',
                                style: const TextStyle(color: AppColors.textMuted, fontSize: 12.5),
                              ),
                            ),
                          )
                        else ...[
                          _buildAgingBar(sw ? 'Sasa' : 'Current', formatTzs(currentBal), pct(currentBal), AppColors.successGreen),
                          const SizedBox(height: 12),
                          _buildAgingBar(sw ? 'Siku 1–30' : '1–30d', formatTzs(days1to30), pct(days1to30), AppColors.warningAmber),
                          const SizedBox(height: 12),
                          _buildAgingBar(sw ? 'Siku 31–60' : '31–60d', formatTzs(days31to60), pct(days31to60), AppColors.warningAmber),
                          const SizedBox(height: 12),
                          _buildAgingBar(sw ? 'Siku 61–90' : '61–90d', formatTzs(days61to90), pct(days61to90), AppColors.dangerRed),
                          const SizedBox(height: 12),
                          _buildAgingBar(sw ? 'Siku 90+' : '90+d', formatTzs(days90plus), pct(days90plus), AppColors.dangerRed),
                        ],
                      ],
                    );
                  },
                ),
              ),
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sw ? 'Wadaiwa Wakuu' : 'Top Unpaid',
                      style: const TextStyle(color: AppColors.textPrimary, fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 16),
                    if (unpaidReceivables.isEmpty)
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24.0),
                          child: Text(
                            sw ? 'Hakuna madeni' : 'All paid',
                            style: const TextStyle(color: AppColors.textMuted),
                          ),
                        ),
                      )
                    else
                      ...unpaidReceivables.take(5).map((inv) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: InkWell(
                              onTap: () => InvoiceDetailDrawer.show(
                                context,
                                invoice: inv,
                                state: state,
                                onRefresh: () {},
                              ),
                              borderRadius: BorderRadius.circular(8),
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(minHeight: 48),
                                child: _buildClientDebtorItem(
                                  name: '${inv.clientDisplayName} (${inv.invoiceNumber})',
                                  subtitle: '${inv.isOverdue ? (sw ? "Imechelewa" : "Overdue") : (sw ? "Inasubiri" : "Waiting")} · ${inv.dueDate.toString().split(" ")[0]}',
                                  amount: inv.formatAmount(inv.balanceDue),
                                  isOverdue: inv.isOverdue,
                                ),
                              ),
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

  Widget _buildKpiMiniCard({
    required String label,
    required String value,
    required String sub,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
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
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: AppColors.textMuted,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: AppTypography.tabularStyle(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: color,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 3),
          Text(
            sub,
            style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildCollectionUrgencyBanner(BuildContext context, List<Invoice> receivables, bool sw) {
    final now = DateTime.now();
    final dueSoonCount = receivables.where((i) =>
        i.balanceDue > 0 &&
        !i.isOverdue &&
        i.dueDate.difference(now).inDays <= 3).length;

    final criticalOverdueCount = receivables.where((i) =>
        i.balanceDue > 0 &&
        now.difference(i.dueDate).inDays > 30).length;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.subtleSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isNarrow = constraints.maxWidth < 620;
          final header = Row(
            children: [
              const Icon(Icons.account_balance_wallet_outlined, color: AppColors.primaryBlue, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  sw ? 'Madeni' : 'Unpaid Bills',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                ),
              ),
            ],
          );

          final badges = Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              Chip(
                avatar: const Icon(Icons.timer_outlined, size: 14, color: AppColors.warningAmber),
                label: Text(
                  sw ? '$dueSoonCount Zinakaribia' : '$dueSoonCount Due Soon',
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: AppColors.warningAmber),
                ),
                backgroundColor: AppColors.warningBg,
                side: BorderSide.none,
              ),
              Chip(
                avatar: const Icon(Icons.warning_amber_rounded, size: 14, color: AppColors.dangerRed),
                label: Text(
                  sw ? '$criticalOverdueCount Zimechelewa' : '$criticalOverdueCount Overdue',
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: AppColors.dangerRed),
                ),
                backgroundColor: AppColors.dangerBg,
                side: BorderSide.none,
              ),
            ],
          );

          if (isNarrow) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                header,
                const SizedBox(height: 10),
                badges,
              ],
            );
          }

          return Row(
            children: [
              Expanded(child: header),
              const SizedBox(width: 12),
              badges,
            ],
          );
        },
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
          radius: 16,
          backgroundColor: isOverdue ? AppColors.dangerBg : AppColors.warningBg,
          child: Icon(
            isOverdue ? Icons.warning_amber_rounded : Icons.schedule_rounded,
            size: 16,
            color: isOverdue ? AppColors.dangerRed : AppColors.warningAmber,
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
            color: isOverdue ? AppColors.dangerRed : AppColors.warningAmber,
            fontWeight: FontWeight.w800,
            fontSize: 13,
          ),
        ),
      ],
    );
  }
}
