import 'package:flutter/material.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';
import '../bar_ui_kit.dart';
import 'pos_cashier_dialog.dart';
import 'staff_bills.dart';
import 'pos_reports.dart';
import 'table_bill_dialog.dart';
import 'cashier_workspace.dart';

/// Cashier & Bill Settlement Console.
class PosCashierView extends StatefulWidget {
  final BarWorkspaceSnapshot snapshot;
  final bool isSwahili;
  final bool canConfirmPayments;
  final VoidCallback onRefresh;
  final void Function(String message, {bool isError}) onNotify;
  final VoidCallback? onPrinterSettings, onLock, onSignOut, onLanguage;

  const PosCashierView({
    super.key,
    required this.snapshot,
    required this.isSwahili,
    this.canConfirmPayments = true,
    required this.onRefresh,
    required this.onNotify,
    this.onPrinterSettings, this.onLock, this.onSignOut, this.onLanguage,
  });

  @override
  State<PosCashierView> createState() => _PosCashierViewState();
}

class _PosCashierViewState extends State<PosCashierView> {

  Future<void> _amendLine(BarOrderModel order, BarOrderLineModel line, bool sw, {bool remove = false}) async {
    final available = widget.snapshot.products.toList();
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
    final venue = widget.snapshot.businessUnitId;
    if (venue == null) return Text(sw ? 'Chagua eneo' : 'Choose a venue');
    return CashierWorkspace(
      key: ValueKey('$venue:${ApiService.currentUserId}'),
      snapshot: widget.snapshot,
      isSwahili: sw,
      canConfirmPayments: widget.canConfirmPayments,
      onRefresh: widget.onRefresh,
      onNotify: widget.onNotify,
      onPrinterSettings: widget.onPrinterSettings,
      onLock: widget.onLock,
      onSignOut: widget.onSignOut,
      onLanguage: widget.onLanguage,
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
