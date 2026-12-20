import 'dart:async';
import 'table_bill_dialog.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:magique_core/core/services/api_service.dart';
import '../bar_ui_kit.dart';
import 'settlement_tools.dart';
import 'package:magique_hardware/services/bar_bill.dart';

typedef _Bill = Map<String, dynamic>;

class StaffBills extends StatefulWidget {
  static Future<void> manageSigned(
      BuildContext context, String venue, bool sw, VoidCallback refresh) async {
    final data =
        await ApiService.barControls(venue, action: 'till-balances', body: {});
    final directory = await ApiService.barControls(venue);
    if (!context.mounted) return;
    final bills = (data['bills'] as List? ?? []).cast<_Bill>();
    final staff = (directory['staff'] as List? ?? []).cast<_Bill>();
    String? bill, person;
    String reason = '', error = '';
    bool busy = false;
    await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialog) => StatefulBuilder(
            builder: (dialog, update) => AlertDialog(
                    title: Text(sw ? 'Saini Bili' : 'Sign Bill'),
                    content: SingleChildScrollView(
                        child:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                      DropdownButtonFormField<String>(
                          initialValue: bill,
                          isExpanded: true,
                          decoration: const InputDecoration(labelText: 'Bill'),
                          items: bills
                              .map((b) => DropdownMenuItem(
                                  value: b['id'] as String,
                                  child: Text(
                                      "${b['number']} · ${b['table']} · ${BarClassic.tzs(b['due'])}")))
                              .toList(),
                          onChanged:
                              busy ? null : (v) => update(() => bill = v)),
                      DropdownButtonFormField<String>(
                          initialValue: person,
                          isExpanded: true,
                          decoration: InputDecoration(
                              labelText: sw ? 'Mfanyakazi' : 'Employee'),
                          items: staff
                              .map((s) => DropdownMenuItem(
                                  value: s['id'] as String,
                                  child: Text(s['fullName'] ?? 'Staff')))
                              .toList(),
                          onChanged:
                              busy ? null : (v) => update(() => person = v)),
                      TextField(
                          onChanged: (v) => reason = v,
                          decoration: InputDecoration(
                              labelText: sw ? 'Sababu' : 'Reason')),
                      if (error.isNotEmpty)
                        Text(error, style: const TextStyle(color: Colors.red)),
                    ])),
                    actions: [
                      TextButton(
                          onPressed: busy ? null : () => Navigator.pop(dialog),
                          child: const Text('Close')),
                      for (final release in [false])
                        FilledButton(
                            onPressed: busy ||
                                    bill == null ||
                                    (!release && person == null)
                                ? null
                                : () async {
                                    if (reason.trim().isEmpty) {
                                      update(() => error = 'Enter reason');
                                      return;
                                    }
                                    final pin = await BarClassic.promptPin(
                                        dialog,
                                        title: sw
                                            ? 'PIN ya keshia'
                                            : 'Cashier PIN',
                                        subtitle: reason,
                                        isSwahili: sw);
                                    if (pin == null || !dialog.mounted) return;
                                    update(() => busy = true);
                                    final res = await ApiService.barControls(
                                        venue,
                                        action: release
                                            ? 'release-signed-bill'
                                            : 'signed-bill',
                                        body: {
                                          'orderId': bill,
                                          'staffId': person ??
                                              '00000000-0000-0000-0000-000000000000',
                                          'reason': reason,
                                          'pin': pin
                                        });
                                    if (!dialog.mounted) return;
                                    if (res['success'] == true) {
                                      Navigator.pop(dialog);
                                      refresh();
                                    } else
                                      update(() {
                                        busy = false;
                                        error = res['error']?.toString() ??
                                            'Failed';
                                      });
                                  },
                            child: Text(release
                                ? (sw ? 'Ondoa saini' : 'Release')
                                : (sw ? 'Saini' : 'Sign'))),
                    ])));
  }

  static Widget button(
          BuildContext context, String venue, bool sw, VoidCallback refresh,
          {BarWorkspaceSnapshot? snapshot}) =>
      IconButton(
          icon: const Icon(Icons.account_balance_wallet_rounded),
          tooltip: sw ? 'Wallet Yangu' : 'My Wallet',
          onPressed: () => showDialog<void>(
              context: context,
              builder: (c) => AlertDialog(
                      scrollable: true,
                      content: SizedBox(
                          width: 420,
                          child: StaffBills(
                              expand: true,
                              snapshot: snapshot,
                              venue: venue,
                              sw: sw,
                              cashier: false,
                              refresh: refresh)),
                      actions: [
                        TextButton(
                            onPressed: () => Navigator.pop(c),
                            child: Text(sw ? 'Funga' : 'Close'))
                      ])));

  final BarWorkspaceSnapshot? snapshot;
  final String venue;
  final bool sw, cashier, expand;
  final VoidCallback refresh;
  final ValueChanged<String>? onOpenBill;
  const StaffBills(
      {super.key,
      this.expand = false,
      this.snapshot,
      this.onOpenBill,
      required this.venue,
      required this.sw,
      required this.cashier,
      required this.refresh});
  @override
  State<StaffBills> createState() => _StaffBillsState();
}

class _StaffBillsState extends State<StaffBills> {
  List<_Bill> rows = [];
  List<_Bill> history = [];
  List<_Bill> staff = [];
  bool busy = false;
  String? error;
  Timer? timer;
  String filter = '';
  dynamic selectedStaff;
  bool get sw => widget.sw;
  String money(num v) => BarClassic.tzs(v);
  num sum(List<_Bill> items, String field) =>
      items.fold<num>(0, (s, b) => s + b[field]);
  @override
  void initState() {
    super.initState();
    load();
    timer = Timer.periodic(const Duration(seconds: 20), (_) => load());
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> load() async {
    if (busy) return;
    busy = true;
    final res = await ApiService.barControls(widget.venue,
        action: 'till-balances', body: {});
    busy = false;
    if (!mounted) return;
    if (!widget.cashier && res['bills'] is List && rows.isNotEmpty) {
      final after = (res['bills'] as List).cast<_Bill>();
      if (sum(after, 'transit') < sum(rows, 'transit')) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(sw
                ? 'Makabidhiano yamebadilika. Angalia salio.'
                : 'Handover updated. Check balance.')));
      }
    }
    setState(() {
      error = res['error'];
      rows = (res['bills'] as List? ?? []).cast<_Bill>();
      history = (res['history'] as List? ?? []).cast<_Bill>();
      staff = (res['staff'] as List? ?? []).cast<_Bill>();
    });
  }

  Map<String, num> _allocatePayment(List<_Bill> bills, num total) {
    var remaining = (total * 100).round();
    final amounts = <String, num>{};
    for (final bill in bills) {
      if (remaining <= 0) break;
      final amount = min(remaining, ((bill['due'] as num) * 100).round());
      amounts[bill['id'] as String] = amount / 100;
      remaining -= amount;
    }
    return amounts;
  }

  Future<void> choose(List<_Bill> list, [String? initial]) async {
    final bills = list.where((b) => b['due'] > 0).toList();
    final selected = <String>{if (initial != null) initial};
    final amount = TextEditingController();
    if (initial != null) {
      amount.text = sum(bills.where((b) => b['id'] == initial).toList(), 'due')
          .toString();
    }
    final cash = TextEditingController();
    final reference = TextEditingController();
    String method = 'Cash';
    bool sending = false;
    String? problem;
    final success = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialog) => StatefulBuilder(builder: (ctx, update) {
              final chosen =
                  bills.where((b) => selected.contains(b['id'])).toList();
              final total = sum(chosen, 'due');
              final pay = num.tryParse(amount.text) ?? 0;
              final part = method == 'Cash'
                  ? pay
                  : method == 'Mixed'
                      ? num.tryParse(cash.text) ?? 0
                      : 0;
              void change(VoidCallback fn) => update(() {
                    fn();
                    amount.text = sum(
                            bills
                                .where((b) => selected.contains(b['id']))
                                .toList(),
                            'due')
                        .toString();
                    problem = null;
                  });
              return PopScope(
                  canPop: !sending,
                  child: AlertDialog(
                      scrollable: true,
                      title: Text(list.first['waiter'] ?? 'POS'),
                      content: SizedBox(
                          width: 410,
                          child:
                              Column(mainAxisSize: MainAxisSize.min, children: [
                            if (bills.isNotEmpty)
                              CheckboxListTile(
                                  contentPadding: EdgeInsets.zero,
                                  value: selected.length == bills.length,
                                  title:
                                      Text(sw ? 'Chagua zote' : 'Select all'),
                                  onChanged: sending
                                      ? null
                                      : (v) => change(() {
                                            selected.clear();
                                            if (v == true)
                                              selected.addAll(bills.map(
                                                  (b) => b['id'] as String));
                                          })),
                            for (final b in list)
                              CheckboxListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: Text("${b['number']} · ${b['table']}"),
                                  subtitle: Text(
                                      "${money(b['due'])}${b['transit'] > 0 ? ' · Handover ' + money(b['transit']) : ''}"),
                                  value: selected.contains(b['id']),
                                  onChanged: sending || b['due'] == 0
                                      ? null
                                      : (v) => change(() {
                                            if (v == true) {
                                              selected.add(b['id']);
                                            } else {
                                              selected.remove(b['id']);
                                            }
                                          })),
                            if (sum(list, 'transit') > 0)
                              Text(sw
                                  ? 'Pokea pesa zilizokabidhiwa kupitia Makabidhiano.'
                                  : 'Use Handovers for cash in transit.'),
                            if (chosen.isNotEmpty) ...[
                              Text(money(total),
                                  style: Theme.of(ctx).textTheme.titleLarge),
                              Wrap(spacing: 5, children: [
                                for (final m in [
                                  'Cash',
                                  'M-Pesa',
                                  'Card',
                                  'Mixed'
                                ])
                                  ChoiceChip(
                                      label: Text(m),
                                      selected: method == m,
                                      onSelected: sending
                                          ? null
                                          : (_) => update(() => method = m))
                              ]),
                              TextField(
                                  controller: amount,
                                  enabled: !sending,
                                  keyboardType: TextInputType.number,
                                  decoration: InputDecoration(
                                      labelText: sw
                                          ? 'Kiasi kilichohesabiwa'
                                          : 'Counted amount'),
                                  onChanged: (_) => update(() {})),
                              if (method == 'Mixed')
                                TextField(
                                    controller: cash,
                                    enabled: !sending,
                                    keyboardType: TextInputType.number,
                                    decoration: InputDecoration(
                                        labelText:
                                            'Cash · M-Pesa ${money(pay - part)}'),
                                    onChanged: (_) => update(() {})),
                              if (method != 'Cash')
                                TextField(
                                    controller: reference,
                                    enabled: !sending,
                                    decoration: const InputDecoration(
                                        labelText: 'Reference')),
                            ],
                            if (problem != null)
                              Text(problem!,
                                  style: const TextStyle(color: Colors.red))
                          ])),
                      actions: [
                        TextButton(
                            onPressed:
                                sending ? null : () => Navigator.pop(ctx),
                            child: Text(sw ? 'Funga' : 'Close')),
                        FilledButton(
                            onPressed: sending ||
                                    selected.isEmpty ||
                                    pay <= 0 ||
                                    pay > total ||
                                    part < 0 ||
                                    (method == 'Mixed' &&
                                        (part == 0 || part >= pay))
                                ? null
                                : () async {
                                    final pin = await BarClassic.promptPin(ctx,
                                        title: sw
                                            ? 'Thibitisha malipo'
                                            : 'Confirm payment',
                                        subtitle:
                                            "${list.first['waiter']} · $method · ${money(pay)}",
                                        isSwahili: sw);
                                    if (pin == null || !ctx.mounted) return;
                                    update(() => sending = true);
                                    final rng = Random.secure();
                                    final res = await ApiService.barControls(
                                        widget.venue,
                                        action: 'settle',
                                        body: {
                                          'requestId': [8, 4, 4, 4, 12]
                                              .map((n) => List.generate(
                                                      n,
                                                      (_) => rng
                                                          .nextInt(16)
                                                          .toRadixString(16))
                                                  .join())
                                              .join('-'),
                                          'pin': pin,
                                          'cash': part,
                                          'method': method == 'Mixed'
                                              ? 'M-Pesa'
                                              : method,
                                          'reference': reference.text,
                                          'amounts':
                                              _allocatePayment(chosen, pay),
                                          'collectorId':
                                              ApiService.currentUserId,
                                        });
                                    if (res['success'] == true &&
                                        res['receiptOrderIds'] is List &&
                                        BarBill.windows) {
                                      for (final id in res['receiptOrderIds']) {
                                        final receipt =
                                            await ApiService.barControls(
                                                widget.venue,
                                                action: 'till/receipt',
                                                body: {
                                              'stationId': widget.venue,
                                              'ticketId': id,
                                              'collectorId':
                                                  ApiService.currentUserId
                                            });
                                        if (receipt['billSnapshot'] != null) {
                                          await BarBill.printPaymentReceipt(
                                              widget.venue,
                                              receipt['billSnapshot']
                                                  as String);
                                        }
                                      }
                                    }
                                    if (!ctx.mounted) return;
                                    if (res['success'] == true) {
                                      Navigator.pop(ctx, true);
                                      return;
                                    }
                                    update(() {
                                      sending = false;
                                      problem = res['error'] ?? 'Refresh';
                                    });
                                  },
                            child: Text(sending
                                ? '...'
                                : sw
                                    ? 'POKEA'
                                    : 'RECEIVE'))
                      ]));
            }));
    if (!mounted) return;
    if (success == true) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(sw ? 'Malipo yamepokelewa' : 'Payment received')));
      widget.refresh();
    }
    await load();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.cashier) {
      final scheme = Theme.of(context).colorScheme;
      return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF182638), Color(0xFF394258)]),
              ),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      const Icon(Icons.account_balance_wallet_rounded,
                          color: Color(0xFFE4B955)),
                      const SizedBox(width: 10),
                      Expanded(
                          child: Text(sw ? 'Wallet Yangu' : 'My Wallet',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 19))),
                      IconButton(
                          onPressed: load,
                          icon:
                              const Icon(Icons.refresh, color: Colors.white70)),
                    ]),
                    const SizedBox(height: 12),
                    Text(sw ? 'Pesa mkononi / Makabidhiano' : 'Cash in transit',
                        style: const TextStyle(color: Colors.white70)),
                    Text(money(sum(rows, 'transit')),
                        style: const TextStyle(
                            color: Color(0xFFE4B955),
                            fontSize: 26,
                            fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    Text(
                        '${sw ? 'Bili zinazodaiwa' : 'Outstanding bills'}  ${money(sum(rows, 'due'))}',
                        style: const TextStyle(color: Colors.white)),
                  ]),
            ),
            Align(
                alignment: Alignment.centerRight,
                child: RoleSummaryReport(unit: widget.venue, sw: sw)),
            const SizedBox(height: 16),
            Text(sw ? 'Bili zangu' : 'My bills',
                style: Theme.of(context).textTheme.titleMedium),
            if (error != null)
              Text(error!, style: TextStyle(color: scheme.error)),
            if (rows.isEmpty && error == null)
              Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(sw
                      ? 'Hakuna bili zinazosubiri.'
                      : 'No outstanding bills.')),
            for (final b in rows)
              Card(
                  child: ListTile(
                leading: CircleAvatar(
                    backgroundColor: scheme.secondaryContainer,
                    child: Icon(Icons.receipt_long_outlined,
                        color: scheme.onSecondaryContainer)),
                onTap: () {
                  final order = widget.snapshot?.activeOrders
                      .where((o) => o.id == b['id'])
                      .firstOrNull;
                  if (order != null) {
                    TableBillDialog.show(context,
                        order: order,
                        venue: widget.venue,
                        sw: sw,
                        refresh: widget.refresh);
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content: Text(sw
                            ? 'Sasisha oda kisha jaribu tena.'
                            : 'Refresh orders and retry.')));
                  }
                },
                title: Text('${b['number']} - ${b['table']}'),
                subtitle: Text('${sw ? 'Daiwa' : 'Due'} ${money(b['due'])}'),
                trailing: b['transit'] > 0
                    ? Text(money(b['transit']),
                        style: const TextStyle(fontWeight: FontWeight.w700))
                    : null,
              )),
          ]);
    }
    final groups = <String, List<_Bill>>{};
    for (final b in rows) {
      final key = b['staff'] ?? b['id'];
      (groups[key] ??= []).add(b);
    }
    final sorted = groups.values.toList()
      ..sort((a, b) => sum(b, 'due').compareTo(sum(a, 'due')));
    if (widget.cashier) {
      return QuickSettlement(
          venue: widget.venue,
          sw: sw,
          bills: rows,
          staff: staff,
          onOpenBill: widget.onOpenBill,
          refresh: () {
            load();
            widget.refresh();
          });
    }
    return Card(
        child: ExpansionTile(
            initiallyExpanded: widget.cashier || widget.expand,
            leading: CircleAvatar(
                backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                child: Icon(Icons.account_balance_wallet_rounded,
                    color: Theme.of(context).colorScheme.onPrimaryContainer)),
            title: Text(
                widget.cashier
                    ? (sw ? 'Wahudumu' : 'Staff balances')
                    : (sw ? 'Wallet Yangu' : 'My Wallet'),
                style: const TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Text(error ??
                "${sw ? 'Daiwa' : 'Due'} ${money(sum(rows, 'due'))} · ${sw ? 'Njiani' : 'In transit'} ${money(sum(rows, 'transit'))}"),
            children: [
          if (widget.cashier)
            Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: TextField(
                    onChanged: (v) => setState(() =>
                        filter = v.trim().toLowerCase().replaceFirst('#', '')),
                    decoration: InputDecoration(
                        hintText:
                            sw ? 'Jina, meza au bili' : 'Name, table or bill',
                        suffixIcon: IconButton(
                            onPressed: load,
                            icon: const Icon(Icons.refresh))))),
          for (final list in sorted)
            if (list.any((b) => "${b['waiter']} ${b['table']} ${b['number']}"
                .toLowerCase()
                .contains(filter)))
              if (widget.cashier)
                ListTile(
                    title: Text(
                        "${list.first['waiter'] ?? 'POS'} · ${list.length}"),
                    subtitle: Text(
                        "${money(sum(list, 'due'))} · ${sw ? 'Njiani' : 'Transit'} ${money(sum(list, 'transit'))}"),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => choose(list))
              else
                for (final b in list)
                  ListTile(
                      title: Text("${b['number']} · ${b['table']}"),
                      subtitle: Text(
                          "${money(b['due'])} · ${sw ? 'Njiani' : 'Transit'} ${money(b['transit'])}"))
        ]));
  }
}
