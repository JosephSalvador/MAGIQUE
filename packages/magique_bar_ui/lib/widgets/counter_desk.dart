import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_hardware/services/bar_bill.dart';
import '../bar_ui_kit.dart';

class CounterDesk extends StatefulWidget {
  final BarWorkspaceSnapshot snapshot;
  final bool sw;
  final Future<void> Function() refresh;
  const CounterDesk(
      {super.key,
      required this.snapshot,
      required this.sw,
      required this.refresh});
  @override
  State<CounterDesk> createState() => CounterDeskState();
}

class CounterDeskState extends State<CounterDesk> {
  String? station, printer, error;
  String get venue => widget.snapshot.businessUnitId!;
  bool get sw => widget.sw;
  Timer? timer;
  bool busy = false;
  List<Map<String, dynamic>> pending = [];
  String? sounded;
  DateTime last = DateTime(2000);
  @override
  void initState() {
    super.initState();
    init();
    timer = Timer.periodic(const Duration(seconds: 3), (_) => poll());
  }

  @override
  void didUpdateWidget(CounterDesk oldWidget){
    super.didUpdateWidget(oldWidget);
    if(oldWidget.snapshot.businessUnitId!=widget.snapshot.businessUnitId){
      station=null;
      printer=null;
      pending=[];
      init();
    }
  }

  Future<void> init() async {
    final cfg = await BarBill.settings(venue);
    if (!mounted) return;
    final stations = widget.snapshot.stations;
    setState(() {
      station = stations.any((s) => s.id == cfg['station'])
          ? cfg['station']
          : stations.length == 1
              ? stations.first.id
              : null;
      printer = cfg['name'];
    });
    poll();
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<Map<String, dynamic>> call(String action,
          [Map<String, dynamic> body = const {}]) =>
      ApiService.barControls(venue,
          action: 'till/$action', body: {'stationId': station, ...body});
  void message(String text) {
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> poll() async {
    if (!mounted || busy || station == null) return;
    final id = station!;
    busy = true;
    try {
      final res = await call('queue');
      if (!mounted || id != station) return;
      if (res['error'] != null) {
        setState(() {
          error = res['error'];
          pending = [];
        });
        return;
      }
      final rows = (res['pending'] as List).cast<Map<String, dynamic>>();
      final first = rows.where((r) => r['prepPhase'] == null).firstOrNull;
      if (first != null &&
          (sounded != first['id'] ||
              DateTime.now().difference(last).inSeconds >= 12)) {
        SystemSound.play(SystemSoundType.alert);
        last = DateTime.now();
        sounded = first['id'];
      }
      setState(() {
        pending = rows;
        error = null;
      });
      if (res['print'] == true && BarBill.windows && printer != null)
        await BarBill.dispatch(venue, id);
    } catch (e) {
      if (mounted)
        setState(() => error = sw
            ? 'Kagua printa na historia ya bili'
            : 'Check printer and bill history');
    } finally {
      busy = false;
    }
  }

  Future<void> setup() async {
    final chosen = await showDialog<BarStationModel>(
        context: context,
        builder: (c) => SimpleDialog(
                title: Text(sw ? 'Chagua kaunta' : 'Choose counter'),
                children: [
                  for (final s in widget.snapshot.stations)
                    SimpleDialogOption(
                        onPressed: () => Navigator.pop(c, s),
                        child: Text(s.name))
                ]));
    if (chosen == null || !mounted) return;
    final devices = BarBill.windows ? await BarBill.printers() : null;
    if (!mounted) return;
    final index = devices == null
        ? -1
        : await showDialog<int>(
            context: context,
            builder: (c) =>
                SimpleDialog(title: const Text('Printer · 80 mm'), children: [
                  if(devices.isEmpty) Padding(padding:const EdgeInsets.all(16),child:Text(sw?'Ongeza printa kwenye Windows kisha ujaribu tena.':'Add a printer in Windows and try again.')),
                  for (int i = 0; i < devices.length; i++)
                    SimpleDialogOption(
                        onPressed: () => Navigator.pop(c, i),
                        child: Row(children:[Icon(printer==devices[i].name?Icons.check_circle:Icons.print_outlined),const SizedBox(width:10),Expanded(child:Text(devices[i].name+(devices[i].isAvailable?'':' (offline)')))])),
                  SimpleDialogOption(
                      onPressed: () => Navigator.pop(c, -1),
                      child: Text(sw ? 'Bila printa' : 'No printing'))
                ]));
    if (index == null || !mounted) return;
    final pin =
        await BarClassic.promptPin(context, title: chosen.name, isSwahili: sw);
    if (pin == null || !mounted) return;
    final result = await call('bind', {'stationId': chosen.id, 'pin': pin});
    if (!mounted) return;
    if (result['error'] != null) {
      message(result['error']);
      return;
    }
    await BarBill.configure(
        venue, chosen.id, index < 0 ? null : devices![index]);
    if (mounted)
      setState(() {
        pending = [];
        error = null;
      });
    await init();
  }

  Future<void> history() async {
    final res = await call('history');
    if (!mounted) return;
    if (res['error'] != null) {
      message(res['error']);
      return;
    }
    final ticket = await showDialog<String>(
        context: context,
        builder: (c) => SimpleDialog(
                title: Text(sw ? 'Bili · Nakala' : 'Bills · Reprint'),
                children: [
                  for (final row in res['history'])
                    ListTile(
                        title: Text("${row['number']} · ${row['table']}"),
                        subtitle: Text(
                            "${row['issuedAt'].toString().substring(0, 16)} UTC · ${row['claimed'] ? '?' : row['printedCount']}"),
                        trailing: const Icon(Icons.print),
                        onTap: () => Navigator.pop(c, row['id']))
                ]));
    if (ticket == null || !mounted) return;
    String reason = '';
    final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
                title: Text(sw ? 'Sababu ya nakala' : 'Reason for copy'),
                content: TextField(
                    maxLength: 150, onChanged: (v) => reason = v.trim()),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(c, true),
                      child: const Text('PIN'))
                ]));
    if (ok != true || reason.isEmpty || !mounted) return;
    final pin = await BarClassic.promptPin(context,
        title: 'COPY', subtitle: reason, isSwahili: sw);
    if (pin == null || !mounted) return;
    try {
      await BarBill.dispatch(venue, station!,
          copy: {'ticketId': ticket, 'reason': reason, 'pin': pin});
    } catch (e) {
      message(e.toString());
    }
  }

  Future<void> advance(Map<String, dynamic> r) async {
    final result = await call(
        r['prepPhase'] == null ? 'accept' : 'ready', {'ticketId': r['id']});
    if (!mounted) return;
    if (result['error'] != null) message(result['error']);
    await poll();
    await widget.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.snapshot.stations
        .where((s) => s.id == station)
        .firstOrNull
        ?.name;
    final next = pending.where((r) => r['prepPhase'] == null).firstOrNull ??
        pending.where((r) => r['prepPhase'] == 'Preparing').firstOrNull;
    final fresh = next?['prepPhase'] == null;
    return Material(
        color: Colors.white,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Expanded(
                child: TextButton.icon(
                    onPressed: setup,
                    icon: const Icon(Icons.settings_input_component),
                    label: Text(
                        name == null
                            ? (sw ? 'Chagua kaunta' : 'Choose counter')
                            : '$name · ${printer ?? (BarBill.windows ? "80 mm ?" : "POS")}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis))),
            if (error != null)
              IconButton(
                  onPressed: () => message(error!),
                  icon: const Icon(Icons.warning_amber, color: Colors.red)),
            if (BarBill.windows && printer != null && station != null)
              IconButton(onPressed: history, icon: const Icon(Icons.print)),
          ]),
          AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: next == null
                  ? const SizedBox.shrink()
                  : Container(
                      key: ValueKey("${next['id']}-$fresh"),
                      color: next['extra'] == true
                          ? Colors.deepPurple
                          : fresh
                              ? Colors.blue.shade800
                              : Colors.orange.shade900,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      child: Row(children: [
                        const Icon(Icons.notifications_active,
                            color: Colors.white),
                        const SizedBox(width: 8),
                        Expanded(
                            child: InkWell(
                                onTap: () => showDialog<void>(
                                    context: context,
                                    builder: (c) => AlertDialog(
                                            scrollable: true,
                                            title: Text(next['number']),
                                            content: Text([
                                              for (final i in next['items'])
                                                "${i['quantity']} × ${i['itemName']}"
                                            ].join('\n')),
                                            actions: [
                                              TextButton(
                                                  onPressed: () =>
                                                      Navigator.pop(c),
                                                  child: const Text('OK'))
                                            ])),
                                child: Text(
                                    "${next['extra'] ? (sw ? 'NYONGEZA' : 'ADD') : ''} ${shortOrder(next['number'])} · ${next['table']} · ${next['waiter']}\n${[
                                      for (final i in next['items'])
                                        "${i['quantity']}× ${i['itemName']}"
                                    ].join(', ')}",
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold)))),
                        TextButton(
                            style: TextButton.styleFrom(
                                foregroundColor: Colors.white),
                            onPressed: () => advance(next),
                            child: Text(fresh
                                ? (sw ? 'POKEA' : 'ACCEPT')
                                : (sw ? 'TAYARI' : 'READY')))
                      ])))
        ]));
  }
}
