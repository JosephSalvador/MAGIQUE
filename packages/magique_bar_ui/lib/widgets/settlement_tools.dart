import 'dart:math';
import 'reference_pos_style.dart';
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

String _money(num n) => BarBill.money(n);

class RoleSummaryReport extends StatelessWidget {
  final String? unit;
  final bool sw;
  const RoleSummaryReport(
      {super.key, required this.unit, required this.sw, this.expanded = false});
  final bool expanded;
  Future<void> export(BuildContext context, String format) async {
    if (unit == null) return;
    final data =
        await ApiService.barControls(unit!, action: 'role-summary', body: {});
    if (!context.mounted) return;
    try {
      if (data['orders'] is! List)
        throw StateError(data['error']?.toString() ?? 'Report unavailable');
      final rows = <List<String>>[];
      for (final section in ['orders', 'payments', 'stock', 'outstanding']) {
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
            _money(entries.fold<num>(0, (n, e) => n + (e['amount'] as num)))
          ]);
      }
      await BarBill.report(sw ? 'Ripoti Yangu' : 'Role Summary',
          ['Type', 'Ref', 'Details', 'Amount'], rows, format);
    } catch (e) {
      if (context.mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) => expanded
      ? Wrap(spacing: 12, runSpacing: 12, children: [
          for (final f in ['print', 'pdf', 'xlsx'])
            FilledButton.icon(
                style: FilledButton.styleFrom(
                    backgroundColor: f == 'print'
                        ? ReferencePos.navy
                        : f == 'pdf'
                            ? ReferencePos.blue
                            : ReferencePos.green),
                onPressed: () => export(context, f),
                icon:
                    Icon(f == 'print' ? Icons.print_outlined : Icons.download),
                label: Text(f == 'print'
                    ? 'Print 80mm (Thermal)'
                    : f == 'pdf'
                        ? 'Export PDF'
                        : 'Export Excel')),
        ])
      : PopupMenuButton<String>(
          tooltip: sw ? 'Ripoti yangu' : 'My summary report',
          icon: const Icon(Icons.summarize_outlined),
          itemBuilder: (_) => [
                const PopupMenuItem(value: 'print', child: Text('Print 80mm')),
                const PopupMenuItem(value: 'pdf', child: Text('PDF')),
                const PopupMenuItem(value: 'xlsx', child: Text('Excel'))
              ],
          onSelected: (f) => export(context, f));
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
      if (widget.staff.isEmpty)
        for (final b in widget.bills)
          if (b['staff'] != null) b['staff'].toString(): b['waiter'].toString()
    };
    num due(String id) =>
        (groups[id] ?? []).fold<num>(0, (s, b) => s + (b['due'] as num));
    final ids = names.keys
        .where((id) => names[id]!.toLowerCase().contains(search))
        .toList()
      ..sort((a, b) {
        final byDue = due(b).compareTo(due(a));
        return byDue != 0
            ? byDue
            : names[a]!.toLowerCase().compareTo(names[b]!.toLowerCase());
      });
    final id = names.containsKey(selected) ? selected : ids.firstOrNull;
    final total = id == null ? 0 : due(id);
    final paid = value(cash) + value(mobile) + value(credit);

    final metric =
        widget.staff.where((p) => p['id'].toString() == id).firstOrNull ?? {};
    Widget metricCell(String title, num amount, Color color) =>
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ReferencePos.label(title),
          const SizedBox(height: 5),
          Text('${_money(amount)} /=',
              style: TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w800, color: color))
        ]);
    Widget amountBox(
            TextEditingController controller, String title, Color tint) =>
        Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
                color: const Color(0xfff8fafc),
                border: Border.all(color: ReferencePos.border),
                borderRadius: BorderRadius.circular(12)),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(children: [
                    Expanded(
                        child: Text(title,
                            style: const TextStyle(
                                fontWeight: FontWeight.w700, fontSize: 12))),
                    TextButton(
                        style: TextButton.styleFrom(
                            backgroundColor: tint.withValues(alpha: .12),
                            foregroundColor: tint),
                        onPressed: busy
                            ? null
                            : () => setState(() => controller.text = _money(
                                (total - paid + value(controller))
                                    .clamp(0, total))),
                        child: Text(t('Weka Zote', 'Fill All')))
                  ]),
                  const SizedBox(height: 5),
                  TextField(
                      controller: controller,
                      enabled: !busy,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(hintText: '0'),
                      onChanged: (_) => setState(() {})),
                ]));
    final list = ReferencePos.card(
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ReferencePos.heading(t('Orodha ya Wahudumu', 'Staff List'),
          dark: true,
          trailing: Text(t('Gusa kupokea malipo', 'Select to settle'),
              style: const TextStyle(fontSize: 10, color: Color(0xff94a3b8)))),
      Padding(
          padding: const EdgeInsets.all(10),
          child: TextField(
              decoration: InputDecoration(
                  hintText: t('Tafuta jina', 'Search name'),
                  prefixIcon: const Icon(Icons.search, size: 18)),
              onChanged: (v) => setState(() => search = v.toLowerCase()))),
      if (ids.isEmpty)
        Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 16),
            child: Text(
                search.isEmpty
                    ? t('Hakuna mhudumu aliyepatikana.', 'No waiters found.')
                    : t('Hakuna mhudumu anayelingana na "$search".',
                        'No waiter matches "$search".'),
                style:
                    const TextStyle(fontSize: 12, color: ReferencePos.muted))),
      for (final key in ids)
        Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
            child: Material(
                color: key == id ? ReferencePos.navy : Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: const BorderSide(color: ReferencePos.border)),
                child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: busy
                        ? null
                        : () => setState(() {
                              selected = key;
                              requestId = _requestId();
                              for (final c in [
                                cash,
                                mobile,
                                credit,
                                debtor,
                                reference
                              ]) {
                                c.clear();
                              }
                            }),
                    child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(children: [
                          Expanded(
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Text(names[key]!,
                                          style: TextStyle(
                                              color: key == id
                                                  ? Colors.white
                                                  : ReferencePos.navy,
                                              fontWeight: FontWeight.w800)),
                                      ReferencePos.badge(
                                          due(key) > 0
                                              ? t('Anadaiwa', 'Due')
                                              : t('Kamili', 'Settled'),
                                          due(key) > 0
                                              ? ReferencePos.red
                                              : ReferencePos.green)
                                    ]),
                                const SizedBox(height: 5),
                                Text(
                                    '${groups[key]?.length ?? 0} ${t('oda', 'orders')}',
                                    style: TextStyle(
                                        fontSize: 11,
                                        color: key == id
                                            ? const Color(0xffcbd5e1)
                                            : ReferencePos.muted)),
                              ])),
                          Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(t('Salio', 'Balance'),
                                    style: const TextStyle(
                                        fontSize: 10,
                                        color: Color(0xff94a3b8))),
                                Text('${_money(due(key))} /=',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        color: due(key) > 0
                                            ? (key == id
                                                ? const Color(0xfffca5a5)
                                                : ReferencePos.red)
                                            : ReferencePos.green)),
                              ])
                        ]))))),
    ]));
    final form = ReferencePos.card(
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
          padding: const EdgeInsets.all(18),
          color: const Color(0xfff8fafc),
          child: Row(children: [
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  ReferencePos.label(
                      t('Mhudumu Aliyechaguliwa', 'Selected Staff')),
                  const SizedBox(height: 6),
                  Wrap(
                      spacing: 10,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                            id == null
                                ? t('Chagua mhudumu', 'Select staff')
                                : names[id]!,
                            style: const TextStyle(
                                fontSize: 24, fontWeight: FontWeight.w900)),
                        ReferencePos.badge(
                            total > 0
                                ? t('Anadaiwa', 'Due')
                                : t('Kamili', 'Settled'),
                            total > 0 ? ReferencePos.red : ReferencePos.green),
                      ])
                ])),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              ReferencePos.label(t('Salio linalodaiwa', 'Outstanding')),
              Text('${_money(total)} /=',
                  style: const TextStyle(
                      fontSize: 26,
                      color: ReferencePos.red,
                      fontWeight: FontWeight.w900))
            ])
          ])),
      Container(
          padding: const EdgeInsets.all(18),
          color: const Color(0xfff8fafc),
          child: ReferencePos.responsiveRow([
            metricCell(t('Mauzo ya Leo', 'Today Sales'),
                metric['sales'] as num? ?? 0, ReferencePos.navy),
            metricCell(t('Amelipa Tayari', 'Already Paid'),
                metric['paid'] as num? ?? 0, ReferencePos.green),
            metricCell(t('Deni la Nyuma', 'Previous Debt'),
                metric['previousDebt'] as num? ?? 0, ReferencePos.amber),
            metricCell(
                t('Salio Linalodaiwa', 'Balance Due'), total, ReferencePos.red),
          ])),
      Padding(
          padding: const EdgeInsets.all(18),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            LayoutBuilder(
                builder: (_, c) => c.maxWidth < 520
                    ? Column(children: [
                        amountBox(cash, 'Cash (TZS)', ReferencePos.green),
                        const SizedBox(height: 12),
                        amountBox(mobile, 'M-Pesa / Mixx / Airtel (TZS)',
                            ReferencePos.blue)
                      ])
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                            Expanded(
                                child: amountBox(
                                    cash, 'Cash (TZS)', ReferencePos.green)),
                            const SizedBox(width: 14),
                            Expanded(
                                child: amountBox(
                                    mobile,
                                    'M-Pesa / Mixx / Airtel (TZS)',
                                    ReferencePos.blue))
                          ])),
            if (value(mobile) > 0) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                  initialValue: mobileMethod,
                  items: [
                    for (final m in ['M-Pesa', 'Mixx by Yas', 'Airtel Money'])
                      DropdownMenuItem(value: m, child: Text(m))
                  ],
                  onChanged:
                      busy ? null : (v) => setState(() => mobileMethod = v!)),
              const SizedBox(height: 8),
              TextField(
                  controller: reference,
                  enabled: !busy,
                  decoration: InputDecoration(
                      labelText:
                          t('Rejea ya muamala', 'Transaction reference'))),
            ],
            const SizedBox(height: 16),
            Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                    color: const Color(0xfffffbeb),
                    border: Border.all(color: const Color(0xfffcd34d)),
                    borderRadius: BorderRadius.circular(12)),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                          t('Bili Iliyosainiwa (Sign / Mkopo)',
                              'Signed Bill / Credit'),
                          style: const TextStyle(
                              fontSize: 14,
                              color: Color(0xff92400e),
                              fontWeight: FontWeight.w800)),
                      const SizedBox(height: 14),
                      Text(
                          t('Kiasi cha Sign / Mkopo (TZS)',
                              'Credit Amount (TZS)'),
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 6),
                      TextField(
                          controller: credit,
                          enabled: !busy,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: const InputDecoration(hintText: '0'),
                          onChanged: (_) => setState(() {})),
                      if (value(credit) > 0) ...[
                        const SizedBox(height: 12),
                        TextField(
                            controller: debtor,
                            enabled: !busy,
                            decoration: InputDecoration(
                                labelText: t('Nani Amesaini / Atalipa?',
                                    'Who signed / will pay?')))
                      ],
                    ])),
            const SizedBox(height: 16),
            Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                    color: ReferencePos.navy,
                    borderRadius: BorderRadius.circular(12)),
                child: DefaultTextStyle.merge(
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                    child: Column(children: [
                      Row(children: [
                        Expanded(
                            child: Text(t('Salio Linalodaiwa', 'Outstanding'))),
                        Text('${_money(total)} /=')
                      ]),
                      const SizedBox(height: 12),
                      Row(children: [
                        Expanded(
                            child: Text(t(
                                'Jumla Iliyoingizwa Sasa (Cash + Simu + Sign)',
                                'Cash + Mobile + Credit'))),
                        Text('${_money(paid)} /=',
                            style: const TextStyle(
                                color: Color(0xff34d399),
                                fontWeight: FontWeight.w800))
                      ]),
                      const Divider(color: Color(0xff334155), height: 28),
                      Row(children: [
                        Expanded(
                            child: Text(
                                t('SALIO LINALOBAKI (SHORTAGE)',
                                    'REMAINING BALANCE'),
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800))),
                        Text('${_money(total - paid)} /=',
                            style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                                color: total > paid
                                    ? const Color(0xfff87171)
                                    : const Color(0xff34d399)))
                      ]),
                    ]))),
            const SizedBox(height: 16),
            Row(children: [
              TextButton(
                  onPressed: busy
                      ? null
                      : () => setState(() {
                            for (final c in [
                              cash,
                              mobile,
                              credit,
                              debtor,
                              reference
                            ]) {
                              c.clear();
                            }
                          }),
                  child: Text(t('Futa', 'Clear'))),
              const SizedBox(width: 10),
              Expanded(
                  child: FilledButton.icon(
                      onPressed: busy ||
                              id == null ||
                              paid <= 0 ||
                              paid > total ||
                              [cash, mobile, credit].any((c) => value(c) < 0)
                          ? null
                          : () => submit(id),
                      icon: const Icon(Icons.check_box_outlined),
                      label: Text(busy
                          ? '...'
                          : t('POKEA MALIPO', 'RECEIVE PAYMENT')))),
            ]),
            if ((groups[id] ?? []).isNotEmpty)
              ExpansionTile(
                  title: Text(t('Oda za Mhudumu', 'Staff Orders')),
                  children: [
                    for (final b in groups[id]!)
                      ListTile(
                          title: Text('${b['number']} - ${b['table']}'),
                          subtitle: Text('${_money(b['due'] as num)} /='),
                          trailing: const Icon(Icons.receipt_long),
                          onTap: widget.onOpenBill == null
                              ? null
                              : () => widget.onOpenBill!(b['id'].toString()))
                  ]),
          ])),
    ]));
    final header = Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        color: ReferencePos.navy,
        child: LayoutBuilder(builder: (_, c) {
          final brand = SizedBox(width: c.maxWidth < 360 ? c.maxWidth : 360, child: Row(children: [
            Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    color: ReferencePos.green,
                    borderRadius: BorderRadius.circular(12)),
                child: const Icon(Icons.receipt_long, color: Colors.white)),
            const SizedBox(width: 12),
            Expanded(child: Text(t('Skrini ya Keshia (POS)', 'Cashier POS'),
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800)))
          ]));
          return c.maxWidth < 850
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [brand, const SizedBox(height: 10), _tabs()])
              : Row(children: [
                  brand,
                  const SizedBox(width: 30),
                  Expanded(child: _tabs())
                ]);
        }));
    Widget content;
    if (page == 1) {
      content = ReferencePos.card(Column(children: [
        ReferencePos.heading(t('Daftari la Madeni', 'Debtors Ledger')),
        for (final key in ids.where((k) => due(k) > 0))
          ListTile(
              title: Text(names[key]!),
              subtitle: Text('${_money(due(key))} /='),
              trailing: FilledButton(
                  onPressed: () => setState(() {
                        selected = key;
                        page = 0;
                      }),
                  child: Text(t('LIPA DENI', 'PAY DEBT')))),
        Padding(
            padding: const EdgeInsets.all(18),
            child: FilledButton.icon(
                onPressed: () => showDebtors(
                    context, widget.venue, widget.sw, widget.refresh),
                icon: const Icon(Icons.menu_book),
                label: Text(t('Wateja / Sign', 'Customers / Signed Credit')))),
      ]));
    } else if (page == 2) {
      content = ReferencePos.card(Column(children: [
        ReferencePos.heading(t(
            'Ripoti ya Mauzo na Makabidhiano', 'Sales and Settlement Report')),
        Padding(
            padding: const EdgeInsets.all(24),
            child: RoleSummaryReport(
                unit: widget.venue, sw: widget.sw, expanded: true)),
      ]));
    } else {
      content = LayoutBuilder(
          builder: (_, c) => c.maxWidth < 760
              ? Column(children: [list, const SizedBox(height: 18), form])
              : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SizedBox(width: c.maxWidth * .29, child: list),
                  const SizedBox(width: 18),
                  Expanded(child: form)
                ]));
    }
    return Theme(
        data: ReferencePos.theme(context),
        child: Container(
            color: ReferencePos.background,
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  header,
                  Padding(padding: const EdgeInsets.all(18), child: content)
                ])));
  }

  Widget _tabs() => ReferencePos.tabs([
        t('Hesabu ya Wahudumu', 'Staff Settlement'),
        t('Daftari la Madeni', 'Debtors Ledger'),
        t('Ripoti', 'Reports')
      ], page, (v) => setState(() => page = v), dark: true);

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
      final receipt = res['receipt'] as Map?;
      final rows = receipt == null ? [['Cash',cash.text],['Simu',mobile.text],['Sign',credit.text]] : [
        ['Ref',receipt['reference'].toString()],['Mhudumu',receipt['staff'].toString()],['Keshia',receipt['cashier'].toString()],
        ['Deni kabla',receipt['before'].toString()],['Cash',receipt['cash'].toString()],['Simu',receipt['mobile'].toString()],
        ['Pesa zilizopokelewa',((receipt['cash'] as num)+(receipt['mobile'] as num)).toString()],
        ['Sign kwa '+(receipt['debtor']?.toString()??''),receipt['credit'].toString()],['Salio la mhudumu',receipt['remaining'].toString()],
      ];
      for (final c in [cash, mobile, credit, debtor, reference]) {
        c.clear();
      }
      widget.refresh();
      try {
        await BarBill.report(t('Risiti ya Makabidhiano', 'Settlement Receipt'),
            ['Method', 'Amount'], rows, 'print');
      } catch (_) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t(
          'Malipo yamehifadhiwa. Printer imeshindwa; usilipe tena.',
          'Payment saved. Printing failed; do not pay again.'))));
      }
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
