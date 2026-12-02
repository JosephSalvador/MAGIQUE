import 'package:flutter/material.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';
import 'package:magique_core/core/models/bar_models.dart';
import '../bar_ui_kit.dart';
import 'pos_cashier_dialog.dart';

/// Cashier & Order Settlement Console (Matches Asset Management 4-Layer App Layout).
class PosCashierView extends StatefulWidget {
  final BarWorkspaceSnapshot snapshot;
  final bool isSwahili;
  final VoidCallback onRefresh;
  final void Function(String message, {bool isError}) onNotify;

  const PosCashierView({
    super.key,
    required this.snapshot,
    required this.isSwahili,
    required this.onRefresh,
    required this.onNotify,
  });

  @override
  State<PosCashierView> createState() => _PosCashierViewState();
}

class _PosCashierViewState extends State<PosCashierView> {
  String _statusFilter = 'ALL';

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;
    final allOrders = widget.snapshot.activeOrders.where((o) => o.status != 'Voided').toList();

    final unpaidOrders = allOrders.where((o) => o.paymentStatus != 'Paid').toList();
    final paidOrders = allOrders.where((o) => o.paymentStatus == 'Paid').toList();
    final tableTabOrders = allOrders.where((o) => o.paymentMode != 'PayFirst').toList();

    final totalBilled = allOrders.fold<double>(0.0, (s, o) => s + o.totalAmountTzs);
    final totalDue = unpaidOrders.fold<double>(0.0, (s, o) => s + o.balanceDueTzs);
    final totalPaid = paidOrders.fold<double>(0.0, (s, o) => s + o.paidAmountTzs);

    final filteredOrders = allOrders.where((o) {
      if (_statusFilter == 'UNPAID') return o.paymentStatus != 'Paid';
      if (_statusFilter == 'PAID') return o.paymentStatus == 'Paid';
      if (_statusFilter == 'TAB') return o.paymentMode != 'PayFirst';
      return true;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // LAYER 2: INTERACTIVE 4-CARD STATUS KPI STRIP
        MagiqueInteractiveKpiStrip(
          cards: [
            MagiqueInteractiveKpiCard(
              label: sw ? 'Bili Zote Leo' : 'All Active Bills',
              value: '${allOrders.length}',
              subtitle: BarClassic.tzs(totalBilled),
              icon: Icons.point_of_sale_rounded,
              iconColor: AppColors.primaryBlue,
              iconBg: AppColors.primaryBlueTint,
              isSelected: _statusFilter == 'ALL',
              onTap: () => setState(() => _statusFilter = 'ALL'),
            ),
            MagiqueInteractiveKpiCard(
              label: sw ? 'Zinasubiri Malipo' : 'Awaiting Payment',
              value: '${unpaidOrders.length}',
              subtitle: BarClassic.tzs(totalDue),
              badgeText: unpaidOrders.isNotEmpty ? (sw ? 'LIPIA' : 'DUE') : null,
              badgeColor: AppColors.warningAmber,
              icon: Icons.payments_outlined,
              iconColor: AppColors.warningAmber,
              iconBg: AppColors.warningBg,
              isSelected: _statusFilter == 'UNPAID',
              onTap: () => setState(() => _statusFilter = _statusFilter == 'UNPAID' ? 'ALL' : 'UNPAID'),
            ),
            MagiqueInteractiveKpiCard(
              label: sw ? 'Zilizolipwa (Paid)' : 'Settled & Paid',
              value: '${paidOrders.length}',
              subtitle: BarClassic.tzs(totalPaid),
              icon: Icons.verified_rounded,
              iconColor: AppColors.successGreen,
              iconBg: AppColors.successBg,
              isSelected: _statusFilter == 'PAID',
              onTap: () => setState(() => _statusFilter = _statusFilter == 'PAID' ? 'ALL' : 'PAID'),
            ),
            MagiqueInteractiveKpiCard(
              label: sw ? 'Bili za Meza (Tabs)' : 'Open Table Tabs',
              value: '${tableTabOrders.length}',
              icon: Icons.table_restaurant_outlined,
              iconColor: AppColors.purpleAccent,
              iconBg: AppColors.purpleAccent.withValues(alpha: 0.1),
              isSelected: _statusFilter == 'TAB',
              onTap: () => setState(() => _statusFilter = _statusFilter == 'TAB' ? 'ALL' : 'TAB'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.base),

        // LAYER 3: SEARCHABLE CASHIER DATA TABLE
        MagiqueDataTable<BarOrderModel>(
          items: filteredOrders,
          itemId: (o) => o.id,
          title: sw ? 'Orodha ya Bili & Malipo' : 'Cashier Settlement Registry',
          isSwahili: sw,
          showDensityToggle: true,
          searchHint: sw ? 'Tafuta namba ya oda, meza au mhudumu...' : 'Search order #, table or waiter...',
          searchMatcher: (o, q) =>
              o.orderNumber.toLowerCase().contains(q) ||
              o.tableOrTabLabel.toLowerCase().contains(q) ||
              o.waiterName.toLowerCase().contains(q),
          filterBar: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final entry in [
                  ('ALL', sw ? 'Zote' : 'All'),
                  ('UNPAID', sw ? 'Hazijalipwa' : 'Unpaid'),
                  ('PAID', sw ? 'Zimelipwa' : 'Paid'),
                  ('TAB', sw ? 'Meza (Tabs)' : 'Table Tabs'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      showCheckmark: false,
                      label: Text(entry.$2, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                      selected: _statusFilter == entry.$1,
                      onSelected: (_) => setState(() => _statusFilter = entry.$1),
                      selectedColor: AppColors.primaryBlue,
                      labelStyle: TextStyle(color: _statusFilter == entry.$1 ? Colors.white : AppColors.textPrimary),
                    ),
                  ),
              ],
            ),
          ),
          onClearExternalFilters: _statusFilter != 'ALL' ? () => setState(() => _statusFilter = 'ALL') : null,
          availablePageSizes: const [10, 20, 50],
          initialPageSize: 10,
          emptyTitle: sw ? 'Hakuna oda zinazosubiri malipo.' : 'No orders found in this view.',
          emptySubtitle: sw
              ? 'Oda mpya zinazotumwa kutoka POS Terminal zitaonekana hapa.'
              : 'Bills created in the POS Terminal appear here ready for payment.',
          onRowTap: (o) => _showOrderDrawer(context, o, sw),
          columns: [
            MagiqueTableColumn<BarOrderModel>(
              id: 'order',
              label: sw ? 'ODA #' : 'ORDER #',
              sortable: true,
              comparator: (a, b) => a.orderNumber.compareTo(b.orderNumber),
              cellBuilder: (ctx, o) => Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(o.orderNumber, style: AppTypography.tabularStyle(fontSize: 12.5, fontWeight: FontWeight.w800)),
                  Text('${o.items.length} items · ${o.waiterName}', style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                ],
              ),
            ),
            MagiqueTableColumn<BarOrderModel>(
              id: 'table',
              label: sw ? 'MEZA / TAB' : 'TABLE / TAB',
              cellBuilder: (ctx, o) => BarClassic.tag(o.tableOrTabLabel),
            ),
            MagiqueTableColumn<BarOrderModel>(
              id: 'total',
              label: sw ? 'JUMLA' : 'TOTAL BILL',
              numeric: true,
              sortable: true,
              comparator: (a, b) => a.totalAmountTzs.compareTo(b.totalAmountTzs),
              cellBuilder: (ctx, o) => Text(BarClassic.tzs(o.totalAmountTzs), style: AppTypography.tabularStyle(fontSize: 12.5, fontWeight: FontWeight.w800)),
            ),
            MagiqueTableColumn<BarOrderModel>(
              id: 'status',
              label: sw ? 'HALI' : 'PAYMENT',
              cellBuilder: (ctx, o) {
                final isPaid = o.paymentStatus == 'Paid';
                return BarClassic.tag(
                  isPaid ? (sw ? 'Imelipwa' : 'PAID') : (sw ? 'Haijalipwa' : 'UNPAID'),
                  bg: isPaid ? AppColors.successBg : AppColors.warningBg,
                  fg: isPaid ? AppColors.successGreen : AppColors.warningAmber,
                );
              },
            ),
            MagiqueTableColumn<BarOrderModel>(
              id: 'actions',
              label: sw ? 'HATUA' : 'ACTIONS',
              isActionColumn: true,
              cellBuilder: (ctx, o) {
                final isPaid = o.paymentStatus == 'Paid';
                if (isPaid) {
                  return OutlinedButton(
                    onPressed: () => _showOrderDrawer(context, o, sw),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      side: const BorderSide(color: AppColors.borderLight),
                    ),
                    child: Text(sw ? 'Kagua' : 'Inspect', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                  );
                }
                return ElevatedButton.icon(
                  onPressed: () => PosCashierPaymentDialog.show(
                    context: context,
                    order: o,
                    isSwahili: sw,
                    onSuccess: widget.onRefresh,
                    onNotify: widget.onNotify,
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryBlue,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    shape: RoundedRectangleBorder(borderRadius: AppRadius.radiusSm),
                  ),
                  icon: const Icon(Icons.payments_outlined, size: 14),
                  label: Text(
                    sw ? 'Lipa · ${BarClassic.tzs(o.balanceDueTzs)}' : 'Pay · ${BarClassic.tzs(o.balanceDueTzs)}',
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                  ),
                );
              },
            ),
          ],
        ),
      ],
    );
  }

  void _showOrderDrawer(BuildContext context, BarOrderModel order, bool sw) {
    final isPaid = order.paymentStatus == 'Paid';
    MagiqueDetailDrawer.show(
      context,
      title: order.orderNumber,
      subtitle: '${order.tableOrTabLabel} · ${order.waiterName}',
      icon: Icons.receipt_long_rounded,
      iconColor: AppColors.primaryBlue,
      badge: BarClassic.tag(
        isPaid ? 'PAID' : 'UNPAID',
        bg: isPaid ? AppColors.successBg : AppColors.warningBg,
        fg: isPaid ? AppColors.successGreen : AppColors.warningAmber,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MagiqueDetailSection(
            title: sw ? 'Muhtasari wa Malipo' : 'Settlement Summary',
            children: [
              MagiqueDetailKeyValueRow(label: sw ? 'Jumla ya Bili' : 'Total Amount', value: BarClassic.tzs(order.totalAmountTzs), isTabular: true),
              MagiqueDetailKeyValueRow(label: sw ? 'Kiasi Kilicholipwa' : 'Amount Paid', value: BarClassic.tzs(order.paidAmountTzs), isTabular: true),
              MagiqueDetailKeyValueRow(
                label: sw ? 'Salio Linalodaiwa' : 'Balance Due',
                value: BarClassic.tzs(order.balanceDueTzs),
                isTabular: true,
                valueColor: order.balanceDueTzs > 0 ? AppColors.dangerRed : AppColors.successGreen,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          MagiqueDetailSection(
            title: sw ? 'Vinywaji & Vyakula (${order.items.length})' : 'Order Line Items (${order.items.length})',
            children: [
              for (final line in order.items)
                MagiqueDetailKeyValueRow(
                  label: '${line.quantity}x ${line.itemName}',
                  value: BarClassic.tzs(line.lineTotalTzs),
                  isTabular: true,
                ),
            ],
          ),
        ],
      ),
      footerActions: isPaid
          ? null
          : [
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.of(context).pop();
                  PosCashierPaymentDialog.show(
                    context: context,
                    order: order,
                    isSwahili: sw,
                    onSuccess: widget.onRefresh,
                    onNotify: widget.onNotify,
                  );
                },
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryBlue, foregroundColor: Colors.white),
                icon: const Icon(Icons.payments_outlined, size: 16),
                label: Text(sw ? 'Kusanya Malipo Sasa' : 'Collect Payment'),
              ),
            ],
    );
  }
}
