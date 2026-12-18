import 'package:flutter/material.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_core/core/services/bar_offline_till.dart';
import '../bar_ui_kit.dart';

typedef _Row = Map<String, dynamic>;

class BarDutyButton extends StatelessWidget {
  final BarWorkspaceSnapshot snapshot;
  final String? venue;
  final bool sw;
  final Future<void> Function() refresh;
  final bool compact;
  const BarDutyButton(
      {super.key,
      required this.snapshot,
      required this.venue,
      required this.sw,
      required this.refresh,
      this.compact = false});

  @override
  Widget build(BuildContext context) {
    final unit = venue ??
        (snapshot.stations.length == 1
            ? snapshot.stations.first.businessUnitId
            : null);
    final isCompact = compact || MediaQuery.sizeOf(context).width < 600;
    Future<void> openDuty() async {
      final units = snapshot.stations.map((e) => e.businessUnitId).toSet();
      final selected = unit ??
          await showDialog<String>(
              context: context,
              builder: (ctx) => SimpleDialog(
                    title: Text(sw ? 'Chagua eneo' : 'Select venue'),
                    children: [
                      for (final id in units)
                        SimpleDialogOption(
                            onPressed: () => Navigator.pop(ctx, id),
                            child: Text(snapshot.stations
                                .where((s) => s.businessUnitId == id)
                                .map((s) => s.name)
                                .join(', ')))
                    ],
                  ));
      if (selected == null || !context.mounted) return;
      await Navigator.push(context,
          MaterialPageRoute<void>(builder: (_) => _DutyPage(this, selected)));
      if (context.mounted) await refresh();
    }

    if (isCompact) {
      return IconButton(
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
        icon: const Icon(Icons.badge_outlined, size: 19),
        tooltip: sw ? 'Zamu & Pesa' : 'Shift & Duty',
        onPressed: openDuty,
      );
    }

    return OutlinedButton.icon(
      icon: const Icon(Icons.badge_outlined, size: 16),
      label: Text(
        sw ? 'Zamu & Pesa' : 'Shift & Duty',
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
      ),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        visualDensity: VisualDensity.compact,
      ),
      onPressed: openDuty,
    );
  }
}

class _DutyPage extends StatefulWidget {
  final BarDutyButton config;
  final String unit;
  const _DutyPage(this.config, this.unit);
  @override
  State<_DutyPage> createState() => _DutyState();
}

class _DutyState extends State<_DutyPage> {
  _Row data = {};
  bool busy = false;
  String? error;
  String? counter, employee;
  String mode = 'PayFirst';
  int depositPercent = 50;
  String shiftType = 'Evening';
  int hours = 8;
  final reason = TextEditingController();
  final selected = <String>{};
  bool get sw => widget.config.sw;
  String t(String kiswahili, String english) => sw ? kiswahili : english;
  List<_Row> rows(String name) => (data[name] as List? ?? []).cast<_Row>();
  String money(num value) => BarClassic.tzs(value.toDouble());

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    reason.dispose();
    super.dispose();
  }

  Future<void> load() async {
    setState(() {
      busy = true;
      error = null;
    });
    final next = await ApiService.barControls(widget.unit);
    if (!mounted) return;
    setState(() {
      data = next;
      error = next['error']?.toString();
      busy = false;
      selected.clear();
    });
  }

  Future<void> send(
      String action, String title, String subtitle, _Row body) async {
    if (busy) return;
    final pin = await BarClassic.promptPin(context,
        title: title, subtitle: subtitle, isSwahili: sw);
    if (!mounted || pin == null || busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    final res = await ApiService.barControls(widget.unit,
        action: action, body: {...body, 'pin': pin});
    if (!mounted) return;
    if (res['success'] != true) {
      setState(() {
        busy = false;
        error = res['error']?.toString() ?? t('Jaribu tena', 'Try again');
      });
      return;
    }
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(t('Imehifadhiwa', 'Saved'))));
    reason.clear();
    await load();
  }

  Future<void> _toggleStaffDuty(_Row staffRow, bool nextOnDuty) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    final res = await ApiService.barControls(
      widget.unit,
      action: 'toggle-duty',
      body: {
        'id': staffRow['id'],
        'employeeId': staffRow['id'],
        'pin': '',
        'isOnDuty': nextOnDuty,
        if (!nextOnDuty) 'reason': t('Amezuiwa na Meneja', 'Set off-duty by Manager'),
      },
    );
    if (!mounted) return;
    if (res['success'] != true) {
      setState(() {
        busy = false;
        error = res['error']?.toString() ?? t('Imeshindikana kubadili hali ya zamu', 'Failed to update duty status');
      });
      return;
    }
    final name = (staffRow['fullName'] ?? '').toString();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          nextOnDuty
              ? t('$name amerudishwa kwenye zamu', '$name is back ON DUTY')
              : t('$name amezuiwa asiwe zamu', '$name set OFF DUTY (blocked)'),
        ),
      ),
    );
    await load();
  }

  Future<double?> amount(String label, {num? initial, num? max}) async {
    String raw = initial != null && initial > 0 ? initial.toInt().toString() : '';
    return showDialog<double>(
        context: context,
        builder: (ctx) => StatefulBuilder(builder: (ctx, update) {
              final value = double.tryParse(raw.isEmpty ? '0' : raw);
              final valid = value != null &&
                  value.isFinite &&
                  value > 0 &&
                  (max == null || value <= max);
              Widget keyBtn(String key, {VoidCallback? onTap}) => Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: SizedBox(
                        height: 52,
                        child: OutlinedButton(
                          onPressed: onTap ??
                              () => update(() {
                                    if (raw.length < 10) raw += key;
                                  }),
                          child: Text(key,
                              style: const TextStyle(
                                  fontSize: 20, fontWeight: FontWeight.w700)),
                        ),
                      ),
                    ),
                  );
              return AlertDialog(
                scrollable: true,
                title: Text(label),
                content: SizedBox(
                  width: 300,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 14),
                        decoration: BoxDecoration(
                          color: Theme.of(ctx)
                              .colorScheme
                              .surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          'TZS ${raw.isEmpty ? "0" : money(value ?? 0).replaceAll("TZS ", "")}',
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                              fontSize: 24, fontWeight: FontWeight.w800),
                        ),
                      ),
                      if (max != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text('${t("Kiwango cha juu", "Max")}: ${money(max)}',
                              style: Theme.of(ctx).textTheme.bodySmall),
                        ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final preset in const [10000, 20000, 50000, 100000])
                            if (max == null || preset <= max)
                              ActionChip(
                                label: Text('${preset ~/ 1000}K'),
                                onPressed: () =>
                                    update(() => raw = preset.toString()),
                              ),
                          if (max != null && max > 0)
                            ActionChip(
                              label: Text(t('Kamili', 'Exact')),
                              onPressed: () => update(
                                  () => raw = max.toInt().toString()),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(children: [keyBtn('1'), keyBtn('2'), keyBtn('3')]),
                      Row(children: [keyBtn('4'), keyBtn('5'), keyBtn('6')]),
                      Row(children: [keyBtn('7'), keyBtn('8'), keyBtn('9')]),
                      Row(children: [
                        keyBtn('000', onTap: () => update(() {
                              if (raw.isNotEmpty && raw.length <= 7) raw += '000';
                            })),
                        keyBtn('0'),
                        keyBtn('⌫', onTap: () => update(() {
                              if (raw.isNotEmpty) {
                                raw = raw.substring(0, raw.length - 1);
                              }
                            })),
                      ]),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: Text(t('Rudi', 'Back'))),
                  FilledButton(
                      onPressed: valid ? () => Navigator.pop(ctx, value) : null,
                      child: Text(t('Endelea', 'Continue'))),
                ],
              );
            }));
  }

  Future<void> receive(List<_Row> batch) async {
    final count =
        await amount(t('Hesabu pesa ulizopokea', 'Count cash received'));
    if (count == null || !mounted) return;
    final total = batch.fold<num>(0, (sum, x) => sum + x['amount']);
    if (count > total) {
      setState(() => error = t(
          'Zimezidi. Hakiki bili.', 'Over the batch total. Check the bills.'));
      return;
    }
    final allocation = <String, double>{};
    if (count < total) {
      var remaining = count;
      for (final line in batch) {
        if (!mounted) return;
        final cap =
            (line['amount'] as num).toDouble().clamp(0.0, remaining).toDouble();
        final part = cap == 0
            ? 0.0
            : await showDialog<double>(
                context: context,
                builder: (ctx) {
                  double? v = cap;
                  return StatefulBuilder(
                      builder: (ctx, update) => AlertDialog(
                              scrollable: true,
                              title: Text(
                                  '${line['orderNumber']}  ${money(line['amount'])}'),
                              content: TextFormField(
                                  initialValue: cap.toString(),
                                  keyboardType: TextInputType.number,
                                  decoration: InputDecoration(
                                      labelText: t('Kiasi kilichopokelewa',
                                          'Amount received'),
                                      helperText:
                                          '${t("Salio", "To allocate")} ${money(remaining)}'),
                                  onChanged: (s) =>
                                      update(() => v = double.tryParse(s))),
                              actions: [
                                FilledButton(
                                    onPressed: v != null && v! >= 0 && v! <= cap
                                        ? () => Navigator.pop(ctx, v)
                                        : null,
                                    child: Text(t('Endelea', 'Next')))
                              ]));
                });
        if (part == null) return;
        allocation[line['id']] = part;
        remaining -= part;
      }
      if (remaining.abs() > 0.001) {
        setState(() => error =
            t('Gawa pesa zote kwenye bili', 'Allocate all counted cash'));
        return;
      }
    }
    await send('receive', t('Pokea pesa', 'Receive cash'),
        '${batch.first['waiterName']} - ${money(count)} / ${money(total)}', {
      'id': batch.first['batchId'],
      'amount': count,
      'allocations': allocation
    });
  }

  Widget heading(String text) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Text(text, style: Theme.of(context).textTheme.titleMedium));

  Widget _summaryRow(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label),
            Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final stations = widget.config.snapshot.stations
        .where((e) => e.businessUnitId == widget.unit)
        .toList();
    final held = rows('held');
    final batches = <String, List<_Row>>{};
    for (final row in held) {
      if (row['batchId'] != null &&
          row['disputed'] != true &&
          row['mine'] != true) {
        (batches[row['batchId']] ??= []).add(row);
      }
    }
    final total = held
        .where((x) => selected.contains(x['id']))
        .fold<num>(0, (sum, x) => sum + x['amount']);
    return Scaffold(
        appBar: AppBar(
            title: Text(t('Zamu na pesa', 'Shift and cash')),
            actions: [
              IconButton(
                  onPressed: busy ? null : load,
                  icon: const Icon(Icons.refresh))
            ]),
        body: SafeArea(
            child: Column(children: [
          if (busy) const LinearProgressIndicator(),
          if (error != null)
            MaterialBanner(content: Text(error!), actions: [
              TextButton(
                  onPressed: load, child: Text(t('Pakia tena', 'Refresh')))
            ]),
          Expanded(
              child: AbsorbPointer(
                  absorbing: busy,
                  child: Center(
                      child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 620),
                          child: ListView(
                              padding: const EdgeInsets.all(16),
                              children: [
                                heading(t('Zamu yangu', 'My shift')),
                                if (!busy)
                                  Card(
                                    color: data['onDuty'] == false ? Colors.red.shade50 : Colors.green.shade50,
                                    child: ListTile(
                                      leading: Icon(
                                        data['onDuty'] == false ? Icons.block_rounded : Icons.check_circle_rounded,
                                        color: data['onDuty'] == false ? Colors.red.shade700 : Colors.green.shade700,
                                      ),
                                      title: Text(
                                        data['onDuty'] == false
                                            ? t('Umezuiwa Zamu (Off Duty)', 'Blocked Off-Duty')
                                            : t('Upo Kwenye Zamu (Kiotomatiki)', 'On Duty (Default Active)'),
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          color: data['onDuty'] == false ? Colors.red.shade900 : Colors.green.shade900,
                                        ),
                                      ),
                                      subtitle: Text(
                                        data['onDuty'] == false
                                            ? ((data['blockReason']?.toString().isNotEmpty == true)
                                                ? data['blockReason'].toString()
                                                : t('Meneja amekuzuia kwa sasa. Wasiliana naye.', 'Your Manager has set you off-duty.'))
                                            : t('Wafanyakazi wote wapo kwenye zamu moja kwa moja.', 'All active staff are on duty by default.'),
                                      ),
                                    ),
                                  ),
                                for (final duty in rows('duties'))
                                  Card(
                                      child: ListTile(
                                          leading: Icon(duty['acceptedAt'] == null
                                              ? Icons.schedule
                                              : Icons.check_circle_outline),
                                          title: Text(
                                              stations.where((x) => x.id == duty['stationId']).firstOrNull?.name ??
                                                  'Counter'),
                                          subtitle: Text(
                                              '${DateTime.parse(duty['fromUtc']).toLocal().toString().substring(0, 16)} - ${DateTime.parse(duty['untilUtc']).toLocal().toString().substring(0, 16)}'),
                                          trailing: duty['acceptedAt'] == null
                                              ? FilledButton(
                                                  onPressed: () => send(
                                                      'accept',
                                                      t('Anza zamu',
                                                          'Start shift'),
                                                      duty['reason'],
                                                      {'id': duty['id']}),
                                                  child: Text(t('Anza', 'Start')))
                                              : IconButton(
                                                  tooltip: t('Sajili kwa kaunta offline', 'Enroll offline till'),
                                                  icon: const Icon(Icons.download_outlined),
                                                  onPressed: busy ? null : () async {
                                                    final pin = await BarClassic.promptPin(context,
                                                      title: t('Sajili kaunta offline', 'Enroll offline till'),
                                                      subtitle: t('Weka PIN yako', 'Enter your PIN'), isSwahili: sw);
                                                    if (pin == null || !mounted) {
                                                      return;
                                                    }
                                                    try {
                                                      await BarOfflineTill.instance.enroll(widget.unit, duty['stationId'], pin);
                                                      if (context.mounted) {
                                                        ScaffoldMessenger.of(context).showSnackBar(
                                                          SnackBar(content: Text(t('Umesajiliwa', 'Till enrollment saved'))));
                                                      }
                                                    } catch (e) {
                                                      if (mounted) setState(() => error = e.toString());
                                                    }
                                                  },
                                                ))),
                                if (rows('creditOrders').isNotEmpty) ...[
                                  heading(t('Bili za mkopo', 'Credit approvals')),
                                  TextField(
                                    controller: reason,
                                    decoration: InputDecoration(labelText: t('Sababu ya mkopo', 'Credit approval reason')),
                                    onChanged: (_) => setState(() {}),
                                  ),
                                  for (final bill in rows('creditOrders'))
                                    ListTile(
                                      title: Text(bill['orderNumber'].toString()),
                                      subtitle: Text(bill['barGuestProfileId'] == null
                                          ? t('Mteja hajajulikana', 'Guest identification required')
                                          : t('Mteja ametambuliwa', 'Identified guest')),
                                      trailing: FilledButton(
                                        onPressed: reason.text.trim().isEmpty || bill['barGuestProfileId'] == null ? null : () async {
                                          final limit = await amount(t('Kiwango cha juu cha mkopo', 'Maximum approved credit'));
                                          if (limit == null || !mounted) return;
                                          await send('approve-credit', t('Idhinisha mkopo', 'Approve credit'),
                                              '${bill['orderNumber']} • ${money(limit)} • ${reason.text}',
                                              {'id': bill['id'], 'amount': limit, 'reason': reason.text.trim()});
                                        },
                                        child: Text(t('Idhinisha', 'Approve')),
                                      ),
                                    ),
                                ],
                                if (data['manage'] == true) ...[
                                  heading(t('Jedwali la Zamu (Wafanyakazi Wote)', 'Staff Duty Control (On-Duty by Default)')),
                                  Text(
                                    t(
                                      'Kila mfanyakazi yupo kwenye zamu kiotomatiki. Zima swichi ili kumzuia mfanyakazi asiwe zamu.',
                                      'Every staff member is ON DUTY by default. Turn off the switch to block someone off-duty.',
                                    ),
                                    style: Theme.of(context).textTheme.bodySmall,
                                  ),
                                  const SizedBox(height: 10),
                                  Card(
                                    clipBehavior: Clip.antiAlias,
                                    child: rows('staff').isEmpty
                                        ? Padding(
                                            padding: const EdgeInsets.all(16),
                                            child: Text(t('Hakuna wafanyakazi wengine kwenye baa hii bado.', 'No other staff assigned to this venue yet.')),
                                          )
                                        : SingleChildScrollView(
                                            scrollDirection: Axis.horizontal,
                                            child: DataTable(
                                              headingRowHeight: 40,
                                              dataRowMinHeight: 48,
                                              dataRowMaxHeight: 56,
                                              columnSpacing: 20,
                                              columns: [
                                                DataColumn(label: Text(t('Mfanyakazi', 'Staff'), style: const TextStyle(fontWeight: FontWeight.w800))),
                                                DataColumn(label: Text(t('Cheo', 'Role'), style: const TextStyle(fontWeight: FontWeight.w800))),
                                                DataColumn(label: Text(t('Hali ya Zamu', 'Duty Status'), style: const TextStyle(fontWeight: FontWeight.w800))),
                                                DataColumn(label: Text(t('Zamu / Zuia', 'Allow / Block'), style: const TextStyle(fontWeight: FontWeight.w800))),
                                              ],
                                              rows: [
                                                for (final s in rows('staff'))
                                                  DataRow(
                                                    cells: [
                                                      DataCell(Text((s['fullName'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w700))),
                                                      DataCell(Text((s['role'] ?? '').toString())),
                                                      DataCell(
                                                        Container(
                                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                                          decoration: BoxDecoration(
                                                            color: (s['isOnDuty'] != false) ? Colors.green.shade50 : Colors.red.shade50,
                                                            borderRadius: BorderRadius.circular(20),
                                                            border: Border.all(
                                                              color: (s['isOnDuty'] != false) ? Colors.green.shade300 : Colors.red.shade300,
                                                            ),
                                                          ),
                                                          child: Text(
                                                            (s['isOnDuty'] != false)
                                                                ? t('Zamu Hai', 'On Duty')
                                                                : t('Amezuiwa', 'Blocked'),
                                                            style: TextStyle(
                                                              fontSize: 11.5,
                                                              fontWeight: FontWeight.w800,
                                                              color: (s['isOnDuty'] != false) ? Colors.green.shade800 : Colors.red.shade800,
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                      DataCell(
                                                        Switch(
                                                          value: s['isOnDuty'] != false,
                                                          activeThumbColor: Colors.green.shade700,
                                                          onChanged: busy ? null : (val) => _toggleStaffDuty(s, val),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                              ],
                                            ),
                                          ),
                                  ),
                                  const SizedBox(height: 16),
                                  heading(t('Panga zamu au malipo',
                                      'Assign staff or set payment rules')),
                                  DropdownButtonFormField<String>(
                                      isExpanded: true,
                                      decoration: InputDecoration(
                                          labelText: t('Kaunta', 'Counter')),
                                      items: [
                                        for (final s in stations)
                                          DropdownMenuItem(
                                              value: s.id, child: Text(s.name))
                                      ],
                                      onChanged: (v) =>
                                          setState(() => counter = v)),
                                  const SizedBox(height: 10),
                                  DropdownButtonFormField<int>(
                                      initialValue: hours,
                                      decoration: InputDecoration(
                                          labelText: t('Muda', 'Duration')),
                                      items: [
                                        for (final h in [
                                          1,
                                          2,
                                          4,
                                          6,
                                          8,
                                          10,
                                          12,
                                          16
                                        ])
                                          DropdownMenuItem(
                                              value: h,
                                              child:
                                                  Text(t('Saa $h', '$h hours')))
                                      ],
                                      onChanged: (v) =>
                                          setState(() => hours = v!)),
                                  const SizedBox(height: 10),
                                  TextField(
                                      controller: reason,
                                      decoration: InputDecoration(
                                          labelText: t('Sababu', 'Reason')),
                                      onChanged: (_) => setState(() {})),
                                  const SizedBox(height: 16),
                                  const SizedBox(height: 10),
                                  DropdownButtonFormField<String>(
                                      initialValue: shiftType,
                                      decoration: InputDecoration(
                                          labelText:
                                              t('Aina ya zamu', 'Shift type')),
                                      items: [
                                        for (final st in const [
                                          'Morning',
                                          'Afternoon',
                                          'Evening',
                                          'Night',
                                          'Overnight',
                                          'Weekend',
                                          'SpecialEvent',
                                          'Emergency',
                                        ])
                                          DropdownMenuItem(
                                              value: st, child: Text(st))
                                      ],
                                      onChanged: (v) =>
                                          setState(() => shiftType = v!)),
                                  const SizedBox(height: 10),
                                  DropdownButtonFormField<String>(
                                      isExpanded: true,
                                      decoration: InputDecoration(
                                          labelText:
                                              t('Mfanyakazi', 'Employee')),
                                      items: [
                                        for (final s in rows('staff'))
                                          DropdownMenuItem<String>(
                                              value: s['id'],
                                              child: Text(s['fullName']))
                                      ],
                                      onChanged: (v) =>
                                          setState(() => employee = v)),
                                  const SizedBox(height: 12),
                                  FilledButton(
                                      onPressed: counter == null ||
                                              employee == null ||
                                              reason.text.trim().isEmpty
                                          ? null
                                          : () =>
                                              send(
                                                  'assign',
                                                  t('Panga zamu',
                                                      'Assign shift'),
                                                  "${rows('staff').firstWhere((s) => s['id'] == employee)['fullName']} - ${stations.firstWhere((s) => s.id == counter).name} - $shiftType (${hours}h)",
                                                  {
                                                    'id': counter,
                                                    'employeeId': employee,
                                                    'hours': hours,
                                                    'shiftType': shiftType,
                                                    'isEmergency':
                                                        shiftType == 'Emergency',
                                                    'reason': reason.text
                                                  }),
                                      child: Text(t('Panga zamu sasa',
                                          'Assign shift now'))),
                                  const Divider(height: 36),
                                  DropdownButtonFormField<String>(
                                      initialValue: mode,
                                      decoration: InputDecoration(
                                          labelText: t('Utaratibu wa malipo',
                                              'Payment policy')),
                                      items: [
                                        DropdownMenuItem(
                                            value: 'PayFirst',
                                            child: Text(
                                                t('Lipa kwanza', 'Pay First'))),
                                        DropdownMenuItem(
                                            value: 'OpenTab',
                                            child: Text(
                                                t('Bili wazi', 'Open Tab'))),
                                        DropdownMenuItem(
                                            value: 'DepositFirst',
                                            child: Text(t('Amana kwanza',
                                                'Deposit First'))),
                                        DropdownMenuItem(
                                            value: 'AuthorizedCreditOnly',
                                            child: Text(t(
                                                'Mkopo ulioidhinishwa tu',
                                                'Authorized Credit Only'))),
                                      ],
                                      onChanged: (v) =>
                                          setState(() => mode = v!)),
                                  const SizedBox(height: 12),
                                  if (mode == 'DepositFirst')
                                    DropdownButtonFormField<int>(
                                      value: depositPercent,
                                      decoration: InputDecoration(labelText: t('Asilimia ya amana', 'Deposit percentage')),
                                      items: [for (final p in [10, 20, 25, 30, 40, 50, 60, 75, 100])
                                        DropdownMenuItem(value: p, child: Text('$p%'))],
                                      onChanged: (v) => setState(() => depositPercent = v!),
                                    ),
                                  OutlinedButton(
                                      onPressed: counter == null ||
                                              reason.text.trim().isEmpty
                                          ? null
                                          : () => send(
                                                  'policy',
                                                  t('Badili utaratibu',
                                                      'Change payment rules'),
                                                  '${stations.firstWhere((s) => s.id == counter).name} - $mode - ${hours}h',
                                                  {
                                                    'id': counter,
                                                    'mode': mode,
                                                    if (mode == 'DepositFirst') 'depositMinPercent': depositPercent,
                                                    'hours': hours,
                                                    'reason': reason.text
                                                  }),
                                      child: Text(t('Weka utaratibu wa malipo',
                                          'Set payment rules'))),
                                ],
                                if (data['collect'] == true) ...[
                                  if (data['waiterSummary'] is Map) ...[
                                    Card(
                                      color: (data['waiterSummary']
                                                  ['cashHoldBlocked'] ==
                                              true)
                                          ? Colors.red.shade50
                                          : null,
                                      child: Padding(
                                        padding: const EdgeInsets.all(16),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            Text(
                                              "${(data['waiterSummary']['staffName'] ?? '').toString().toUpperCase()} • ${t('ZAMU YA SASA', 'ACTIVE SHIFT')}",
                                              style: const TextStyle(
                                                  fontWeight: FontWeight.w800),
                                            ),
                                            const Divider(),
                                            _summaryRow(
                                                t('Mauzo yangu', 'My sales'),
                                                money(data['waiterSummary']
                                                        ['mySalesTzs'] ??
                                                    0)),
                                            _summaryRow(
                                                t('🟠 Pesa nilizonazo',
                                                    '🟠 Cash in hand'),
                                                money(data['waiterSummary']
                                                        ['cashInHandTzs'] ??
                                                    0)),
                                            _summaryRow(
                                                t('🟢 Nimekabidhi',
                                                    '🟢 Handed over'),
                                                money(data['waiterSummary']
                                                        ['cashHandedOverTzs'] ??
                                                    0)),
                                            _summaryRow(
                                                t('🔵 Bili wazi',
                                                    '🔵 Open bills'),
                                                money(data['waiterSummary']
                                                        ['openBillsTzs'] ??
                                                    0)),
                                            if (data['waiterSummary']
                                                    ['cashHoldBlocked'] ==
                                                true)
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                    top: 8),
                                                child: Text(
                                                  t('Ukomo wa pesa umefika — kabidhi kwa keshia sasa!',
                                                      'Cash holding limit reached — hand over to cashier now!'),
                                                  style: TextStyle(
                                                      color:
                                                          Colors.red.shade800,
                                                      fontWeight:
                                                          FontWeight.w700),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                  ],
                                  heading(t('Pesa kutoka kwa mteja',
                                      'Cash from customer')),
                                  for (final bill in rows('bills'))
                                    Card(
                                        child: ListTile(
                                            title: Text(
                                                "${bill['orderNumber']} - ${bill['tableOrTabLabel'] ?? ''}"),
                                            subtitle:
                                                Text(money(bill['amount'])),
                                            trailing: FilledButton(
                                                onPressed: () async {
                                                  final value = await amount(
                                                      bill['orderNumber'],
                                                      initial: bill['amount'],
                                                      max: bill['amount']);
                                                  if (value != null &&
                                                      mounted) {
                                                    await send(
                                                        'collect',
                                                        t('Nimepokea pesa',
                                                            'Cash collected'),
                                                        "${bill['orderNumber']} - ${money(value)}",
                                                        {
                                                          'id': bill['id'],
                                                          'amount': value
                                                        });
                                                  }
                                                },
                                                child: Text(
                                                    t('Pokea', 'Collect'))))),
                                  heading(t('Kabidhi kwa keshia',
                                      'Hand over to cashier')),
                                  for (final line in held.where((x) =>
                                      x['mine'] == true &&
                                      x['batchId'] == null))
                                    CheckboxListTile(
                                        value: selected.contains(line['id']),
                                        title: Text(line['orderNumber']),
                                        subtitle: Text(money(line['amount'])),
                                        onChanged: (v) => setState(() {
                                              if (v == true) {
                                                selected.add(line['id']);
                                              } else {
                                                selected.remove(line['id']);
                                              }
                                            })),
                                  FilledButton(
                                      onPressed: selected.isEmpty
                                          ? null
                                          : () => send(
                                                  'submit',
                                                  t('Kabidhi pesa',
                                                      'Hand over cash'),
                                                  money(total),
                                                  {
                                                    'id': selected.first,
                                                    'lines': selected.toList()
                                                  }),
                                      child: Text(
                                          '${t("Kabidhi", "Submit")} - ${money(total)}')),
                                ],
                                if (data['cashier'] == true) ...[
                                  heading(t('Pokea kutoka kwa mhudumu',
                                      'Receive staff cash')),
                                  for (final batch in batches.values)
                                    Card(
                                        child: ListTile(
                                            title: Text(
                                                batch.first['waiterName'] ??
                                                    ''),
                                            subtitle: Text(batch
                                                .map((e) => e['orderNumber'])
                                                .join(', ')),
                                            trailing: FilledButton(
                                                onPressed: () => receive(batch),
                                                child: Text(
                                                    t('Hesabu', 'Count'))))),
                                ],
                                for (final line in held.where((e) =>
                                    e['disputed'] == true ||
                                    e['mine'] == true && e['batchId'] != null ||
                                    data['manage'] == true))
                                  ListTile(
                                      leading: Icon(line['disputed'] == true
                                          ? Icons.warning_amber
                                          : Icons.pending_outlined),
                                      title: Text(
                                          "${line['waiterName']} - ${line['orderNumber']}"),
                                      subtitle: Text(line['disputed'] == true
                                          ? t('Tofauti ya pesa',
                                              'Cash discrepancy')
                                          : t('Haijathibitishwa',
                                              'Unconfirmed')),
                                      trailing: Text(money(line['amount']))),
                              ]))))),
        ])));
  }
}
