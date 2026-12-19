import 'package:flutter/material.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';
import '../bar_ui_kit.dart';
import 'pos_cashier_dialog.dart';
import 'staff_bills.dart';
import 'table_bill_dialog.dart';

/// Cashier & Bill Settlement Console.
class PosCashierView extends StatefulWidget {
  final BarWorkspaceSnapshot snapshot;
  final bool isSwahili;
  final bool canConfirmPayments;
  final VoidCallback onRefresh;
  final void Function(String message, {bool isError}) onNotify;

  const PosCashierView({
    super.key,
    required this.snapshot,
    required this.isSwahili,
    this.canConfirmPayments = true,
    required this.onRefresh,
    required this.onNotify,
  });

  @override
  State<PosCashierView> createState() => _PosCashierViewState();
}

class _PosCashierViewState extends State<PosCashierView> {
  String _statusFilter = 'ALL';

  Future<void> _amendLine(BarOrderModel order, BarOrderLineModel line, bool sw, {bool remove = false}) async {
    final available = widget.snapshot.products.where((p) => !p.isOutOfStock).toList();
    if (!remove && available.isEmpty) {
      widget.onNotify(sw ? 'Hakuna bidhaa mbadala yenye stokoo.' : 'No in-stock replacement products.', isError: true);
      return;
    }
    final reason = TextEditingController();
    final pin = TextEditingController();
    String? productId = remove ? null : available.first.id;
    final choice = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(builder: (context, refresh) => AlertDialog(
        title: Text(remove ? (sw ? 'Ondoa bidhaa' : 'Remove item') : (sw ? 'Badilisha bidhaa' : 'Replace item')),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          if (!remove) DropdownButtonFormField<String>(
            value: productId,
            isExpanded: true,
            decoration: InputDecoration(labelText: sw ? 'Bidhaa mbadala' : 'Replacement item'),
            items: [for (final product in available)
              DropdownMenuItem(value: product.id, child: Text('${product.name} · ${BarClassic.tzs(product.priceTzs)}', overflow: TextOverflow.ellipsis))],
            onChanged: (value) => refresh(() => productId = value),
          ),
          TextField(controller: reason, autofocus: true, maxLength: 100,
            decoration: InputDecoration(labelText: sw ? 'Sababu fupi' : 'Short reason', hintText: sw ? 'Mteja amebadili mawazo' : 'Customer changed mind')),
          TextField(controller: pin, obscureText: true, keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: sw ? 'PIN ya msimamizi' : 'Manager PIN')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(sw ? 'Rudi' : 'Cancel')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, reason.text.trim().isNotEmpty && pin.text.trim().isNotEmpty),
            child: Text(remove ? (sw ? 'Ondoa' : 'Remove') : (sw ? 'Badilisha' : 'Replace'))),
        ],
      )),
    );
    if (choice != true || !mounted) return;
    final result = remove
        ? await ApiService.voidBarOrderItem(orderId: order.id, itemId: line.id, reason: reason.text, managerPin: pin.text)
        : await ApiService.replaceBarOrderItem(orderId: order.id, itemId: line.id,
            replacementProductId: productId!,
            saleMode: (line.saleMode == 'SingleTot' || line.saleMode == 'DoubleTot') &&
                    available.firstWhere((p) => p.id == productId).allowTotSale
                ? line.saleMode
                : 'WholeUnit',
            quantity: line.quantity, reason: reason.text, managerPin: pin.text);
    reason.dispose();
    pin.dispose();
    if (result['success'] == true) {
      widget.onNotify(sw ? (remove ? 'Bidhaa imeondolewa kwenye bili.' : 'Bidhaa imebadilishwa kwenye bili ileile.')
          : (remove ? 'Item removed from this bill.' : 'Item replaced on the same bill.'));
      widget.onRefresh();
    } else {
      widget.onNotify((result['error'] ?? 'Change failed').toString(), isError: true);
    }
  }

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
        if(widget.snapshot.businessUnitId!=null) StaffBills(key:ValueKey(widget.snapshot.businessUnitId),
          venue:widget.snapshot.businessUnitId!,sw:sw,cashier:widget.canConfirmPayments,refresh:widget.onRefresh),
        MagiqueInteractiveKpiStrip(
          cards: [
            MagiqueInteractiveKpiCard(
              label: sw ? 'Bili Zote' : 'All Bills',
              value: '${allOrders.length}',
              subtitle: BarClassic.tzs(totalBilled),
              icon: Icons.point_of_sale_rounded,
              iconColor: AppColors.primaryBlue,
              iconBg: AppColors.primaryBlueTint,
              isSelected: _statusFilter == 'ALL',
              onTap: () => setState(() => _statusFilter = 'ALL'),
            ),
            MagiqueInteractiveKpiCard(
              label: sw ? 'Zinasubiri' : 'Unpaid',
              value: '${unpaidOrders.length}',
              subtitle: BarClassic.tzs(totalDue),
              badgeText: unpaidOrders.isNotEmpty ? (sw ? 'LIPIA' : 'DUE') : null,
              badgeColor: AppColors.dangerRed,
              icon: Icons.payments_outlined,
              iconColor: AppColors.dangerRed,
              iconBg: AppColors.dangerBg,
              isSelected: _statusFilter == 'UNPAID',
              onTap: () => setState(() => _statusFilter = _statusFilter == 'UNPAID' ? 'ALL' : 'UNPAID'),
            ),
            MagiqueInteractiveKpiCard(
              label: sw ? 'Zimelipwa' : 'Paid',
              value: '${paidOrders.length}',
              subtitle: BarClassic.tzs(totalPaid),
              icon: Icons.verified_rounded,
              iconColor: AppColors.successGreen,
              iconBg: AppColors.successBg,
              isSelected: _statusFilter == 'PAID',
              onTap: () => setState(() => _statusFilter = _statusFilter == 'PAID' ? 'ALL' : 'PAID'),
            ),
            MagiqueInteractiveKpiCard(
              label: sw ? 'Bili za Meza' : 'Table Tabs',
              value: '${tableTabOrders.length}',
              icon: Icons.table_restaurant_outlined,
              iconColor: AppColors.warningAmber,
              iconBg: AppColors.warningBg,
              isSelected: _statusFilter == 'TAB',
              onTap: () => setState(() => _statusFilter = _statusFilter == 'TAB' ? 'ALL' : 'TAB'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.base),

        MagiqueDataTable<BarOrderModel>(
          items: filteredOrders,
          itemId: (o) => o.id,
          title: sw ? 'Bili & Malipo' : 'Bills',
          isSwahili: sw,
          showDensityToggle: true,
          searchHint: sw ? 'Tafuta oda au meza...' : 'Search order or table...',
          searchMatcher: (o, q) =>
              shortOrder(o.orderNumber).contains(q) || o.orderNumber.toLowerCase().contains(q) ||
              o.tableOrTabLabel.toLowerCase().contains(q) ||
              o.waiterName.toLowerCase().contains(q),
          filterBar: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final entry in [
                  ('ALL', sw ? 'Zote' : 'All'),
                  ('UNPAID', sw ? 'Haijalipwa' : 'Unpaid'),
                  ('PAID', sw ? 'Imelipwa' : 'Paid'),
                  ('TAB', sw ? 'Meza' : 'Tabs'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      showCheckmark: false,
                      label: Text(entry.$2, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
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
          emptyTitle: sw ? 'Hakuna bili' : 'No bills',
          emptySubtitle: '',
          onRowTap: (o) => _showOrderDrawer(context, o, sw),
          columns: [
            MagiqueTableColumn<BarOrderModel>(
              id: 'order',
              label: sw ? 'ODA' : 'ORDER',
              sortable: true,
              comparator: (a, b) => a.orderNumber.compareTo(b.orderNumber),
              cellBuilder: (ctx, o) => Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(shortOrder(o.orderNumber), style: AppTypography.tabularStyle(fontSize: 12.5, fontWeight: FontWeight.w800)),
                  Text('${o.items.length} · ${o.waiterName}', style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                ],
              ),
            ),
            MagiqueTableColumn<BarOrderModel>(
              id: 'table',
              label: sw ? 'MEZA' : 'TABLE',
              cellBuilder: (ctx, o) => BarClassic.tag(o.tableOrTabLabel),
            ),
            MagiqueTableColumn<BarOrderModel>(
              id: 'total',
              label: sw ? 'JUMLA' : 'TOTAL',
              numeric: true,
              sortable: true,
              comparator: (a, b) => a.totalAmountTzs.compareTo(b.totalAmountTzs),
              cellBuilder: (ctx, o) => Text(BarClassic.tzs(o.totalAmountTzs), style: AppTypography.tabularStyle(fontSize: 12.5, fontWeight: FontWeight.w800)),
            ),
            MagiqueTableColumn<BarOrderModel>(
              id: 'status',
              label: sw ? 'HALI' : 'STATUS',
              cellBuilder: (ctx, o) {
                final isPaid = o.paymentStatus == 'Paid';
                return MagiqueStatusBadge.trafficLight(
                  status: isPaid ? (sw ? 'Imelipwa' : 'Paid') : (sw ? 'Haijalipwa' : 'Unpaid'),
                  tone: isPaid ? TrafficLightTone.green : TrafficLightTone.red,
                );
              },
            ),
            MagiqueTableColumn<BarOrderModel>(
              id: 'actions',
              label: sw ? 'HATUA' : 'ACTION',
              isActionColumn: true,
              cellBuilder: (ctx, o) {
                final isPaid = o.paymentStatus == 'Paid';
                if (widget.snapshot.businessUnitId != null && !isPaid) {
                  return Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(tooltip: sw ? 'Chapisha / Gawa bili' : 'Print / split bill',
                      icon: const Icon(Icons.call_split), onPressed: () => TableBillDialog.show(context,
                        order: o, venue: widget.snapshot.businessUnitId!, sw: sw,
                        refresh: widget.onRefresh, canPay: widget.canConfirmPayments)),
                    TextButton(onPressed: () => _showOrderDrawer(context, o, sw), child: Text(sw ? 'Angalia' : 'View')),
                  ]);
                }
                if (isPaid || !widget.canConfirmPayments) {
                  return SizedBox(
                    height: 48,
                    child: OutlinedButton(
                      onPressed: () => _showOrderDrawer(context, o, sw),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        side: const BorderSide(color: AppColors.borderLight),
                      ),
                      child: Text(sw ? 'Angalia' : 'View', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                    ),
                  );
                }
                return SizedBox(
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: () => PosCashierPaymentDialog.show(
                      context: context,
                      order: o,
                      businessUnitId: widget.snapshot.businessUnitId,
                      isSwahili: sw,
                      onSuccess: widget.onRefresh,
                      onNotify: widget.onNotify,
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.successGreen,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      shape: RoundedRectangleBorder(borderRadius: AppRadius.radiusSm),
                    ),
                    icon: const Icon(Icons.payments_outlined, size: 15),
                    label: Text(
                      sw ? 'Lipa · ${BarClassic.tzs(o.balanceDueTzs)}' : 'Pay · ${BarClassic.tzs(o.balanceDueTzs)}',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                    ),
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
      title: shortOrder(order.orderNumber),
      subtitle: '${order.orderNumber} · ${order.tableOrTabLabel} · ${order.waiterName}',
      icon: Icons.receipt_long_rounded,
      iconColor: AppColors.primaryBlue,
      badge: MagiqueStatusBadge.trafficLight(
        status: isPaid ? (sw ? 'Imelipwa' : 'Paid') : (sw ? 'Haijalipwa' : 'Unpaid'),
        tone: isPaid ? TrafficLightTone.green : TrafficLightTone.red,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MagiqueDetailSection(
            title: sw ? 'Malipo' : 'Payment',
            children: [
              MagiqueDetailKeyValueRow(label: sw ? 'Jumla' : 'Total', value: BarClassic.tzs(order.totalAmountTzs), isTabular: true),
              MagiqueDetailKeyValueRow(label: sw ? 'Imelipwa' : 'Paid', value: BarClassic.tzs(order.paidAmountTzs), isTabular: true),
              MagiqueDetailKeyValueRow(
                label: sw ? 'Salio' : 'Balance',
                value: BarClassic.tzs(order.balanceDueTzs),
                isTabular: true,
                valueColor: order.balanceDueTzs > 0 ? AppColors.dangerRed : AppColors.successGreen,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (widget.snapshot.businessUnitId != null)
            OutlinedButton.icon(
              onPressed: () => TableBillDialog.show(context, order: order,
                venue: widget.snapshot.businessUnitId!, sw: sw, refresh: widget.onRefresh,
                canPay: widget.canConfirmPayments),
              icon: const Icon(Icons.call_split),
              label: Text(sw ? 'Chapisha / Gawa / Lipa' : 'Print / split / pay'),
            ),
          MagiqueDetailSection(
            title: '${sw ? 'Vinywaji' : 'Items'} (${order.items.length})',
            children: [
              for (final line in order.items)
                Row(children: [
                  Expanded(child: MagiqueDetailKeyValueRow(
                    label: '${line.quantity}x ${line.itemName}${line.isVoided ? (sw ? ' · Imeondolewa' : ' · Removed') : ''}',
                    value: BarClassic.tzs(line.lineTotalTzs),
                    isTabular: true,
                  )),
                  if (widget.canConfirmPayments && (order.status == 'Open' || (order.status == 'Completed' && order.paymentStatus != 'Paid')) && !line.isVoided) ...[
                    IconButton(tooltip: sw ? 'Badilisha' : 'Replace', onPressed: () => _amendLine(order, line, sw),
                      icon: const Icon(Icons.swap_horiz_rounded, color: AppColors.primaryBlue, size: 20)),
                    IconButton(tooltip: sw ? 'Ondoa bidhaa' : 'Remove item', onPressed: () => _amendLine(order, line, sw, remove: true),
                      icon: const Icon(Icons.delete_outline_rounded, color: AppColors.dangerRed, size: 20)),
                  ],
                ]),
            ],
          ),
        ],
      ),
      footerActions: (isPaid || !widget.canConfirmPayments)
          ? null
          : [
              SizedBox(
                height: 48,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(context).pop();
                    PosCashierPaymentDialog.show(
                      context: context,
                      order: order,
                      businessUnitId: widget.snapshot.businessUnitId,
                      isSwahili: sw,
                      onSuccess: widget.onRefresh,
                      onNotify: widget.onNotify,
                    );
                  },
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.successGreen, foregroundColor: Colors.white),
                  icon: const Icon(Icons.payments_outlined, size: 16),
                  label: Text(sw ? 'Pokea Malipo' : 'Collect Pay'),
                ),
              ),
            ],
    );
  }
}
