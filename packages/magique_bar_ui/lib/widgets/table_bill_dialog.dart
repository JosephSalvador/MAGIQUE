import 'dart:async';
import 'package:flutter/material.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_hardware/services/bar_bill.dart';
import '../bar_ui_kit.dart';

class _PrintSuccessTick extends StatefulWidget {
  final VoidCallback onDone;
  const _PrintSuccessTick({required this.onDone});
  @override
  State<_PrintSuccessTick> createState() => _PrintSuccessTickState();
}

class _PrintSuccessTickState extends State<_PrintSuccessTick> {
  late final Timer timer;
  @override
  void initState() {
    super.initState();
    timer = Timer(const Duration(milliseconds: 900), () { if (mounted) widget.onDone(); });
  }
  @override
  void dispose() { timer.cancel(); super.dispose(); }
  @override
  Widget build(BuildContext context) => const AlertDialog(
    content: SizedBox(height: 80, child: Icon(Icons.check_circle, color: Colors.green, size: 64)),
  );
}

class TableBillDialog extends StatefulWidget {
  final BarOrderModel order;
  final String venue;
  final bool sw;
  final bool canPay;
  final VoidCallback refresh;
  const TableBillDialog({super.key, required this.order, required this.venue, required this.sw,
    required this.refresh, this.canPay = false});
  static Future<void> show(BuildContext context, {required BarOrderModel order, required String venue,
    required bool sw, required VoidCallback refresh, bool canPay = false}) => showDialog<void>(
      context: context, builder: (_) => TableBillDialog(order: order, venue: venue, sw: sw, refresh: refresh, canPay: canPay));
  @override
  State<TableBillDialog> createState() => _TableBillDialogState();
}

class _TableBillDialogState extends State<TableBillDialog> {
  List<Map<String, dynamic>> bills = [];
  final List<Map<String, int>> parts = [];
  bool editing = false, busy = false, loading = true;
  String? error;
  String? printMessage;
  bool printing = false;
  String? venueName;
  List<BarOrderLineModel> get items => widget.order.items.where((i) => !i.isVoided).toList();
  String t(String sw, String en) => widget.sw ? sw : en;
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    if (ApiService.usingLocalBarWorkspace) {
      if (mounted) setState(() { loading = false; venueName = null; bills = []; });
      return;
    }
    final result = await ApiService.splitBills(widget.order.id);
    if (!mounted) return;
    setState(() { loading = false; error = result['error']?.toString(); venueName = result['venue']?.toString(); bills = (result['bills'] as List? ?? []).cast<Map<String, dynamic>>(); });
  }
  void _start() {
    setState(() {
      editing = true; error = null;
      parts..clear()..add({for (final i in items) i.id: i.quantity})..add({});
    });
  }
  int _used(String id) => parts.fold(0, (n, p) => n + (p[id] ?? 0));
  Future<void> _save() async {
    if (items.any((i) => _used(i.id) != i.quantity) || parts.any((p) => p.values.every((v) => v == 0))) {
      setState(() => error = t('Panga kila bidhaa na kila bili iwe na bidhaa.', 'Assign every item and fill every bill.'));
      return;
    }
    setState(() { busy = true; error = null; });
    final result = await ApiService.splitBills(widget.order.id, body: {'parts': [
      for (var n = 0; n < parts.length; n++) {'label': '${t('Mteja', 'Guest')} ${n + 1}', 'lines': [
        for (final e in parts[n].entries) if (e.value > 0) {'itemId': e.key, 'quantity': e.value}
      ]}
    ]});
    if (!mounted) return;
    setState(() { busy = false; error = result['error']?.toString(); if (error == null) editing = false; });
    if (error == null) { await _load(); widget.refresh(); }
  }
  Future<void> _remove() async {
    setState(() => busy = true);
    final result = await ApiService.splitBills(widget.order.id, remove: true);
    if (!mounted) return;
    setState(() { busy = false; error = result['error']?.toString(); });
    if (error == null) { await _load(); widget.refresh(); }
  }
  Future<void> _print([Map<String, dynamic>? bill]) async {
    if (printing) return;
    setState(() { printing = true; error = null; printMessage = null; });
    final lines = bill == null ? null : (bill['lines'] as List).cast<Map<String, dynamic>>();
    final data = <String, dynamic>{
      'venue': venueName ?? 'Magique Group', 'number': widget.order.orderNumber, 'table': widget.order.tableOrTabLabel,
      'waiter': widget.order.waiterName, 'time': DateTime.now().toUtc().toIso8601String(),
      'receipt': false, 'paid': bill?['paid'] == true || (bill == null && widget.order.paymentStatus == 'Paid'),
      'total': bill?['amountTzs'] ?? widget.order.totalAmountTzs - widget.order.discountTzs,
      'balance': bill == null ? widget.order.balanceDueTzs : (bill['paid'] == true ? 0 : bill['amountTzs']),
      'items': [
        for (final i in items)
          if (lines == null || lines.any((l) => l['itemId'] == i.id))
            {'name': i.itemName, 'qty': lines == null ? i.quantity : lines.firstWhere((l) => l['itemId'] == i.id)['quantity'],
              'amount': i.unitPriceTzs * (lines == null ? i.quantity : lines.firstWhere((l) => l['itemId'] == i.id)['quantity'])}
      ],
    };
    if (bill != null) data['number'] = '${widget.order.orderNumber} - ${bill['label']}';
    try {
      final sent = await BarBill.printCustomerBill(data);
      if (!mounted) return;
      if (sent) {
        await showDialog<void>(context: context, barrierDismissible: false, builder: (dialogContext) {
          return _PrintSuccessTick(onDone: () => Navigator.of(dialogContext).pop());
        });
        if (mounted) Navigator.of(context).pop();
      } else {
        setState(() => printMessage = t('Uchapishaji umeghairiwa.', 'Printing cancelled.'));
      }
    } catch (e) {
      if (mounted) setState(() => error = '${t('Bili haikutumwa. Angalia printer', 'Bill could not be sent. Check printer')}: $e');
    } finally {
      if (mounted) setState(() => printing = false);
    }
  }
  Future<void> _pay(Map<String, dynamic> bill) async {
    final pin = TextEditingController();
    final reference = TextEditingController();
    String method = 'Cash';
    final confirmed = await showDialog<bool>(context: context, builder: (c) => StatefulBuilder(
      builder: (c, update) => AlertDialog(title: Text('${bill['label']} - ${BarClassic.tzs(bill['amountTzs'])}'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<String>(value: method, items: ['Cash', 'M-Pesa', 'Card', 'Airtel Money', 'Mixx by Yas']
            .map((m) => DropdownMenuItem(value: m, child: Text(m))).toList(), onChanged: (v) => update(() => method = v!)),
          TextField(controller: reference, decoration: const InputDecoration(labelText: 'Reference')),
          TextField(controller: pin, obscureText: true, decoration: const InputDecoration(labelText: 'PIN')),
        ]), actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t('Ghairi', 'Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(t('Lipa', 'Pay')))])));
    if (confirmed != true || !mounted) { pin.dispose(); reference.dispose(); return; }
    setState(() { busy = true; error = null; });
    final result = await ApiService.splitBills(widget.order.id, action: "${bill['id']}/pay", body: {
      'paymentMethod': method, 'referenceCode': reference.text.trim(), 'pin': pin.text.trim(),
      'clientRequestId': 'split-${bill['id']}'
    });
    pin.dispose(); reference.dispose();
    if (!mounted) return;
    setState(() { busy = false; error = result['error']?.toString(); });
    if (result['error'] == null) { await _load(); widget.refresh(); }
  }
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('${t('Bili ya meza', 'Table bill')} - ${widget.order.tableOrTabLabel}'),
    content: SizedBox(width: 520, child: SingleChildScrollView(child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        if (!editing) ...[
          FilledButton.icon(style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: busy || printing ? null : () => _print(), icon: const Icon(Icons.print, size: 24),
            label: Text(printing ? t('Inatuma...', 'Sending...') : t('Chapisha bili', 'Print bill'))),
          const SizedBox(height: 12),
        ],
        if (printMessage != null) Text(printMessage!),
        if (error != null) Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        if (loading) const Center(child: CircularProgressIndicator())
        else if (error != null && venueName == null)
          TextButton(onPressed: () { setState(() => loading = true); _load(); }, child: Text(t('Jaribu tena', 'Retry')))
        else if (editing) ...[
          Text(t('Hamisha idadi ya kila bidhaa kati ya wateja.', 'Allocate each item quantity to a guest.')),
          for (var n = 0; n < parts.length; n++) ...[
            Row(children: [Expanded(child: Text('${t('Mteja', 'Guest')} ${n + 1}', style: Theme.of(context).textTheme.titleMedium)),
              if (parts.length > 2 && n == parts.length - 1) IconButton(onPressed: () => setState(() => parts.removeLast()), icon: const Icon(Icons.remove_circle_outline))]),
            for (final item in items) Row(children: [
              Expanded(child: Text(item.itemName)),
              IconButton(onPressed: (parts[n][item.id] ?? 0) == 0 ? null : () => setState(() => parts[n][item.id] = parts[n][item.id]! - 1), icon: const Icon(Icons.remove)),
              Text('${parts[n][item.id] ?? 0}'),
              IconButton(onPressed: _used(item.id) >= item.quantity ? null : () => setState(() => parts[n][item.id] = (parts[n][item.id] ?? 0) + 1), icon: const Icon(Icons.add)),
            ]),
            const Divider(),
          ],
          if (parts.length < 20) OutlinedButton(onPressed: () => setState(() => parts.add({})), child: Text(t('Ongeza mteja', 'Add guest'))),
          FilledButton(onPressed: busy ? null : _save, child: Text(t('Hifadhi mgawanyo', 'Save split'))),
          TextButton(onPressed: busy ? null : () => setState(() { editing = false; error = null; }), child: Text(t('Ghairi', 'Cancel'))),
        ] else if (bills.isEmpty) ...[
          for (final i in items) ListTile(contentPadding: EdgeInsets.zero, title: Text('${i.quantity} x ${i.itemName}'), trailing: Text(BarClassic.tzs(i.lineTotalTzs))),
          Text(BarClassic.tzs(widget.order.balanceDueTzs), style: Theme.of(context).textTheme.titleLarge),
          if (widget.order.paidAmountTzs == 0 && items.isNotEmpty)
            PopupMenuButton<String>(enabled: !busy, onSelected: (_) => _start(),
              itemBuilder: (_) => [PopupMenuItem(value: 'split', enabled: !ApiService.usingLocalBarWorkspace,
                child: Text(ApiService.usingLocalBarWorkspace
                  ? t('Gawa bili ukiwa online', 'Split bill requires connection') : t('Gawa bili', 'Split bill')))]),
        ] else ...[
          for (final bill in bills) ListTile(contentPadding: EdgeInsets.zero,
            title: Text(bill['label'].toString()),
            subtitle: Text([
              for (final line in (bill['lines'] as List))
                if (items.any((i) => i.id == line['itemId']))
                  '${line['quantity']} x ${items.firstWhere((i) => i.id == line['itemId']).itemName}',
              '${BarClassic.tzs(bill['amountTzs'])} - ${bill['paid'] == true ? t('Imelipwa', 'Paid') : t('Haijalipwa', 'Unpaid')}',
            ].join('\n')),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(onPressed: printing ? null : () => _print(bill), icon: const Icon(Icons.print), tooltip: t('Chapisha', 'Print')),
              if (widget.canPay && bill['paid'] != true) TextButton(onPressed: busy ? null : () => _pay(bill), child: Text(t('Lipa', 'Pay'))),
            ])),
          if (bills.every((b) => b['paid'] != true))
            TextButton(onPressed: busy ? null : _remove, child: Text(t('Ondoa mgawanyo', 'Remove split'))),
        ],
      ]))),
    actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(t('Funga', 'Close')))],
  );
}
