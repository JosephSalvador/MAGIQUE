import 'package:flutter/material.dart';
import 'package:magique_core/magique_core.dart';
import 'package:magique_hardware/magique_hardware.dart';
import 'package:magique_hardware/services/bar_bill.dart';

class TerminalPrinterSetup extends StatefulWidget {
  final String venue;
  final BarWorkspaceSnapshot snapshot;
  final bool sw;
  const TerminalPrinterSetup({super.key, required this.venue, required this.snapshot, required this.sw});
  static Future<void> show(BuildContext context, String venue, BarWorkspaceSnapshot snapshot, bool sw) =>
      showDialog<void>(context: context, builder: (_) => TerminalPrinterSetup(venue: venue, snapshot: snapshot, sw: sw));
  @override
  State<TerminalPrinterSetup> createState() => _TerminalPrinterSetupState();
}

class _TerminalPrinterSetupState extends State<TerminalPrinterSetup> {
  final pin = TextEditingController();
  List<dynamic> printers = [];
  Map<String, String> routes = {};
  String? error;
  bool busy = true;
  String t(String sw, String en) => widget.sw ? sw : en;

  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    try {
      final config = await WorkstationHardwareStore.instance.load();
      final list = await BarBill.printers();
      if (!mounted) return;
      setState(() {
        printers = list;
        routes = Map.of(config.printRoutes);
        if (routes.isEmpty && config.receiptPrinterName.isNotEmpty) {
          final existing = list.where((p) => p.name == config.receiptPrinterName).firstOrNull;
          if (existing != null) {
            routes['customerBill'] = existing.url;
            routes['paymentReceipt'] = existing.url;
          }
        }
        busy = false;
      });
    } catch (e) {
      if (mounted) setState(() { busy = false; error = e.toString(); });
    }
  }
  @override
  void dispose() { pin.dispose(); super.dispose(); }

  Future<void> _save() async {
    if (pin.text.trim().isEmpty) {
      setState(() => error = t('Weka PIN ya meneja.', 'Enter manager PIN.'));
      return;
    }
    setState(() { busy = true; error = null; });
    final result = await ApiService.verifyTerminalPrinter(widget.venue, pin.text.trim(), null);
    if (!mounted) return;
    if (result['error'] != null) {
      setState(() { busy = false; error = (result['error'] ?? result['message'] ?? 'PIN verification failed').toString(); });
      return;
    }
    try {
      final store = WorkstationHardwareStore.instance;
      await store.save(store.config.value.copyWith(printRoutes: Map.of(routes), receiptPaperWidthMm: 80));
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() { busy = false; error = e.toString(); });
    }
  }

  Widget route(String key, String label) {
    final selected = routes[key];
    final available = printers.where((p) => p.isAvailable).toList();
    final valid = available.any((p) => p.url == selected);
    return Padding(padding: const EdgeInsets.only(bottom: 12), child: Row(children: [
      Expanded(child: DropdownButtonFormField<String>(
        key: ValueKey('$key:$valid'),
        value: valid ? selected : '',
        isExpanded: true,
        decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
        items: [
          DropdownMenuItem(value: '', child: Text(t('Hakuna printer', 'No printer'))),
          for (final p in available)
            DropdownMenuItem(value: p.url.toString(), child: Text(p.name.toString(), overflow: TextOverflow.ellipsis)),
        ],
        onChanged: busy ? null : (v) => setState(() {
          if (v == null || v.isEmpty) {
            routes.remove(key);
          } else {
            routes[key] = v;
          }
        }),
      )),
      IconButton(
        tooltip: 'Test Print',
        onPressed: !valid || busy ? null : () async {
          try {
            final printer = available.firstWhere((p) => p.url == selected);
            await BarBill.testPrinter(printer);
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: Text(t('Test imetumwa. Hakiki karatasi.', 'Test sent. Check the paper.'))));
            }
          } catch (_) {
            if (mounted) {
              setState(() => error = t('Test imeshindwa. Hakiki printer.', 'Test failed. Check printer.'));
            }
          }
        },
        icon: const Icon(Icons.print_outlined)),
    ]));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(t('Printer Setup · Terminal hii', 'Printer Setup · This terminal')),
    content: SizedBox(width: 470, child: SingleChildScrollView(child: Column(
      mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(t('Chagua printer iliyosakinishwa Windows kwa kila aina ya print. Mpangilio unatumika kwa wote kwenye terminal hii.',
            'Choose a Windows printer for each document type. Settings apply to everyone on this terminal.')),
        if (!busy && printers.isEmpty) ...[
          const SizedBox(height: 12),
          Text(t('Windows haijarudisha printer. Hakikisha printer ipo kwenye Settings → Printers & scanners.',
              'Windows returned no printers. Check Settings → Printers & scanners.')),
          TextButton.icon(onPressed: () { setState(() => busy = true); _load(); },
            icon: const Icon(Icons.refresh), label: Text(t('Tafuta tena', 'Refresh printers'))),
        ],
        const SizedBox(height: 16),
        route('customerBill', t('Bili ya mteja', 'Customer bill')),
        route('paymentReceipt', t('Risiti ya malipo', 'Payment receipt')),
        TextButton.icon(
          onPressed: busy || routes['customerBill'] == null ? null : () => setState(() {
            for (final station in widget.snapshot.stations) {
              routes['station:${station.id}'] = routes['customerBill']!;
            }
          }),
          icon: const Icon(Icons.copy_all),
          label: Text(t('Tumia printer ya bili kwa oda zote', 'Use bill printer for all order tickets'))),
        for (final station in widget.snapshot.stations)
          route('station:${station.id}', '${t('Oda ya', 'Order ticket')} · ${station.name}'),
        TextField(controller: pin, obscureText: true, decoration: const InputDecoration(labelText: 'Manager PIN')),
        if (error != null) Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
      ]))),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: Text(t('Funga', 'Close'))),
      FilledButton(onPressed: busy ? null : _save, child: Text(t('Hifadhi', 'Save'))),
    ]);
}
