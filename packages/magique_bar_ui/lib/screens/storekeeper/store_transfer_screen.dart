import 'package:flutter/material.dart';
import 'package:magique_core/magique_core.dart';
import 'package:magique_hardware/magique_hardware.dart';
import '../../bar_ui_kit.dart';

/// Inter-Store Transfer screen matching reference screenshots 30-33.png.
class StoreTransferScreen extends StatefulWidget {
  final BarWorkspaceSnapshot snapshot;
  final bool isSwahili;
  final String actorName;
  final Future<void> Function() onRefresh;

  const StoreTransferScreen({
    super.key,
    required this.snapshot,
    required this.isSwahili,
    required this.actorName,
    required this.onRefresh,
  });

  @override
  State<StoreTransferScreen> createState() => _StoreTransferScreenState();
}

class _TrfLine {
  final BarCatalogItem product;
  int ordered;
  int issued;
  _TrfLine({required this.product, required this.ordered, required this.issued});
  double get cost => product.costPriceTzs;
  double get reqVal => ordered * cost;
  double get issVal => issued * cost;
}

class _StoreTransferScreenState extends State<StoreTransferScreen> {
  final _noteCtrl = TextEditingController();
  final _qtyCtrl = TextEditingController(text: '1');
  String _fromLocation = 'MAIN STORE';
  String? _toStationId;
  BarCatalogItem? _picked;
  final List<_TrfLine> _lines = [];
  bool _busy = false;
  String? _msg;

  List<BarCatalogItem> get _products =>
      widget.snapshot.products.where((p) => isValidPosProductName(p.name)).toList();

  @override
  void initState() {
    super.initState();
    _toStationId = widget.snapshot.stations.firstOrNull?.id;
  }

  void _addLine() {
    final p = _picked;
    final qty = int.tryParse(_qtyCtrl.text.trim()) ?? 0;
    if (p == null || qty <= 0) return;
    setState(() {
      _lines.add(_TrfLine(product: p, ordered: qty, issued: qty));
      _picked = null;
      _qtyCtrl.text = '1';
    });
  }

  Future<void> _submit({required bool dispatch}) async {
    final stn = widget.snapshot.stations.where((s) => s.id == _toStationId).firstOrNull;
    if (stn == null || _lines.isEmpty) return;
    if (_fromLocation.toLowerCase() == stn.name.toLowerCase()) {
      setState(() => _msg = 'Source and destination must be different.');
      return;
    }
    setState(() { _busy = true; _msg = null; });
    final refNo = 'TRF-${DateTime.now().millisecondsSinceEpoch}';
    final res = await BarV2Api.createStoreTransfer(widget.snapshot.businessUnitId ?? '', {
      'destinationStationId': stn.id,
      'sourceLocationName': _fromLocation,
      'destinationLocationName': stn.name,
      'referenceNumber': refNo,
      'note': _noteCtrl.text.trim(),
      'dispatchImmediately': dispatch,
      'clientRequestId': 'trf-$refNo',
      'lines': [
        for (final l in _lines) {'barProductId': l.product.id, 'orderedUnits': l.ordered, 'issuedUnits': l.issued},
      ],
    });
    if (!mounted) return;
    setState(() => _busy = false);
    if (res['error'] != null) { setState(() => _msg = res['error'].toString()); return; }

    if (dispatch) {
      final bytes = await StoreDocumentsPdf.buildTransferNoteA4Pdf(
        venueName: widget.snapshot.businessUnitId ?? 'MAGIQUE',
        refNumber: refNo,
        fromLocation: _fromLocation,
        toLocation: stn.name,
        dateStr: DateTime.now().toIso8601String().substring(0, 16).replaceFirst('T', ' '),
        reportBy: widget.actorName,
        lines: [
          for (final l in _lines)
            {
              'product': l.product.name,
              'unit': l.product.unitType,
              'ordered': l.ordered,
              'issued': l.issued,
              'reqValue': l.reqVal,
              'issuedValue': l.issVal,
            },
        ],
      );
      await BarBill.printDocument('stockTransfer', bytes, refNo);
    }
    setState(() {
      _lines.clear();
      _msg = dispatch ? 'Dispatched ($refNo)' : 'Saved Draft ($refNo)';
    });
    await widget.onRefresh();
  }

  @override
  Widget build(BuildContext context) {
    final reqTotal = _lines.fold<double>(0, (s, l) => s + l.reqVal);
    final issTotal = _lines.fold<double>(0, (s, l) => s + l.issVal);
    return Column(
      children: [
        Container(
          color: const Color(0xFF9A3412),
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
          child: Row(children: [
            const Text('INTER-STORE TRANSFER', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 15)),
            const Spacer(),
            ElevatedButton.icon(onPressed: _busy ? null : () => _submit(dispatch: true), icon: const Icon(Icons.send, size: 16), label: const Text('Transfer Stock [F9]')),
            const SizedBox(width: 8),
            OutlinedButton(style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white70)), onPressed: _busy ? null : () => _submit(dispatch: false), child: const Text('Save Draft')),
          ]),
        ),
        Container(
          color: const Color(0xFFFEF9C3),
          padding: const EdgeInsets.all(10),
          child: Column(children: [
            Row(children: [
              Expanded(child: DropdownButtonFormField<String>(
                initialValue: _fromLocation,
                decoration: const InputDecoration(labelText: 'FROM', filled: true, fillColor: Colors.white, border: OutlineInputBorder(), isDense: true),
                items: const [DropdownMenuItem(value: 'MAIN STORE', child: Text('MAIN STORE'))],
                onChanged: (v) => setState(() => _fromLocation = v ?? 'MAIN STORE'),
              )),
              const SizedBox(width: 10),
              Expanded(child: DropdownButtonFormField<String>(
                initialValue: widget.snapshot.stations.any((s) => s.id == _toStationId) ? _toStationId : null,
                decoration: const InputDecoration(labelText: 'TO', filled: true, fillColor: Colors.white, border: OutlineInputBorder(), isDense: true),
                items: [for (final s in widget.snapshot.stations) DropdownMenuItem(value: s.id, child: Text(s.name))],
                onChanged: (v) => setState(() => _toStationId = v),
              )),
            ]),
            const SizedBox(height: 8),
            TextField(controller: _noteCtrl, decoration: const InputDecoration(labelText: 'Note', filled: true, fillColor: Color(0xFFFFEDD5), border: OutlineInputBorder(), isDense: true)),
            if (_msg != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_msg!, style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF9A3412)))),
          ]),
        ),
        Container(
          color: const Color(0xFFFDE68A),
          padding: const EdgeInsets.all(8),
          child: Row(children: [
            Expanded(
              flex: 3,
              child: Autocomplete<BarCatalogItem>(
                displayStringForOption: (p) => '${p.name} (Avail: ${p.mainStoreUnits})',
                optionsBuilder: (val) {
                  final q = val.text.trim().toLowerCase();
                  return _products.where((p) => q.isEmpty || p.name.toLowerCase().contains(q)).take(25);
                },
                onSelected: (p) => setState(() => _picked = p),
                fieldViewBuilder: (ctx, ctrl, focus, _) => TextField(
                  controller: ctrl, focusNode: focus,
                  decoration: const InputDecoration(labelText: 'Add Item', filled: true, fillColor: Colors.white, border: OutlineInputBorder(), isDense: true),
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(width: 90, child: TextField(controller: _qtyCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Qty', filled: true, fillColor: Colors.white, border: OutlineInputBorder(), isDense: true))),
            const SizedBox(width: 8),
            ElevatedButton.icon(onPressed: _addLine, icon: const Icon(Icons.add), label: const Text('Add')),
          ]),
        ),
        Expanded(
          child: SingleChildScrollView(
            child: DataTable(
              headingRowHeight: 34,
              dataRowMinHeight: 32,
              columns: const [
                DataColumn(label: Text('Product name')),
                DataColumn(label: Text('Unit')),
                DataColumn(label: Text('Available'), numeric: true),
                DataColumn(label: Text('Ordered'), numeric: true),
                DataColumn(label: Text('Issued'), numeric: true),
                DataColumn(label: Text('Req Value'), numeric: true),
                DataColumn(label: Text('Issued Value'), numeric: true),
                DataColumn(label: Text('')),
              ],
              rows: [
                for (var i = 0; i < _lines.length; i++)
                  DataRow(cells: [
                    DataCell(Text(_lines[i].product.name, style: const TextStyle(fontWeight: FontWeight.w700))),
                    DataCell(Text(_lines[i].product.unitType)),
                    DataCell(Text('${_lines[i].product.mainStoreUnits}')),
                    DataCell(Text('${_lines[i].ordered}')),
                    DataCell(Text('${_lines[i].issued}')),
                    DataCell(Text(BarClassic.tzs(_lines[i].reqVal))),
                    DataCell(Text(BarClassic.tzs(_lines[i].issVal))),
                    DataCell(IconButton(icon: const Icon(Icons.delete_outline, color: Colors.red, size: 18), onPressed: () => setState(() => _lines.removeAt(i)))),
                  ]),
              ],
            ),
          ),
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(10),
          color: const Color(0xFFFED7AA),
          child: Text(
            '${_lines.length} ITEMS  |  REQUESTED VALUE : ${BarClassic.tzs(reqTotal)}/=  |  ISSUED VALUE : ${BarClassic.tzs(issTotal)}/=',
            textAlign: TextAlign.right,
            style: const TextStyle(fontWeight: FontWeight.w900),
          ),
        ),
      ],
    );
  }
}
