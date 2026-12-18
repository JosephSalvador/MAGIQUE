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
  final _searchCtrl = TextEditingController();
  final selected = <String>{};
  final _checkedStaff = <String>{};
  bool get sw => widget.config.sw;
  String t(String kiswahili, String english) => sw ? kiswahili : english;
  List<_Row> rows(String name) => (data[name] as List? ?? []).cast<_Row>();
  String money(num value) => BarClassic.tzs(value.toDouble());

  String _friendlyRole(String raw) {
    final l = raw.toLowerCase();
    if (l.contains('bartender')) return t('Mhudumu Baa', 'Bartender');
    if (l.contains('waiter') || l.contains('floor')) return t('Mhudumu', 'Waiter');
    if (l.contains('cashier')) return t('Keshia', 'Cashier');
    if (l.contains('kitchen') || l.contains('chef')) return t('Mpishi / Jikoni', 'Kitchen / Chef');
    if (l.contains('supervisor')) return t('Msimamizi Baa', 'Bar Supervisor');
    if (l.contains('mainstore') || l.contains('store')) return t('Mkuu Stoo', 'Store Lead');
    if (l.contains('baroperations')) return t('Meneja Baa', 'Bar Manager');
    if (l.contains('groupbar')) return t('Meneja Baa Zote', 'Group Bar Manager');
    if (l.contains('accountant')) return t('Mhasibu', 'Accountant');
    if (l.contains('auditor')) return t('Mkaguzi', 'Auditor');
    if (l.contains('owner')) return t('Mmiliki', 'Owner');
    return raw;
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  Future<void> _openShiftRulesDialog(List<BarStationModel> stations) async {
    String? dlgCounter = counter ?? (stations.isNotEmpty ? stations.first.id : null);
    String? dlgEmployee = employee;
    String dlgShiftType = shiftType;
    int dlgHours = hours;
    String dlgMode = mode;
    int dlgDeposit = depositPercent;
    int tab = 0; // 0 = Assign Shift, 1 = Payment Rules
    reason.clear();

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              Expanded(
                child: Text(
                  t('Panga Zamu / Malipo', 'Shift & Payment Rules'),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(ctx),
                icon: const Icon(Icons.close, size: 20),
              ),
            ],
          ),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SegmentedButton<int>(
                    segments: [
                      ButtonSegment(value: 0, label: Text(t('Panga Zamu', 'Assign Shift'))),
                      ButtonSegment(value: 1, label: Text(t('Malipo', 'Payment Rules'))),
                    ],
                    selected: {tab},
                    onSelectionChanged: (s) => setDlg(() => tab = s.first),
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    initialValue: dlgCounter,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: t('Kaunta', 'Counter'), isDense: true),
                    items: [
                      for (final s in stations)
                        DropdownMenuItem(value: s.id, child: Text(s.name)),
                    ],
                    onChanged: (v) => setDlg(() => dlgCounter = v),
                  ),
                  const SizedBox(height: 10),
                  if (tab == 0) ...[
                    DropdownButtonFormField<String>(
                      initialValue: dlgEmployee,
                      isExpanded: true,
                      decoration: InputDecoration(labelText: t('Mfanyakazi', 'Employee'), isDense: true),
                      items: [
                        for (final s in rows('staff'))
                          DropdownMenuItem<String>(value: s['id'], child: Text(s['fullName'].toString())),
                      ],
                      onChanged: (v) => setDlg(() => dlgEmployee = v),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: dlgShiftType,
                            decoration: InputDecoration(labelText: t('Aina', 'Shift Type'), isDense: true),
                            items: [
                              for (final st in const ['Morning', 'Afternoon', 'Evening', 'Night', 'Emergency'])
                                DropdownMenuItem(value: st, child: Text(st)),
                            ],
                            onChanged: (v) => setDlg(() => dlgShiftType = v!),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: DropdownButtonFormField<int>(
                            initialValue: dlgHours,
                            decoration: InputDecoration(labelText: t('Muda', 'Hours'), isDense: true),
                            items: [
                              for (final h in const [2, 4, 6, 8, 10, 12, 16])
                                DropdownMenuItem(value: h, child: Text(t('Saa $h', '${h}h'))),
                            ],
                            onChanged: (v) => setDlg(() => dlgHours = v!),
                          ),
                        ),
                      ],
                    ),
                  ] else ...[
                    DropdownButtonFormField<String>(
                      initialValue: dlgMode,
                      decoration: InputDecoration(labelText: t('Utaratibu wa malipo', 'Payment policy'), isDense: true),
                      items: [
                        DropdownMenuItem(value: 'PayFirst', child: Text(t('Lipa kwanza', 'Pay First'))),
                        DropdownMenuItem(value: 'OpenTab', child: Text(t('Bili wazi', 'Open Tab'))),
                        DropdownMenuItem(value: 'DepositFirst', child: Text(t('Amana kwanza', 'Deposit First'))),
                        DropdownMenuItem(value: 'AuthorizedCreditOnly', child: Text(t('Mkopo ulioidhinishwa tu', 'Authorized Credit Only'))),
                      ],
                      onChanged: (v) => setDlg(() => dlgMode = v!),
                    ),
                    if (dlgMode == 'DepositFirst') ...[
                      const SizedBox(height: 10),
                      DropdownButtonFormField<int>(
                        initialValue: dlgDeposit,
                        decoration: InputDecoration(labelText: t('Asilimia ya amana', 'Deposit %'), isDense: true),
                        items: [
                          for (final p in const [10, 20, 25, 30, 40, 50, 60, 75, 100])
                            DropdownMenuItem(value: p, child: Text('$p%')),
                        ],
                        onChanged: (v) => setDlg(() => dlgDeposit = v!),
                      ),
                    ],
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    controller: reason,
                    decoration: InputDecoration(labelText: t('Sababu *', 'Reason *'), isDense: true),
                    onChanged: (_) => setDlg(() {}),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(t('Ghairi', 'Cancel'))),
            FilledButton(
              onPressed: (dlgCounter == null || reason.text.trim().isEmpty || (tab == 0 && dlgEmployee == null))
                  ? null
                  : () async {
                      Navigator.pop(ctx);
                      if (tab == 0) {
                        await send(
                          'assign',
                          t('Panga zamu', 'Assign shift'),
                          "${rows('staff').firstWhere((s) => s['id'] == dlgEmployee)['fullName']} - ${stations.firstWhere((s) => s.id == dlgCounter).name} - $dlgShiftType (${dlgHours}h)",
                          {
                            'id': dlgCounter,
                            'employeeId': dlgEmployee,
                            'hours': dlgHours,
                            'shiftType': dlgShiftType,
                            'isEmergency': dlgShiftType == 'Emergency',
                            'reason': reason.text.trim(),
                          },
                        );
                      } else {
                        await send(
                          'policy',
                          t('Badili utaratibu', 'Change payment rules'),
                          '${stations.firstWhere((s) => s.id == dlgCounter).name} - $dlgMode - ${dlgHours}h',
                          {
                            'id': dlgCounter,
                            'mode': dlgMode,
                            if (dlgMode == 'DepositFirst') 'depositMinPercent': dlgDeposit,
                            'hours': dlgHours,
                            'reason': reason.text.trim(),
                          },
                        );
                      }
                    },
              child: Text(tab == 0 ? t('Hifadhi Zamu', 'Save Shift') : t('Hifadhi Malipo', 'Save Policy')),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    reason.dispose();
    _searchCtrl.dispose();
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
    final pin=await BarClassic.promptPin(context,title:t('Thibitisha zamu','Confirm duty change'),isSwahili:sw);
    if(pin==null||!mounted)return;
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
        'pin': pin,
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

  Future<void> _runBulkShift(String shiftType, {int durationHours = 8}) async {
    if (busy || _checkedStaff.isEmpty) return;
    final pin=await BarClassic.promptPin(context,title:t('Thibitisha zamu','Confirm duty change'),isSwahili:sw);
    if(pin==null||!mounted)return;
    setState(() {
      busy = true;
      error = null;
    });
    final res = await ApiService.barControls(
      widget.unit,
      action: 'bulk-assign',
      body: {
        'id': counter ?? '00000000-0000-0000-0000-000000000000',
        'pin': pin,
        'employeeIds': _checkedStaff.toList(),
        'shiftType': shiftType,
        'hours': durationHours,
      },
    );
    if (!mounted) return;
    if (res['success'] != true) {
      setState(() {
        busy = false;
        error = res['error']?.toString() ?? t('Imeshindikana kupanga zamu', 'Bulk shift assign failed');
      });
      return;
    }
    final count = _checkedStaff.length;
    _checkedStaff.clear();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          t('Wafanyakazi $count wamepewa zamu ($shiftType)', '$count staff assigned to $shiftType shift'),
        ),
      ),
    );
    await load();
  }

  Future<void> _runBulkDuty(bool nextOnDuty) async {
    if (busy || _checkedStaff.isEmpty) return;
    final pin=await BarClassic.promptPin(context,title:t('Thibitisha zamu','Confirm duty change'),isSwahili:sw);
    if(pin==null||!mounted)return;
    setState(() {
      busy = true;
      error = null;
    });
    final res = await ApiService.barControls(
      widget.unit,
      action: 'bulk-duty',
      body: {
        'id': '00000000-0000-0000-0000-000000000000',
        'pin': pin,
        'employeeIds': _checkedStaff.toList(),
        'isOnDuty': nextOnDuty,
      },
    );
    if (!mounted) return;
    if (res['success'] != true) {
      setState(() {
        busy = false;
        error = res['error']?.toString() ?? t('Imeshindikana kubadili zamu', 'Bulk duty update failed');
      });
      return;
    }
    final count = _checkedStaff.length;
    _checkedStaff.clear();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          nextOnDuty
              ? t('Wafanyakazi $count wamerudishwa zamu', '$count staff set ON DUTY')
              : t('Wafanyakazi $count wamezuiwa zamu', '$count staff set OFF DUTY'),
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
                          constraints: const BoxConstraints(maxWidth: 1020),
                          child: ListView(
                              padding: const EdgeInsets.all(20),
                              children: [
                                if (!busy && data['onDuty'] == false) ...[
                                  Card(
                                    color: Colors.red.shade50,
                                    child: ListTile(
                                      leading: Icon(Icons.block_rounded, color: Colors.red.shade700),
                                      title: Text(
                                        t('Umezuiwa Zamu', 'Blocked Off-Duty'),
                                        style: TextStyle(fontWeight: FontWeight.w800, color: Colors.red.shade900),
                                      ),
                                      subtitle: Text(
                                        (data['blockReason']?.toString().isNotEmpty == true)
                                            ? data['blockReason'].toString()
                                            : t('Meneja amekuzuia kwa sasa.', 'Your Manager has set you off-duty.'),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                ],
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
                                      title: Text(shortOrder(bill['orderNumber'])),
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
                                  Builder(builder: (context) {
                                    final q = _searchCtrl.text.trim().toLowerCase();
                                    final allStaff = rows('staff');
                                    final filtered = q.isEmpty
                                        ? allStaff
                                        : allStaff.where((s) {
                                            final n = (s['fullName'] ?? '').toString().toLowerCase();
                                            final c = (s['employeeCode'] ?? '').toString().toLowerCase();
                                            final r = _friendlyRole((s['role'] ?? '').toString()).toLowerCase();
                                            return n.contains(q) || c.contains(q) || r.contains(q);
                                          }).toList();
                                    return Container(
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(color: const Color(0xFFE2E8F0)),
                                      ),
                                      clipBehavior: Clip.antiAlias,
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.stretch,
                                        children: [
                                          Padding(
                                            padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
                                            child: Wrap(
                                              spacing: 12,
                                              runSpacing: 10,
                                              alignment: WrapAlignment.spaceBetween,
                                              crossAxisAlignment: WrapCrossAlignment.center,
                                              children: [
                                                Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    Text(
                                                      t('Wafanyakazi Kwenye Zamu', 'Staff Duty Roster'),
                                                      style: const TextStyle(
                                                        fontSize: 16,
                                                        fontWeight: FontWeight.w800,
                                                        color: Color(0xFF0F172A),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Container(
                                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                                      decoration: BoxDecoration(
                                                        color: const Color(0xFFF1F5F9),
                                                        borderRadius: BorderRadius.circular(12),
                                                      ),
                                                      child: Text(
                                                        '${allStaff.length}',
                                                        style: const TextStyle(
                                                          fontSize: 12,
                                                          fontWeight: FontWeight.w700,
                                                          color: Color(0xFF475569),
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    SizedBox(
                                                      width: 210,
                                                      height: 36,
                                                      child: TextField(
                                                        controller: _searchCtrl,
                                                        onChanged: (_) => setState(() {}),
                                                        style: const TextStyle(fontSize: 13),
                                                        decoration: InputDecoration(
                                                          hintText: t('Tafuta jina...', 'Search staff...'),
                                                          prefixIcon: const Icon(Icons.search, size: 17),
                                                          isDense: true,
                                                          contentPadding: const EdgeInsets.symmetric(vertical: 8),
                                                          border: OutlineInputBorder(
                                                            borderRadius: BorderRadius.circular(8),
                                                            borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 10),
                                                    FilledButton.icon(
                                                      onPressed: stations.isEmpty ? null : () => _openShiftRulesDialog(stations),
                                                      icon: const Icon(Icons.tune_rounded, size: 16),
                                                      label: Text(
                                                        t('Panga Zamu / Malipo', 'Shift & Rules'),
                                                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                                                      ),
                                                      style: FilledButton.styleFrom(
                                                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ),
                                          if (_checkedStaff.isNotEmpty)
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                                              decoration: const BoxDecoration(
                                                color: Color(0xFFEFF6FF),
                                                border: Border(top: BorderSide(color: Color(0xFFBFDBFE))),
                                              ),
                                              child: Wrap(
                                                spacing: 8,
                                                runSpacing: 8,
                                                crossAxisAlignment: WrapCrossAlignment.center,
                                                children: [
                                                  Text(
                                                    t('Wamechaguliwa ${_checkedStaff.length}', '${_checkedStaff.length} selected'),
                                                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Color(0xFF1D4ED8)),
                                                  ),
                                                  const SizedBox(width: 4),
                                                  FilledButton.tonal(
                                                    onPressed: busy ? null : () => _runBulkShift('Morning'),
                                                    style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
                                                    child: Text(t('Asubuhi (8h)', 'Morning (8h)')),
                                                  ),
                                                  FilledButton.tonal(
                                                    onPressed: busy ? null : () => _runBulkShift('Evening'),
                                                    style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
                                                    child: Text(t('Jioni (8h)', 'Evening (8h)')),
                                                  ),
                                                  FilledButton.tonal(
                                                    onPressed: busy ? null : () => _runBulkShift('Night'),
                                                    style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
                                                    child: Text(t('Usiku (8h)', 'Night (8h)')),
                                                  ),
                                                  OutlinedButton(
                                                    onPressed: busy ? null : () => _runBulkDuty(true),
                                                    style: OutlinedButton.styleFrom(
                                                      visualDensity: VisualDensity.compact,
                                                      foregroundColor: const Color(0xFF047857),
                                                    ),
                                                    child: Text(t('Ruhusu', 'Allow')),
                                                  ),
                                                  OutlinedButton(
                                                    onPressed: busy ? null : () => _runBulkDuty(false),
                                                    style: OutlinedButton.styleFrom(
                                                      visualDensity: VisualDensity.compact,
                                                      foregroundColor: const Color(0xFFB91C1C),
                                                    ),
                                                    child: Text(t('Zuia', 'Block')),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                                            decoration: const BoxDecoration(
                                              color: Color(0xFFF8FAFC),
                                              border: Border(
                                                top: BorderSide(color: Color(0xFFE2E8F0)),
                                                bottom: BorderSide(color: Color(0xFFE2E8F0)),
                                              ),
                                            ),
                                            child: Row(
                                              children: [
                                                SizedBox(
                                                  width: 34,
                                                  child: Checkbox(
                                                    visualDensity: VisualDensity.compact,
                                                    value: filtered.isNotEmpty &&
                                                        filtered.every((s) => _checkedStaff.contains(s['id'].toString())),
                                                    onChanged: (v) => setState(() {
                                                      if (v == true) {
                                                        for (final s in filtered) {
                                                          _checkedStaff.add(s['id'].toString());
                                                        }
                                                      } else {
                                                        _checkedStaff.clear();
                                                      }
                                                    }),
                                                  ),
                                                ),
                                                Expanded(
                                                  flex: 4,
                                                  child: Text(
                                                    t('MFANYAKAZI', 'STAFF'),
                                                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF64748B), letterSpacing: 0.5),
                                                  ),
                                                ),
                                                Expanded(
                                                  flex: 3,
                                                  child: Text(
                                                    t('CHEO', 'ROLE'),
                                                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF64748B), letterSpacing: 0.5),
                                                  ),
                                                ),
                                                Expanded(
                                                  flex: 2,
                                                  child: Text(
                                                    t('HALI', 'STATUS'),
                                                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF64748B), letterSpacing: 0.5),
                                                  ),
                                                ),
                                                Expanded(
                                                  flex: 2,
                                                  child: Align(
                                                    alignment: Alignment.centerRight,
                                                    child: Text(
                                                      t('ZAMU / ZUIA', 'ON / BLOCK'),
                                                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF64748B), letterSpacing: 0.5),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          if (filtered.isEmpty)
                                            Padding(
                                              padding: const EdgeInsets.all(24),
                                              child: Center(
                                                child: Text(
                                                  t('Hakuna wafanyakazi waliopatikana.', 'No staff found.'),
                                                  style: const TextStyle(color: Color(0xFF64748B)),
                                                ),
                                              ),
                                            )
                                          else
                                            for (int i = 0; i < filtered.length; i++)
                                              Builder(builder: (_) {
                                                final s = filtered[i];
                                                final onDuty = s['isOnDuty'] != false;
                                                final name = (s['fullName'] ?? '').toString();
                                                final code = (s['employeeCode'] ?? '').toString();
                                                final roleLabel = _friendlyRole((s['role'] ?? '').toString());
                                                return Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                                                  decoration: BoxDecoration(
                                                    border: i > 0 ? const Border(top: BorderSide(color: Color(0xFFF1F5F9))) : null,
                                                  ),
                                                  child: Row(
                                                    children: [
                                                      SizedBox(
                                                        width: 34,
                                                        child: Checkbox(
                                                          visualDensity: VisualDensity.compact,
                                                          value: _checkedStaff.contains(s['id'].toString()),
                                                          onChanged: (v) => setState(() {
                                                            final sid = s['id'].toString();
                                                            if (v == true) {
                                                              _checkedStaff.add(sid);
                                                            } else {
                                                              _checkedStaff.remove(sid);
                                                            }
                                                          }),
                                                        ),
                                                      ),
                                                      Expanded(
                                                        flex: 4,
                                                        child: Row(
                                                          children: [
                                                            CircleAvatar(
                                                              radius: 17,
                                                              backgroundColor: onDuty ? const Color(0xFFDCFCE7) : const Color(0xFFFEE2E2),
                                                              child: Text(
                                                                _initials(name),
                                                                style: TextStyle(
                                                                  fontSize: 11.5,
                                                                  fontWeight: FontWeight.w800,
                                                                  color: onDuty ? const Color(0xFF166534) : const Color(0xFF991B1B),
                                                                ),
                                                              ),
                                                            ),
                                                            const SizedBox(width: 12),
                                                            Expanded(
                                                              child: Column(
                                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                                children: [
                                                                  Text(
                                                                    name,
                                                                    overflow: TextOverflow.ellipsis,
                                                                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
                                                                  ),
                                                                  if (code.isNotEmpty)
                                                                    Text(
                                                                      code,
                                                                      style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                                                                    ),
                                                                ],
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                      Expanded(
                                                        flex: 3,
                                                        child: Align(
                                                          alignment: Alignment.centerLeft,
                                                          child: Container(
                                                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                                            decoration: BoxDecoration(
                                                              color: const Color(0xFFEFF6FF),
                                                              borderRadius: BorderRadius.circular(14),
                                                              border: Border.all(color: const Color(0xFFBFDBFE)),
                                                            ),
                                                            child: Text(
                                                              roleLabel,
                                                              overflow: TextOverflow.ellipsis,
                                                              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF1D4ED8)),
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                      Expanded(
                                                        flex: 2,
                                                        child: Align(
                                                          alignment: Alignment.centerLeft,
                                                          child: Container(
                                                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                                            decoration: BoxDecoration(
                                                              color: onDuty ? const Color(0xFFECFDF5) : const Color(0xFFFEF2F2),
                                                              borderRadius: BorderRadius.circular(14),
                                                              border: Border.all(color: onDuty ? const Color(0xFFA7F3D0) : const Color(0xFFFECACA)),
                                                            ),
                                                            child: Text(
                                                              onDuty ? t('Zamu Hai', 'On Duty') : s['hasShift']==false ? t('Panga zamu','Assign shift') : t('Amezuiwa', 'Blocked'),
                                                              style: TextStyle(
                                                                fontSize: 11.5,
                                                                fontWeight: FontWeight.w700,
                                                                color: onDuty ? const Color(0xFF047857) : const Color(0xFFB91C1C),
                                                              ),
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                      Expanded(
                                                        flex: 2,
                                                        child: Align(
                                                          alignment: Alignment.centerRight,
                                                          child: Switch(
                                                            value: onDuty,
                                                            activeThumbColor: const Color(0xFF15803D),
                                                            onChanged: busy ? null : (val) => _toggleStaffDuty(s, val),
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                );
                                              }),
                                        ],
                                      ),
                                    );
                                  }),
                                  const SizedBox(height: 16),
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
                                        title: Text(shortOrder(line['orderNumber'])),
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
