import 'dart:math';
import 'package:flutter/material.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_hardware/services/bar_bill.dart';
import '../bar_ui_kit.dart';

String _requestId() {
  final r = Random.secure();
  return [8, 4, 4, 4, 12]
      .map((n) =>
          List.generate(n, (_) => r.nextInt(16).toRadixString(16)).join())
      .join('-');
}

String _money(num n) => n.toStringAsFixed(0);

class RoleSummaryReport extends StatelessWidget {
  final String? unit;
  final bool sw;
  const RoleSummaryReport({super.key, required this.unit, required this.sw});
  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
        tooltip: sw ? 'Ripoti yangu' : 'My summary report',
        icon: const Icon(Icons.summarize_outlined),
        itemBuilder: (_) => [
          PopupMenuItem(
              value: 'print', child: Text(sw ? 'Chapisha 80mm' : 'Print 80mm')),
          const PopupMenuItem(value: 'pdf', child: Text('PDF')),
          const PopupMenuItem(value: 'xlsx', child: Text('Excel')),
        ],
        onSelected: (format) async {
          if (unit == null) return;
          final data = await ApiService.barControls(unit!,
              action: 'role-summary', body: {});
          if (!context.mounted) return;
          try {
            if (data['orders'] is! List)
              throw StateError(
                  data['error']?.toString() ?? 'Report unavailable');
            final rows = <List<String>>[];
            for (final section in [
              'orders',
              'payments',
              'stock',
              'outstanding'
            ]) {
              final entries = data[section] as List? ?? [];
              for (final e in entries) {
                rows.add([
                  section,
                  '${e['number'] ?? ''}',
                  '${e['detail'] ?? ''}',
                  '${e['amount'] ?? 0}'
                ]);
              }
              if (entries.isNotEmpty)
                rows.add([
                  section,
                  '',
                  sw ? 'Jumla' : 'Total',
                  _money(
                      entries.fold<num>(0, (n, e) => n + (e['amount'] as num)))
                ]);
            }
            await BarBill.report(sw ? 'Ripoti Yangu' : 'Role Summary',
                ['Type', 'Ref', 'Details', 'Amount'], rows, format);
          } catch (e) {
            if (context.mounted)
              ScaffoldMessenger.of(context)
                  .showSnackBar(SnackBar(content: Text(e.toString())));
          }
        },
      );
}

class QuickSettlement extends StatefulWidget {
  final ValueChanged<String>? onOpenBill;
  final String venue;
  final bool sw;
  final List<Map<String, dynamic>> bills, staff;
  final VoidCallback refresh;
  const QuickSettlement(
      {super.key,
      required this.venue,
      required this.sw,
      required this.bills,
      required this.staff,
      this.onOpenBill,
      required this.refresh});
  @override
  State<QuickSettlement> createState() => _QuickSettlementState();
}

class _QuickSettlementState extends State<QuickSettlement> {
  String? selected;
  String requestId = _requestId();
  String mobileMethod = 'M-Pesa';
  final cash = TextEditingController(),
      mobile = TextEditingController(),
      credit = TextEditingController(),
      debtor = TextEditingController(),
      reference = TextEditingController();
  bool busy = false;
  int page = 0;
  String search = '';
  String t(String a, String b) => widget.sw ? a : b;
  num value(TextEditingController c) => num.tryParse(c.text.trim()) ?? 0;
  @override
  void dispose() {
    for (final c in [cash, mobile, credit, debtor, reference]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final groups = <String, List<Map<String, dynamic>>>{};
    for (final b in widget.bills) {
      if (b['staff'] != null) (groups[b['staff'].toString()] ??= []).add(b);
    }
    final names = <String, String>{
      for (final p in widget.staff) p['id'].toString(): p['name'].toString(),
      for (final b in widget.bills)
        if (b['staff'] != null) b['staff'].toString(): b['waiter'].toString()
    };
    num due(String id) =>
        (groups[id] ?? []).fold<num>(0, (s, b) => s + (b['due'] as num));
    final ids = names.keys
        .where((id) => names[id]!.toLowerCase().contains(search))
        .toList()
      ..sort((a, b) => due(b).compareTo(due(a)));
    final id = names.containsKey(selected) ? selected : ids.firstOrNull;
    final total = id == null ? 0 : due(id);
    final paid = value(cash) + value(mobile) + value(credit);
    final list =
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextField(
          decoration:
              InputDecoration(hintText: t('Tafuta mhudumu', 'Search staff')),
          onChanged: (v) => setState(() {
                search = v.toLowerCase();
              })),
      for (final key in ids)
        ListTile(
            selected: key == id,
            title: Text(names[key]!),
            subtitle: Text(due(key) == 0
                ? t('Amekamilisha', 'Settled')
                : 'TZS ${_money(due(key))} - ${groups[key]?.length ?? 0}'),
            onTap: () => setState(() {
                  selected = key;
                  requestId = _requestId();
                  for (final c in [cash, mobile, credit, debtor, reference]) {
                    c.clear();
                  }
                })),
    ]);
    Widget panel(Widget child, {bool dark = false}) => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
            color: dark
                ? const Color(0xff0f172a)
                : Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xffe2e8f0))),
        child: child);
    if (page == 1) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _tabs(),
        Text(t('Wahudumu wenye salio', 'Staff balances'),
            style: Theme.of(context).textTheme.titleLarge),
        for (final key in ids.where((k) => due(k) > 0))
          ListTile(
              title: Text(names[key]!),
              subtitle: Text('TZS ${_money(due(key))}'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => setState(() {
                    selected = key;
                    page = 0;
                  })),
        FilledButton.icon(
            onPressed: () =>
                showDebtors(context, widget.venue, widget.sw, widget.refresh),
            icon: const Icon(Icons.menu_book),
            label: Text(t('Wateja / Sign', 'Customers / Signed credit'))),
      ]);
    }
    if (page == 2) {
      return Column(children: [
        _tabs(),
        Padding(
            padding: const EdgeInsets.all(24),
            child: Text(t('Ripoti za Makabidhiano', 'Settlement Reports'),
                style: Theme.of(context).textTheme.headlineSmall)),
        RoleSummaryReport(unit: widget.venue, sw: widget.sw)
      ]);
    }
    final form =
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(id == null ? t('Hakuna mhudumu', 'No staff') : names[id]!,
          style: Theme.of(context).textTheme.titleLarge),
      Text(t('Deni', 'Due') + ' TZS ' + _money(total)),
      for (final entry in [
        (cash, 'Cash'),
        (mobile, 'M-Pesa / Mixx / Airtel'),
        (credit, t('Sign / Mkopo', 'Signed credit'))
      ])
        TextField(
            controller: entry.$1,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
                labelText: entry.$2,
                filled: true,
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                suffixIcon: entry.$1 == credit
                    ? null
                    : TextButton(
                        child: Text(t('Weka zote', 'Fill all')),
                        onPressed: () => setState(() {
                              entry.$1.text = _money(
                                  (total - paid + value(entry.$1))
                                      .clamp(0, total));
                            }))),
            onChanged: (_) => setState(() {})),
      if (value(mobile) > 0)
        DropdownButton<String>(
            value: mobileMethod,
            items: [
              for (final m in ['M-Pesa', 'Mixx by Yas', 'Airtel Money'])
                DropdownMenuItem(value: m, child: Text(m))
            ],
            onChanged: (v) => setState(() => mobileMethod = v!)),
      if (value(mobile) > 0)
        TextField(
            controller: reference,
            decoration: const InputDecoration(labelText: 'Mobile reference')),
      if (value(credit) > 0)
        TextField(
            controller: debtor,
            decoration: InputDecoration(
                labelText: t('Jina la aliyesaini', 'Debtor name'))),
      Text(t('Salio', 'Remaining') + ' TZS ' + _money(total - paid),
          style: TextStyle(
              color: total > paid ? Colors.red : Colors.green,
              fontWeight: FontWeight.bold)),
      const SizedBox(height: 14),
      FilledButton(
          style: FilledButton.styleFrom(
              backgroundColor: const Color(0xff059669),
              padding: const EdgeInsets.all(20)),
          onPressed: busy ||
                  id == null ||
                  paid <= 0 ||
                  paid > total ||
                  [cash, mobile, credit].any((c) => value(c) < 0)
              ? null
              : () => submit(id),
          child: Text(busy ? '...' : t('POKEA MALIPO', 'RECEIVE PAYMENT'))),
      for (final bill in groups[id] ?? <Map<String, dynamic>>[])
        ListTile(
            title: Text('${bill['number']} - ${bill['table']}'),
            subtitle: Text('TZS ${_money(bill['due'] as num)}'),
            trailing: const Icon(Icons.receipt_long),
            onTap: widget.onOpenBill == null
                ? null
                : () => widget.onOpenBill!(bill['id'].toString())),
      TextButton.icon(
          onPressed: () =>
              showDebtors(context, widget.venue, widget.sw, widget.refresh),
          icon: const Icon(Icons.menu_book),
          label: Text(t('Daftari la Madeni', 'Debtors Ledger'))),
    ]);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _tabs(),
      Card(
          child: Padding(
              padding: const EdgeInsets.all(12),
              child: LayoutBuilder(
                  builder: (_, c) => c.maxWidth < 560
                      ? Column(children: [
                          panel(list),
                          const SizedBox(height: 14),
                          panel(form)
                        ])
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                              Expanded(flex: 2, child: panel(list)),
                              const SizedBox(width: 18),
                              Expanded(flex: 3, child: panel(form))
                            ]))))
    ]);
  }

  Widget _tabs() => Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Wrap(spacing: 8, runSpacing: 8, children: [
        for (final e in [
          (0, t('Hesabu ya Wahudumu', 'Staff Settlement')),
          (1, t('Daftari la Madeni', 'Debtors Ledger')),
          (2, t('Ripoti', 'Reports'))
        ])
          ChoiceChip(
              label:
                  Padding(padding: const EdgeInsets.all(8), child: Text(e.$2)),
              selected: page == e.$1,
              onSelected: (_) => setState(() => page = e.$1)),
      ]));
  Future<void> submit(String id) async {
    if (value(credit) > 0 && debtor.text.trim().isEmpty ||
        value(mobile) > 0 && reference.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content:
              Text(t('Jaza jina au rejea.', 'Enter debtor or reference.'))));
      return;
    }
    final pin = await BarClassic.promptPin(context,
        title: t('Thibitisha malipo', 'Confirm payment'),
        subtitle: t('PIN ya keshia', 'Cashier PIN'),
        isSwahili: widget.sw);
    if (pin == null || !mounted) return;
    setState(() => busy = true);
    final res = await ApiService.barControls(widget.venue,
        action: 'bulk-settlement',
        body: {
          'requestId': requestId,
          'mobileMethod': mobileMethod,
          'staffId': id,
          'cash': value(cash),
          'mobile': value(mobile),
          'credit': value(credit),
          'debtorName': debtor.text.trim(),
          'reference': reference.text.trim(),
          'pin': pin,
        });
    if (!mounted) return;
    setState(() => busy = false);
    if (res['success'] == true) {
      requestId = _requestId();
      final rows = [
        ['Cash', cash.text],
        ['Mobile', mobile.text],
        ['Sign', credit.text],
        ['Debtor', debtor.text]
      ];
      for (final c in [cash, mobile, credit, debtor, reference]) {
        c.clear();
      }
      widget.refresh();
      await BarBill.report(t('Risiti ya Makabidhiano', 'Settlement Receipt'),
          ['Method', 'Amount'], rows, 'print');
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(res['error']?.toString() ?? 'Failed')));
    }
  }
}

Future<void> showDebtors(
    BuildContext context, String venue, bool sw, VoidCallback refresh) async {
  final data =
      await ApiService.barControls(venue, action: 'debtor-ledger', body: {});
  if (!context.mounted) return;

  await showDialog<void>(
      context: context,
      builder: (dialog) => StatefulBuilder(
          builder: (ctx, update) => AlertDialog(
                title: Text(sw ? 'Daftari la Madeni' : 'Debtors Ledger'),
                content: SizedBox(
                    width: 450,
                    child: SingleChildScrollView(
                        child:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                      for (final c in (data['credits'] as List? ?? []))
                        ListTile(
                            title: Text(c['name'].toString()),
                            subtitle: Text('TZS ${c['remaining']}'),
                            trailing: TextButton(
                                onPressed: () async {
                                  final amount = TextEditingController(
                                      text: c['remaining'].toString());
                                  final ref = TextEditingController();
                                  String method = 'Cash';
                                  final pay = await showDialog<bool>(
                                      context: ctx,
                                      builder: (d) => StatefulBuilder(
                                          builder: (_, set) => AlertDialog(
                                                  title: Text(sw
                                                      ? 'Lipa deni'
                                                      : 'Pay debt'),
                                                  content: Column(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        TextField(
                                                            controller: amount,
                                                            keyboardType:
                                                                TextInputType
                                                                    .number),
                                                        DropdownButton<String>(
                                                            value: method,
                                                            items: [
                                                              for (final m in [
                                                                'Cash',
                                                                'M-Pesa',
                                                                'Mixx by Yas',
                                                                'Airtel Money'
                                                              ])
                                                                DropdownMenuItem(
                                                                    value: m,
                                                                    child:
                                                                        Text(m))
                                                            ],
                                                            onChanged: (v) =>
                                                                set(() =>
                                                                    method =
                                                                        v!)),
                                                        if (method != 'Cash')
                                                          TextField(
                                                              controller: ref,
                                                              decoration:
                                                                  const InputDecoration(
                                                                      labelText:
                                                                          'Reference')),
                                                      ]),
                                                  actions: [
                                                    TextButton(
                                                        onPressed: () =>
                                                            Navigator.pop(
                                                                d, false),
                                                        child: const Text(
                                                            'Cancel')),
                                                    FilledButton(
                                                        onPressed: () =>
                                                            Navigator.pop(
                                                                d, true),
                                                        child: const Text(
                                                            'Continue'))
                                                  ])));
                                  if (pay != true || !ctx.mounted) return;
                                  final pin = await BarClassic.promptPin(ctx,
                                      title: sw ? 'Thibitisha' : 'Confirm',
                                      subtitle: 'PIN',
                                      isSwahili: sw);
                                  if (pin == null || !ctx.mounted) return;
                                  final res = await ApiService.barControls(
                                      venue,
                                      action: 'credit-payment',
                                      body: {
                                        'requestId': _requestId(),
                                        'creditId': c['id'],
                                        'amount':
                                            num.tryParse(amount.text) ?? 0,
                                        'method': method,
                                        'reference': ref.text,
                                        'pin': pin
                                      });
                                  if (!ctx.mounted) return;
                                  if (res['success'] == true) {
                                    Navigator.pop(dialog);
                                    refresh();
                                    await BarBill.report(
                                        sw
                                            ? 'Risiti ya Deni'
                                            : 'Debt Payment Receipt',
                                        ['Name', 'Amount'],
                                        [
                                          [c['name'].toString(), amount.text],
                                          [method, ref.text]
                                        ],
                                        'print');
                                  } else {
                                    ScaffoldMessenger.of(ctx).showSnackBar(
                                        SnackBar(
                                            content: Text(
                                                res['error']?.toString() ??
                                                    'Failed')));
                                  }
                                },
                                child: Text(sw ? 'Lipa deni' : 'Pay debt'))),
                    ]))),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(dialog),
                      child: const Text('Close'))
                ],
              )));
}
