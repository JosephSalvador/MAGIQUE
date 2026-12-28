import 'package:flutter/material.dart';
import 'package:magique_core/magique_core.dart';
import 'package:magique_hardware/magique_hardware.dart';
import '../../bar_ui_kit.dart';

/// Receive Stock / GRN screen matching reference screenshots 25-29.png.
class StoreReceiveGrnScreen extends StatefulWidget {
  final BarWorkspaceSnapshot snapshot;
  final bool isSwahili;
  final String actorName;
  final Future<void> Function() onRefresh;

  const StoreReceiveGrnScreen({
    super.key,
    required this.snapshot,
    required this.isSwahili,
    required this.actorName,
    required this.onRefresh,
  });

  @override
  State<StoreReceiveGrnScreen> createState() => _StoreReceiveGrnScreenState();
}

class _GrnDraftLine {
  final BarCatalogItem product;
  double qty;
  double pack;
  double rate;
  double taxPct = 0;
  _GrnDraftLine({required this.product, required this.qty, this.pack = 1, required this.rate});
  double get pieces => qty * pack;
  double get amount => qty * rate;
  double get taxAmount => amount * taxPct / 100;
}

class _StoreReceiveGrnScreenState extends State<StoreReceiveGrnScreen> {
  final _vendorCtrl = TextEditingController(text: 'Anonymous');
  final _invoiceCtrl = TextEditingController();
  final _refCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  final _searchCtrl = TextEditingController();
  final _qtyCtrl = TextEditingController(text: '1');
  final _packCtrl = TextEditingController(text: '1');
  final _costCtrl = TextEditingController();
  bool _autoRef = true;
  bool _billed = true;
  String _receivingLocation = 'MAIN STORE';
  DateTime _deliveryDate = DateTime.now();
  BarCatalogItem? _pickedProduct;
  final List<_GrnDraftLine> _lines = [];
  bool _busy = false;
  String? _statusMsg;

  List<BarCatalogItem> get _products =>
      widget.snapshot.products.where((p) => isValidPosProductName(p.name)).toList();

  void _addLine() {
    final p = _pickedProduct;
    final qty = double.tryParse(_qtyCtrl.text.trim()) ?? 0;
    final pack = double.tryParse(_packCtrl.text.trim()) ?? 1;
    final rate = double.tryParse(_costCtrl.text.trim().replaceAll(',', '')) ?? p?.costPriceTzs ?? 0;
    if (p == null || qty <= 0) return;
    setState(() {
      _lines.add(_GrnDraftLine(product: p, qty: qty, pack: pack > 0 ? pack : 1, rate: rate));
      _pickedProduct = null;
      _searchCtrl.clear();
      _qtyCtrl.text = '1';
      _costCtrl.clear();
    });
  }

  Future<void> _submit({required bool postImmediately}) async {
    if (_lines.isEmpty) return;
    final gross = _lines.fold<double>(0, (s, l) => s + l.amount);
    final tax = _lines.fold<double>(0, (s, l) => s + l.taxAmount);
    final total = gross + tax;
    final refNo = _autoRef || _refCtrl.text.trim().isEmpty
        ? 'GRN-${DateTime.now().millisecondsSinceEpoch}'
        : _refCtrl.text.trim();

    if (postImmediately) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('SUMMARY'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Reference #: $refNo', style: const TextStyle(fontWeight: FontWeight.w800)),
            Text('Vendor: ${_vendorCtrl.text.trim()}'),
            Text('To Store: $_receivingLocation'),
            const Divider(),
            Text('QTY: ${_lines.length} items'),
            Text('GROSS: ${BarClassic.tzs(gross)}/='),
            Text('TAX: ${BarClassic.tzs(tax)}/='),
            Text('TOTAL: ${BarClassic.tzs(total)}/=', style: const TextStyle(fontWeight: FontWeight.w900)),
            const Divider(),
            const Text("Press 'OK to proceed'"),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('CANCEL')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('OK')),
          ],
        ),
      );
      if (confirmed != true) return;
    }

    setState(() { _busy = true; _statusMsg = null; });
    final res = await BarV2Api.saveOrPostGrn(widget.snapshot.businessUnitId ?? '', {
      'supplierName': _vendorCtrl.text.trim(),
      'supplierInvoiceRef': _invoiceCtrl.text.trim(),
      'referenceNumber': refNo,
      'deliveryDateUtc': _deliveryDate.toUtc().toIso8601String(),
      'receivingLocationName': _receivingLocation,
      'note': _noteCtrl.text.trim(),
      'postImmediately': postImmediately,
      'clientRequestId': 'grn-$refNo',
      'lines': [
        for (final l in _lines)
          {
            'barProductId': l.product.id,
            'quantity': l.qty,
            'unitCostTzs': l.rate,
            'taxPercent': l.taxPct,
            'packSize': l.pack,
            'unitName': l.product.unitType,
          },
      ],
    });
    if (!mounted) return;
    setState(() => _busy = false);
    if (res['error'] != null) {
      setState(() => _statusMsg = res['error'].toString());
      return;
    }
    if (postImmediately) {
      final pdfBytes = await StoreDocumentsPdf.buildGrnA4Pdf(
        venueName: widget.snapshot.businessUnitId ?? 'MAGIQUE',
        grnNumber: refNo,
        locationName: _receivingLocation,
        vendorName: _vendorCtrl.text.trim(),
        dateStr: _deliveryDate.toIso8601String().substring(0, 10),
        invoiceNo: _invoiceCtrl.text.trim(),
        lines: [
          for (final l in _lines)
            {
              'product': l.product.name,
              'unit': l.product.unitType,
              'qty': l.qty,
              'pack': l.pack,
              'pieces': l.pieces,
              'rate': l.rate,
              'amount': l.amount,
            },
        ],
        preparedBy: widget.actorName,
        checkedBy: widget.actorName,
      );
      await BarBill.printDocument('grn', pdfBytes, refNo);
    }
    setState(() {
      _lines.clear();
      _statusMsg = postImmediately ? 'GRN Posted ($refNo)' : 'GRN Draft Saved ($refNo)';
    });
    await widget.onRefresh();
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;
    final gross = _lines.fold<double>(0, (s, l) => s + l.amount);
    final tax = _lines.fold<double>(0, (s, l) => s + l.taxAmount);
    final payable = gross + tax;

    return Column(
      children: [
        // Toolbar
        Container(
          color: const Color(0xFFE5E7EB),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(children: [
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1D4F7A), foregroundColor: Colors.white),
              onPressed: _busy ? null : () => _submit(postImmediately: true),
              icon: const Icon(Icons.inventory_rounded, size: 18),
              label: const Text('Receive Items [F9]', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _submit(postImmediately: false),
              icon: const Icon(Icons.save_outlined, size: 18),
              label: Text(sw ? 'Hifadhi Draft' : 'Save Draft'),
            ),
            const Spacer(),
            if (_statusMsg != null) Text(_statusMsg!, style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF065F46))),
          ]),
        ),
        // Header form (matching 25.png)
        Container(
          color: const Color(0xFFEFF6FF),
          padding: const EdgeInsets.all(10),
          child: Column(children: [
            Row(children: [
              Expanded(flex: 2, child: TextField(controller: _vendorCtrl, decoration: const InputDecoration(labelText: 'Vendor', filled: true, fillColor: Colors.white, border: OutlineInputBorder(), isDense: true))),
              const SizedBox(width: 8),
              Checkbox(value: _billed, onChanged: (v) => setState(() => _billed = v ?? true)),
              const Text('Billed'),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _receivingLocation,
                  decoration: const InputDecoration(labelText: 'Receiving Location', filled: true, fillColor: Colors.white, border: OutlineInputBorder(), isDense: true),
                  items: [
                    const DropdownMenuItem(value: 'MAIN STORE', child: Text('MAIN STORE')),
                    for (final s in widget.snapshot.stations) DropdownMenuItem(value: s.name, child: Text(s.name)),
                  ],
                  onChanged: (v) => setState(() => _receivingLocation = v ?? 'MAIN STORE'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(child: TextField(controller: _invoiceCtrl, decoration: const InputDecoration(labelText: 'Invoice No', filled: true, fillColor: Colors.white, border: OutlineInputBorder(), isDense: true))),
              const SizedBox(width: 8),
              Checkbox(value: _autoRef, onChanged: (v) => setState(() => _autoRef = v ?? true)),
              const Text('Auto'),
              SizedBox(width: 110, child: TextField(controller: _refCtrl, enabled: !_autoRef, decoration: const InputDecoration(labelText: 'Ref No', filled: true, fillColor: Colors.white, border: OutlineInputBorder(), isDense: true))),
            ]),
            const SizedBox(height: 8),
            TextField(controller: _noteCtrl, decoration: const InputDecoration(labelText: 'Additional Note', filled: true, fillColor: Colors.white, border: OutlineInputBorder(), isDense: true)),
          ]),
        ),
        // Product add bar (matching 26.png)
        Container(
          color: const Color(0xFFC7D2FE),
          padding: const EdgeInsets.all(8),
          child: Row(children: [
            Expanded(
              flex: 3,
              child: Autocomplete<BarCatalogItem>(
                displayStringForOption: (p) => '[${p.code}] ${p.name}',
                optionsBuilder: (val) {
                  final q = val.text.trim().toLowerCase();
                  if (q.isEmpty) return _products.take(20);
                  return _products.where((p) => p.name.toLowerCase().contains(q) || p.code.toLowerCase().contains(q)).take(25);
                },
                onSelected: (p) {
                  setState(() {
                    _pickedProduct = p;
                    _costCtrl.text = p.costPriceTzs > 0 ? p.costPriceTzs.toStringAsFixed(0) : '';
                  });
                },
                fieldViewBuilder: (ctx, ctrl, focus, onSubmit) => TextField(
                  controller: ctrl,
                  focusNode: focus,
                  decoration: const InputDecoration(
                    labelText: 'Product Search / Barcode',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            SizedBox(width: 75, child: TextField(controller: _qtyCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Qty', filled: true, fillColor: Colors.white, border: OutlineInputBorder(), isDense: true))),
            const SizedBox(width: 6),
            SizedBox(width: 75, child: TextField(controller: _packCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Pack', filled: true, fillColor: Colors.white, border: OutlineInputBorder(), isDense: true))),
            const SizedBox(width: 6),
            SizedBox(width: 105, child: TextField(controller: _costCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Cost Rate', filled: true, fillColor: Colors.white, border: OutlineInputBorder(), isDense: true))),
            const SizedBox(width: 6),
            ElevatedButton.icon(onPressed: _addLine, icon: const Icon(Icons.add), label: const Text('Add')),
          ]),
        ),
        // Lines table
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.vertical,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowHeight: 34,
                dataRowMinHeight: 32,
                columns: const [
                  DataColumn(label: Text('PRODUCT')),
                  DataColumn(label: Text('UNIT')),
                  DataColumn(label: Text('QTY'), numeric: true),
                  DataColumn(label: Text('RATE'), numeric: true),
                  DataColumn(label: Text('AMOUNT'), numeric: true),
                  DataColumn(label: Text('TAX (%)'), numeric: true),
                  DataColumn(label: Text('TAX AMT'), numeric: true),
                  DataColumn(label: Text('PACK'), numeric: true),
                  DataColumn(label: Text('Pc(s)'), numeric: true),
                  DataColumn(label: Text('')),
                ],
                rows: [
                  for (var i = 0; i < _lines.length; i++)
                    DataRow(cells: [
                      DataCell(Text(_lines[i].product.name, style: const TextStyle(fontWeight: FontWeight.w700))),
                      DataCell(Text(_lines[i].product.unitType)),
                      DataCell(Text('${_lines[i].qty}')),
                      DataCell(Text(BarClassic.tzs(_lines[i].rate))),
                      DataCell(Text(BarClassic.tzs(_lines[i].amount))),
                      DataCell(Text(_lines[i].taxPct.toStringAsFixed(2))),
                      DataCell(Text(BarClassic.tzs(_lines[i].taxAmount))),
                      DataCell(Text('${_lines[i].pack}')),
                      DataCell(Text('${_lines[i].pieces}')),
                      DataCell(IconButton(icon: const Icon(Icons.delete_outline, color: Colors.red, size: 18), onPressed: () => setState(() => _lines.removeAt(i)))),
                    ]),
                ],
              ),
            ),
          ),
        ),
        // Footer totals (matching 27.png)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          color: const Color(0xFFC7D2FE),
          child: Text(
            '${_lines.length} items  |  GROSS : ${BarClassic.tzs(gross)}/=  |  TAX : ${BarClassic.tzs(tax)}/=  |  PAYABLE : ${BarClassic.tzs(payable)}/=',
            textAlign: TextAlign.right,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
          ),
        ),
      ],
    );
  }
}
