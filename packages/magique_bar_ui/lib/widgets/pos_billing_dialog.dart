import 'package:flutter/material.dart';
import 'package:magique_core/magique_core.dart';
import 'package:magique_hardware/magique_hardware.dart';
import '../bar_ui_kit.dart';
import 'table_bill_dialog.dart';

/// Billing dialog matching MyPOS reference screenshots 09-11, 16-18.png.
/// Left: Active Orders with attendant grouping toggle, search, refresh, PENDING BILLS count.
/// Right: Selected items w/ checkboxes, Bill/Item Discount, Break Item, Split Bill, Void/Cancel Orders modal
///        (with explicit per-item Return-to-Stock toggle & Manager PIN), Cash Sale, Split Payments (incl. Prepaid), Print Bill.
class PosBillingDialog extends StatefulWidget {
  final BarWorkspaceSnapshot snapshot;
  final bool isSwahili;
  final Future<void> Function() onRefresh;
  final bool canApproveVoid;
  final bool embedded;

  const PosBillingDialog({
    super.key,
    required this.snapshot,
    required this.isSwahili,
    required this.onRefresh,
    required this.canApproveVoid,
    this.embedded = false,
  });

  static Future<void> show(
    BuildContext context, {
    required BarWorkspaceSnapshot snapshot,
    required bool isSwahili,
    required Future<void> Function() onRefresh,
    required bool canApproveVoid,
  }) =>
      showDialog<void>(
        context: context,
        builder: (_) => PosBillingDialog(
          snapshot: snapshot,
          isSwahili: isSwahili,
          onRefresh: onRefresh,
          canApproveVoid: canApproveVoid,
        ),
      );

  @override
  State<PosBillingDialog> createState() => _PosBillingDialogState();
}

class _PosBillingDialogState extends State<PosBillingDialog> {
  final _searchCtrl = TextEditingController();
  bool _groupByAttendant = false;
  String? _selectedOrderId;
  String? _selectedAttendant;
  final Set<String> _selectedItemIds = {};
  bool _busy = false;
  String? _statusMsg;

  List<BarOrderModel> get _activeOrders => widget.snapshot.activeOrders
      .where((o) => o.status.toLowerCase() != 'voided' && o.paymentStatus.toLowerCase() != 'paid')
      .toList();

  List<BarOrderModel> get _filteredOrders {
    final q = _searchCtrl.text.trim().toLowerCase();
    return _activeOrders.where((o) {
      if (q.isEmpty) return true;
      return o.orderNumber.toLowerCase().contains(q) ||
          o.tableOrTabLabel.toLowerCase().contains(q) ||
          o.waiterName.toLowerCase().contains(q);
    }).toList();
  }

  List<BarOrderModel> get _currentScopeOrders {
    if (_groupByAttendant && _selectedAttendant != null) {
      return _activeOrders.where((o) => o.waiterName == _selectedAttendant).toList();
    }
    final o = _activeOrders.where((x) => x.id == _selectedOrderId).firstOrNull;
    return o == null ? [] : [o];
  }

  List<BarOrderLineModel> get _scopeItems =>
      _currentScopeOrders.expand((o) => o.items.where((i) => !i.isVoided)).toList();

  @override
  void initState() {
    super.initState();
    _selectedOrderId = _activeOrders.firstOrNull?.id;
    _selectAll();
  }

  void _selectAll() {
    _selectedItemIds
      ..clear()
      ..addAll(_scopeItems.map((i) => i.id));
  }

  Future<void> _printBill() async {
    final order = _currentScopeOrders.firstOrNull;
    if (order == null) return;
    setState(() { _busy = true; _statusMsg = null; });
    try {
      final snap = await BarV2Api.printCustomerBill(order.id);
      if (snap['error'] != null) throw StateError(snap['error'].toString());
      await BarBill.printCustomerBill(snap, copy: (snap['copyNumber'] as num?)?.toInt() ?? 0);
      if (mounted) {
        setState(() => _statusMsg = widget.isSwahili
            ? 'Bili imeprinted (haijafunga oda wala haijalipwa).'
            : 'Bill sent to printer (order remains open & unpaid).');
      }
    } catch (e) {
      if (mounted) setState(() => _statusMsg = '${widget.isSwahili ? 'Print imeshindwa' : 'Print failed'}: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openCashOrSplitPayment({required bool split}) async {
    final order = _currentScopeOrders.firstOrNull;
    if (order == null) return;
    final due = order.balanceDueTzs;
    final amt1Ctrl = TextEditingController(text: due.toStringAsFixed(0));
    final amt2Ctrl = TextEditingController(text: '0');
    final ref2Ctrl = TextEditingController();
    final pinCtrl = TextEditingController();
    String method2 = 'M-Pesa';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(split
              ? (widget.isSwahili ? 'Split Payments (${order.orderNumber})' : 'Split Payments (${order.orderNumber})')
              : (widget.isSwahili ? 'Cash Sale (${order.orderNumber})' : 'Cash Sale (${order.orderNumber})')),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('${widget.isSwahili ? 'Salio la Kulipa' : 'Payable'}: TZS ${BarClassic.tzs(due)}',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
            const SizedBox(height: 10),
            TextField(controller: amt1Ctrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Cash (TZS)', border: OutlineInputBorder(), isDense: true)),
            if (split) ...[
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: method2,
                decoration: const InputDecoration(labelText: 'Second Method', border: OutlineInputBorder(), isDense: true),
                items: const [
                  DropdownMenuItem(value: 'M-Pesa', child: Text('M-Pesa')),
                  DropdownMenuItem(value: 'Mixx by Yas', child: Text('Mixx by Yas')),
                  DropdownMenuItem(value: 'Airtel Money', child: Text('Airtel Money')),
                  DropdownMenuItem(value: 'Card', child: Text('Card')),
                  DropdownMenuItem(value: 'Prepaid', child: Text('Prepaid')),
                ],
                onChanged: (v) => setD(() => method2 = v ?? 'M-Pesa'),
              ),
              const SizedBox(height: 8),
              TextField(controller: amt2Ctrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: '$method2 (TZS)', border: const OutlineInputBorder(), isDense: true)),
              const SizedBox(height: 8),
              TextField(controller: ref2Ctrl, decoration: const InputDecoration(labelText: 'Ref # (optional)', border: OutlineInputBorder(), isDense: true)),
            ],
            const SizedBox(height: 8),
            TextField(controller: pinCtrl, obscureText: true, keyboardType: TextInputType.number, maxLength: 4, decoration: InputDecoration(labelText: widget.isSwahili ? 'PIN ya Cashier' : 'Cashier PIN', border: const OutlineInputBorder(), isDense: true)),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('CONFIRM')),
          ],
        ),
      ),
    );
    if (ok != true) return;

    final a1 = double.tryParse(amt1Ctrl.text.trim().replaceAll(',', '')) ?? 0;
    final a2 = split ? (double.tryParse(amt2Ctrl.text.trim().replaceAll(',', '')) ?? 0) : 0;
    final lines = <Map<String, dynamic>>[
      if (a1 > 0) {'amountTzs': a1, 'paymentMethod': 'Cash'},
      if (a2 > 0) {'amountTzs': a2, 'paymentMethod': method2, if (ref2Ctrl.text.trim().isNotEmpty) 'referenceCode': ref2Ctrl.text.trim()},
    ];
    if (lines.isEmpty) return;

    setState(() { _busy = true; _statusMsg = null; });
    final res = await BarV2Api.recordSplitPayments(
      order.id,
      payments: lines,
      clientRequestId: 'sp-${order.id}-${DateTime.now().microsecondsSinceEpoch}',
      pin: pinCtrl.text.trim(),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (res['error'] != null) {
      setState(() => _statusMsg = res['error'].toString());
      return;
    }
    setState(() => _statusMsg = widget.isSwahili ? 'Malipo yamekamilika!' : 'Payment recorded!');
    await widget.onRefresh();
  }

  Future<void> _openDiscountDialog({required bool itemLevel}) async {
    final order = _currentScopeOrders.firstOrNull;
    if (order == null) return;
    final item = itemLevel
        ? _scopeItems.where((i) => _selectedItemIds.contains(i.id)).firstOrNull
        : null;
    if (itemLevel && item == null) return;

    double pct = 0;
    final fixedCtrl = TextEditingController();
    final reasonCtrl = TextEditingController(text: 'Discount');
    final pinCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          backgroundColor: const Color(0xFFF3F4F6),
          title: Text(itemLevel ? 'ITEM DISCOUNT MANAGER' : 'DISCOUNT MANAGER'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Wrap(spacing: 6, children: [
              for (final p in [5.0, 20.0, 50.0, 100.0])
                ChoiceChip(
                  label: Text('${p.toInt()}%'),
                  selected: pct == p,
                  onSelected: (_) => setD(() { pct = p; fixedCtrl.clear(); }),
                ),
            ]),
            const SizedBox(height: 10),
            TextField(controller: fixedCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Fixed Discount (TZS)', border: OutlineInputBorder(), isDense: true)),
            const SizedBox(height: 8),
            TextField(controller: reasonCtrl, decoration: const InputDecoration(labelText: 'Reason', border: OutlineInputBorder(), isDense: true)),
            const SizedBox(height: 8),
            TextField(controller: pinCtrl, obscureText: true, keyboardType: TextInputType.number, maxLength: 4, decoration: const InputDecoration(labelText: 'Manager PIN', border: OutlineInputBorder(), isDense: true)),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('CLOSE')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFACC15), foregroundColor: Colors.black),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('SET', style: TextStyle(fontWeight: FontWeight.w900)),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    if (itemLevel && item != null) {
      final res = await BarV2Api.applyItemDiscount(
        order.id,
        item.id,
        discountPercent: pct > 0 ? pct : null,
        discountTzs: double.tryParse(fixedCtrl.text.trim()),
        reason: reasonCtrl.text.trim(),
        pin: pinCtrl.text.trim(),
      );
      if (mounted) {
        setState(() => _statusMsg = res['error']?.toString() ?? 'Item discount applied.');
      }
      await widget.onRefresh();
    } else {
      final amt = pct > 0
          ? order.totalAmountTzs * pct / 100
          : (double.tryParse(fixedCtrl.text.trim()) ?? 0);
      final res = await BarV2Api.applyBillDiscount(order.id, amt, reasonCtrl.text.trim(), pinCtrl.text.trim());
      if (mounted) setState(() => _statusMsg = res['error']?.toString() ?? 'Bill discount applied.');
      await widget.onRefresh();
    }
  }

  Future<void> _openBreakItemDialog() async {
    final order = _currentScopeOrders.firstOrNull;
    final item = _scopeItems.where((i) => _selectedItemIds.contains(i.id) && i.quantity > 1).firstOrNull;
    if (order == null || item == null) {
      setState(() => _statusMsg = widget.isSwahili
          ? 'Chagua bidhaa yenye qty > 1 ili kuigawa.'
          : 'Select an item with qty > 1 to break.');
      return;
    }
    final ctrl = TextEditingController(text: '1');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('BREAK ITEM: ${item.itemName} (Qty ${item.quantity})'),
        content: TextField(controller: ctrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Split Quantity', border: OutlineInputBorder())),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Break')),
        ],
      ),
    );
    if (ok != true) return;
    final splitQty = int.tryParse(ctrl.text.trim()) ?? 0;
    final res = await BarV2Api.breakOrderItem(order.id, item.id, splitQty);
    if (mounted) setState(() => _statusMsg = res['error']?.toString() ?? 'Item broken successfully.');
    await widget.onRefresh();
  }

  /// Cancel Orders modal matching reference screenshot 18.png.
  Future<void> _openCancelOrdersDialog() async {
    final order = _currentScopeOrders.firstOrNull;
    if (order == null) return;
    final items = _scopeItems.where((i) => _selectedItemIds.contains(i.id)).toList();
    if (items.isEmpty) return;
    final reasonCtrl = TextEditingController(text: 'Cancelled');
    final pinCtrl = TextEditingController();
    bool returnToStock = false;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text('CANCEL ORDERS — ${order.orderNumber}'),
          content: SizedBox(
            width: 420,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Attendant: ${order.waiterName}', style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              TextField(controller: reasonCtrl, decoration: const InputDecoration(labelText: 'Reason (Mandatory)', border: OutlineInputBorder(), isDense: true)),
              const SizedBox(height: 8),
              SizedBox(
                height: 150,
                child: ListView(children: [
                  for (final i in items)
                    ListTile(
                      dense: true,
                      title: Text(i.itemName, style: const TextStyle(color: Color(0xFFB91C1C), fontWeight: FontWeight.w700)),
                      trailing: Text('Qty ${i.quantity}'),
                    ),
                ]),
              ),
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: returnToStock,
                onChanged: (v) => setD(() => returnToStock = v ?? false),
                title: Text(widget.isSwahili
                    ? 'Rudisha stock (ikiwa haijafunguliwa/haijatolewa)'
                    : 'Return items to stock (explicit reversal)'),
              ),
              TextField(controller: pinCtrl, obscureText: true, keyboardType: TextInputType.number, maxLength: 4, decoration: const InputDecoration(labelText: 'Manager Approval PIN', border: OutlineInputBorder(), isDense: true)),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFACC15), foregroundColor: Colors.black),
              onPressed: () => Navigator.pop(ctx, true),
              icon: const Icon(Icons.delete_forever),
              label: const Text('VOID', style: TextStyle(fontWeight: FontWeight.w900)),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final res = await BarV2Api.voidOrderOrItems(
      order.id,
      reason: reasonCtrl.text.trim(),
      returnToStock: returnToStock,
      pin: pinCtrl.text.trim(),
      items: [for (final i in items) {'itemId': i.id, 'returnToStock': returnToStock}],
    );
    if (mounted) setState(() => _statusMsg = res['error']?.toString() ?? 'Cancellation completed.');
    await widget.onRefresh();
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;
    final filtered = _filteredOrders;
    final items = _scopeItems;
    final selectedItems = items.where((i) => _selectedItemIds.contains(i.id)).toList();
    final totalQty = selectedItems.fold<int>(0, (s, i) => s + i.quantity);
    final totalAmt = selectedItems.fold<double>(0, (s, i) => s + i.lineTotalTzs);

    // Group by attendant
    final grouped = <String, List<BarOrderModel>>{};
    for (final o in filtered) {
      grouped.putIfAbsent(o.waiterName, () => []).add(o);
    }

    final content = SizedBox(
        width: widget.embedded ? double.infinity : 1180,
        height: widget.embedded ? double.infinity : 680,
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              color: const Color(0xFF0F2038),
              child: Row(children: [
                Text(sw ? 'BILLING & MALIPO' : 'POS BILLING', style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900)),
                const Spacer(),
                if (_statusMsg != null)
                  Flexible(child: Text(_statusMsg!, style: const TextStyle(color: Color(0xFFFACC15), fontWeight: FontWeight.w700, fontSize: 12), overflow: TextOverflow.ellipsis)),
                if (!widget.embedded) IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close, color: Colors.white)),
              ]),
            ),
            Expanded(
              child: Row(children: [
                // LEFT: ACTIVE ORDERS
                SizedBox(
                  width: 340,
                  child: Column(children: [
                    Container(
                      width: double.infinity,
                      color: const Color(0xFFD1D5DB),
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: const Text('ACTIVE ORDERS', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w900)),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(6),
                      child: Row(children: [
                        IconButton(
                          tooltip: sw ? 'Kwa Mhudumu' : 'Group by Attendant',
                          isSelected: _groupByAttendant,
                          icon: Icon(_groupByAttendant ? Icons.groups : Icons.list_alt),
                          onPressed: () => setState(() {
                            _groupByAttendant = !_groupByAttendant;
                            _selectedAttendant = grouped.keys.firstOrNull;
                            _selectAll();
                          }),
                        ),
                        Expanded(
                          child: TextField(
                            controller: _searchCtrl,
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(
                              filled: true,
                              fillColor: Color(0xFFFEF08A),
                              hintText: 'Search...',
                              border: OutlineInputBorder(),
                              isDense: true,
                              contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                            ),
                          ),
                        ),
                        IconButton(icon: const Icon(Icons.refresh), onPressed: widget.onRefresh),
                      ]),
                    ),
                    Expanded(
                      child: _groupByAttendant
                          ? ListView(children: [
                              for (final entry in grouped.entries)
                                ListTile(
                                  dense: true,
                                  selected: _selectedAttendant == entry.key,
                                  selectedTileColor: const Color(0xFFE5E7EB),
                                  leading: const Text('ALL', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11)),
                                  title: Text(entry.key, style: const TextStyle(fontWeight: FontWeight.w700)),
                                  trailing: Text(BarClassic.tzs(entry.value.fold<double>(0, (s, o) => s + o.balanceDueTzs)),
                                      style: const TextStyle(fontWeight: FontWeight.w800)),
                                  onTap: () => setState(() { _selectedAttendant = entry.key; _selectAll(); }),
                                ),
                            ])
                          : ListView.builder(
                              itemCount: filtered.length,
                              itemBuilder: (_, i) {
                                final o = filtered[i];
                                return ListTile(
                                  dense: true,
                                  selected: _selectedOrderId == o.id,
                                  selectedTileColor: const Color(0xFFE5E7EB),
                                  leading: Text(o.tableOrTabLabel.isNotEmpty ? o.tableOrTabLabel : o.orderNumber.split('-').last,
                                      style: const TextStyle(fontWeight: FontWeight.w900)),
                                  title: Text(o.waiterName, style: const TextStyle(fontSize: 13)),
                                  trailing: Text(BarClassic.tzs(o.balanceDueTzs), style: const TextStyle(fontWeight: FontWeight.w800)),
                                  onTap: () => setState(() { _selectedOrderId = o.id; _selectAll(); }),
                                );
                              },
                            ),
                    ),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(8),
                      color: const Color(0xFFD1D5DB),
                      child: Text(
                        'PENDING BILLS : ${_groupByAttendant ? grouped.length : filtered.length}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                  ]),
                ),
                const VerticalDivider(width: 1),
                // RIGHT: ITEMS & ACTIONS
                Expanded(
                  child: Column(children: [
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          color: Colors.black,
                          child: Text(
                            _groupByAttendant ? (_selectedAttendant ?? 'ALL') : (_currentScopeOrders.firstOrNull?.orderNumber ?? '<< SELECT TABLE >>'),
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900),
                          ),
                        ),
                        ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFACC15), foregroundColor: Colors.black), onPressed: () => _openDiscountDialog(itemLevel: false), child: const Text('BILL DISCOUNT', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12))),
                        ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFED7AA), foregroundColor: Colors.black), onPressed: () => _openDiscountDialog(itemLevel: true), child: const Text('ITEM DISCOUNT', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12))),
                        ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFDE68A), foregroundColor: Colors.black), onPressed: _openBreakItemDialog, child: const Text('BREAK ITEM', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12))),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF06B6D4), foregroundColor: Colors.black),
                          onPressed: _currentScopeOrders.firstOrNull == null
                              ? null
                              : () => TableBillDialog.show(
                                    context,
                                    order: _currentScopeOrders.first,
                                    venue: widget.snapshot.businessUnitId ?? '',
                                    sw: widget.isSwahili,
                                    refresh: () {
                                      widget.onRefresh();
                                    },
                                  ),
                          child: const Text('SPLIT BILL', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                        ),
                        ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEF4444), foregroundColor: Colors.white), onPressed: _openCancelOrdersDialog, child: const Text('VOID', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12))),
                        OutlinedButton(
                          onPressed: () => setState(() {
                            if (_selectedItemIds.length == items.length) {
                              _selectedItemIds.clear();
                            } else {
                              _selectAll();
                            }
                          }),
                          child: Text(_selectedItemIds.length == items.length ? 'Unselect All' : 'Select All'),
                        ),
                      ]),
                    ),
                    const Divider(height: 1),
                    Expanded(
                      child: SingleChildScrollView(
                        child: DataTable(
                          headingRowHeight: 34,
                          dataRowMinHeight: 34,
                          dataRowMaxHeight: 40,
                          columnSpacing: 18,
                          columns: const [
                            DataColumn(label: Text('Product')),
                            DataColumn(label: Text('Qty'), numeric: true),
                            DataColumn(label: Text('Price'), numeric: true),
                            DataColumn(label: Text('Amount'), numeric: true),
                            DataColumn(label: Text('Pick')),
                          ],
                          rows: [
                            for (final i in items)
                              DataRow(
                                selected: _selectedItemIds.contains(i.id),
                                cells: [
                                  DataCell(Text(i.itemName, style: const TextStyle(fontWeight: FontWeight.w600))),
                                  DataCell(Text('${i.quantity}')),
                                  DataCell(Text(BarClassic.tzs(i.unitPriceTzs))),
                                  DataCell(Text(BarClassic.tzs(i.lineTotalTzs), style: const TextStyle(fontWeight: FontWeight.w700))),
                                  DataCell(Checkbox(
                                    value: _selectedItemIds.contains(i.id),
                                    onChanged: (v) => setState(() {
                                      if (v == true) {
                                        _selectedItemIds.add(i.id);
                                      } else {
                                        _selectedItemIds.remove(i.id);
                                      }
                                    }),
                                  )),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(10),
                      color: const Color(0xFFE5E7EB),
                      child: Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF22C55E), foregroundColor: Colors.black, minimumSize: const Size(120, 48)),
                          onPressed: _busy ? null : () => _openCashOrSplitPayment(split: false),
                          child: const Text('CASH\nSALE', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w900)),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F766E), foregroundColor: Colors.white, minimumSize: const Size(130, 48)),
                          onPressed: _busy ? null : () => _openCashOrSplitPayment(split: true),
                          child: const Text('SPLIT\nPAYMENTS', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w900)),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFA21CAF), foregroundColor: Colors.white, minimumSize: const Size(120, 48)),
                          onPressed: _busy ? null : _printBill,
                          child: const Text('PRINT\nBILL', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w900)),
                        ),
                        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                          Text('QTY = $totalQty', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                          Text('PAYABLE = TZS ${BarClassic.tzs(totalAmt)}/=',
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFF0F172A))),
                        ]),
                      ]),
                    ),
                  ]),
                ),
              ]),
            ),
          ],
        ),
    );
    return widget.embedded ? content : Dialog(insetPadding: const EdgeInsets.all(16), child: content);
  }
}
