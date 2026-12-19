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
  List<HardwareDeviceRecord> registered = [];
  String? receiptDeviceId;
  String? labelDeviceId;
  String? selected, station, error;
  int width = 80;
  bool busy = true;
  String t(String sw, String en) => widget.sw ? sw : en;
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    try {
      final config = await WorkstationHardwareStore.instance.load();
      final records = await ApiService.fetchHardwareDevices(businessUnitId: widget.venue);
      final list = await BarBill.printers();
      final bar = await BarBill.settings(widget.venue);
      if (!mounted) return;
      setState(() {
        registered = (records ?? []).map(HardwareDeviceRecord.fromJson).where((d) => d.isActive).toList();
        receiptDeviceId = config.receiptDeviceId;
        labelDeviceId = config.labelDeviceId;
        printers = list; width = config.receiptPaperWidthMm;
        selected = list.where((p) => p.name == config.receiptPrinterName).firstOrNull?.url;
        station = widget.snapshot.stations.any((s) => s.id == bar['station']) ? bar['station'] as String : null;
        busy = false;
      });
    } catch (e) {
      if (mounted) setState(() { busy = false; error = e.toString(); });
    }
  }
  @override
  void dispose() { pin.dispose(); super.dispose(); }
  Future<void> _save() async {
    final printer = printers.where((p) => p.url == selected).firstOrNull;
    if (printer == null || !printer.isAvailable || pin.text.trim().isEmpty) {
      setState(() => error = t('Chagua printer inayopatikana na uweke PIN.', 'Select an available printer and enter your PIN.'));
      return;
    }
    setState(() { busy = true; error = null; });
    final result = await ApiService.verifyTerminalPrinter(widget.venue, pin.text.trim(), station);
    if (!mounted) return;
    if (result['error'] != null) {
      setState(() { busy = false; error = result['error'].toString(); }); return;
    }
    try {
      final store = WorkstationHardwareStore.instance;
      await store.save(store.config.value.copyWith(receiptPrinterName: printer.name,
        receiptTarget: printer.url, receiptConnectionType: 'WindowsSpooler', receiptPaperWidthMm: width,
        receiptDeviceId: receiptDeviceId ?? '', labelDeviceId: labelDeviceId ?? '',
        boundBusinessUnitId: widget.venue));
      if (station != null) await BarBill.configure(widget.venue, station!, printer);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() { busy = false; error = e.toString(); });
    }
  }
  @override
  Widget build(BuildContext context) => AlertDialog(title: Text(t('Printer ya terminal', 'Terminal printer')),
    content: SizedBox(width: 420, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(t('Meneja aweke printer mara moja. Watumiaji wote wa terminal hii watatumia mpangilio huu.',
          'A manager configures this printer once for everyone using this terminal.')),
        DropdownButtonFormField<String>(value: selected, isExpanded: true, decoration: const InputDecoration(labelText: 'Printer'),
          items: printers.map((p) => DropdownMenuItem<String>(value: p.url.toString(), child: Text(p.name.toString()))).toList(),
          onChanged: busy ? null : (v) => setState(() => selected = v)),
        DropdownButtonFormField<int>(value: width, decoration: const InputDecoration(labelText: 'Paper'),
          items: [58, 80].map((w) => DropdownMenuItem(value: w, child: Text('$w mm'))).toList(),
          onChanged: (v) => setState(() => width = v!)),
        DropdownButtonFormField<String>(
          value: registered.any((d) => d.id == receiptDeviceId) ? receiptDeviceId : null,
          isExpanded: true,
          decoration: InputDecoration(labelText: t('Printer ya kampuni (risiti)', 'Registered receipt printer')),
          items: registered.where((d) => d.deviceType == 'ReceiptPrinter')
              .map((d) => DropdownMenuItem(value: d.id, child: Text('${d.deviceCode} · ${d.name}'))).toList(),
          onChanged: (v) => setState(() => receiptDeviceId = v)),
        DropdownButtonFormField<String>(
          value: registered.any((d) => d.id == labelDeviceId) ? labelDeviceId : null,
          isExpanded: true,
          decoration: InputDecoration(labelText: t('Printer ya kampuni (stika)', 'Registered label printer')),
          items: registered.where((d) => d.deviceType == 'LabelPrinter')
              .map((d) => DropdownMenuItem(value: d.id, child: Text('${d.deviceCode} · ${d.name}'))).toList(),
          onChanged: (v) => setState(() => labelDeviceId = v)),
        DropdownButtonFormField<String>(value: station, isExpanded: true,
          decoration: InputDecoration(labelText: t('Kaunta (hiari)', 'Counter (optional)')),
          items: widget.snapshot.stations.map((s) => DropdownMenuItem(value: s.id, child: Text(s.name))).toList(),
          onChanged: (v) => setState(() => station = v)),
        TextField(controller: pin, obscureText: true, decoration: const InputDecoration(labelText: 'Manager PIN')),
        if (error != null) Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
      ]))),
    actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(t('Funga', 'Close'))),
      FilledButton(onPressed: busy ? null : _save, child: Text(t('Hifadhi', 'Save')))]);
}
