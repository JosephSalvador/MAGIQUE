import 'package:flutter/material.dart';
import 'package:magique_core/magique_core.dart';
import '../../bar_ui_kit.dart';

/// 17-column Stock Sheet screen matching reference screenshots 34-37.png.
/// Columns: Product | Unit | Opening | Purchases | Received | Issued | Preparation | Total | Sales |
///          Recipe | Breakages | System | Closing | Variance | Remarks | Stock Sales | POS Sales.
/// Toolbar: Save, Load Sheet, Export, Purchase, Transfer, Breakages, Preparation, Swap Sales, Finish, Refresh.
class StoreStockSheetScreen extends StatefulWidget {
  final BarWorkspaceSnapshot snapshot;
  final bool isSwahili;
  final VoidCallback onJumpPurchase;
  final VoidCallback onJumpTransfer;

  const StoreStockSheetScreen({
    super.key,
    required this.snapshot,
    required this.isSwahili,
    required this.onJumpPurchase,
    required this.onJumpTransfer,
  });

  @override
  State<StoreStockSheetScreen> createState() => _StoreStockSheetScreenState();
}

class _StoreStockSheetScreenState extends State<StoreStockSheetScreen> {
  final _searchCtrl = TextEditingController();
  String? _stationId;
  String? _sheetId;
  String _status = 'Draft';
  List<StockSheetLineModel> _lines = [];
  bool _loading = true;
  String? _msg;

  @override
  void initState() {
    super.initState();
    _stationId = widget.snapshot.stations.firstOrNull?.id;
    _loadSheet();
  }

  Future<void> _loadSheet() async {
    setState(() { _loading = true; _msg = null; });
    final res = await BarV2Api.loadStockSheet(widget.snapshot.businessUnitId ?? '', stationId: _stationId);
    if (!mounted) return;
    if (res['error'] != null) {
      setState(() { _loading = false; _msg = res['error'].toString(); });
      return;
    }
    final lines = ((res['lines'] as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(StockSheetLineModel.fromJson)
        .toList();
    setState(() {
      _loading = false;
      _sheetId = res['id']?.toString() != '00000000-0000-0000-0000-000000000000' ? res['id']?.toString() : null;
      _status = (res['status'] ?? 'Draft').toString();
      _lines = lines;
    });
  }

  Future<void> _saveSheet() async {
    final res = await BarV2Api.saveStockSheet(widget.snapshot.businessUnitId ?? '', {
      if (_sheetId != null) 'sheetId': _sheetId,
      if (_stationId != null) 'barStationId': _stationId,
      'lines': [for (final l in _lines) l.toSaveJson()],
    });
    if (!mounted) return;
    if (res['error'] != null) { setState(() => _msg = res['error'].toString()); return; }
    setState(() {
      _sheetId = res['id']?.toString();
      _msg = widget.isSwahili ? 'Stock sheet imehifadhiwa.' : 'Stock sheet saved.';
    });
  }

  Future<void> _finishSheet() async {
    // Check variance explanations (screenshot 37.png)
    final unexplained = _lines.where((l) => l.variance != 0 && l.remarks.trim().isEmpty).toList();
    if (unexplained.isNotEmpty) {
      final first = unexplained.first;
      final added = await _promptVarianceRemark(first);
      if (added) await _finishSheet();
      return;
    }
    if (_sheetId == null) await _saveSheet();
    if (_sheetId == null) return;
    final res = await BarV2Api.finishStockSheet(_sheetId!);
    if (!mounted) return;
    if (res['error'] != null) { setState(() => _msg = res['error'].toString()); return; }
    setState(() {
      _status = 'Finished';
      _msg = widget.isSwahili ? 'Stock sheet imekamilishwa (snapshot imefungwa).' : 'Stock sheet finished & locked.';
    });
  }

  Future<bool> _promptVarianceRemark(StockSheetLineModel line) async {
    final ctrl = TextEditingController(text: line.remarks);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Variance'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(line.productName, style: const TextStyle(fontWeight: FontWeight.w800)),
          Text('VARIANCE = ${line.variance}', style: const TextStyle(color: Colors.red, fontWeight: FontWeight.w900)),
          const Text('Please explain!'),
          const SizedBox(height: 8),
          TextField(controller: ctrl, decoration: const InputDecoration(labelText: 'Remark', border: OutlineInputBorder())),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('CANCEL')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('ADD REMARK')),
        ],
      ),
    );
    if (ok == true && ctrl.text.trim().isNotEmpty) {
      setState(() => line.remarks = ctrl.text.trim());
      return true;
    }
    return false;
  }

  Future<void> _openSpoilageDialog() async {
    BarCatalogItem? prod = widget.snapshot.products.firstOrNull;
    final qtyCtrl = TextEditingController(text: '1');
    final reasonCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('SPOILAGES'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButtonFormField<String>(
              initialValue: prod?.id,
              decoration: const InputDecoration(labelText: 'Product', border: OutlineInputBorder(), isDense: true),
              items: [for (final p in widget.snapshot.products.where((x) => isValidPosProductName(x.name))) DropdownMenuItem(value: p.id, child: Text(p.name))],
              onChanged: (v) => setD(() => prod = widget.snapshot.products.where((x) => x.id == v).firstOrNull),
            ),
            const SizedBox(height: 8),
            TextField(controller: qtyCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Qty', border: OutlineInputBorder(), isDense: true)),
            const SizedBox(height: 8),
            TextField(controller: reasonCtrl, decoration: const InputDecoration(labelText: 'Reason', border: OutlineInputBorder(), isDense: true)),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Record Spoilages')),
          ],
        ),
      ),
    );
    if (ok != true || prod == null) return;
    final res = await BarV2Api.recordSpoilage(widget.snapshot.businessUnitId ?? '', {
      if (_stationId != null) 'barStationId': _stationId,
      'barProductId': prod!.id,
      'quantity': int.tryParse(qtyCtrl.text.trim()) ?? 1,
      'reason': reasonCtrl.text.trim(),
    });
    if (mounted) setState(() => _msg = res['error']?.toString() ?? 'Spoilage recorded.');
    await _loadSheet();
  }

  Future<void> _openSwapSalesDialog() async {
    final valid = widget.snapshot.products.where((x) => isValidPosProductName(x.name)).toList();
    String? origId = valid.firstOrNull?.id;
    String? replId = valid.length > 1 ? valid[1].id : valid.firstOrNull?.id;
    final qtyCtrl = TextEditingController(text: '1');
    final noteCtrl = TextEditingController();
    final pinCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Sales Swap'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButtonFormField<String>(
              initialValue: origId,
              decoration: const InputDecoration(labelText: 'Sales For', border: OutlineInputBorder(), isDense: true),
              items: [for (final p in valid) DropdownMenuItem(value: p.id, child: Text(p.name))],
              onChanged: (v) => setD(() => origId = v),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: replId,
              decoration: const InputDecoration(labelText: 'Exchange With', border: OutlineInputBorder(), isDense: true),
              items: [for (final p in valid) DropdownMenuItem(value: p.id, child: Text(p.name))],
              onChanged: (v) => setD(() => replId = v),
            ),
            const SizedBox(height: 8),
            TextField(controller: qtyCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Qty', border: OutlineInputBorder(), isDense: true)),
            const SizedBox(height: 8),
            TextField(controller: noteCtrl, decoration: const InputDecoration(labelText: 'Note / Reason', border: OutlineInputBorder(), isDense: true)),
            const SizedBox(height: 8),
            TextField(controller: pinCtrl, obscureText: true, keyboardType: TextInputType.number, maxLength: 4, decoration: const InputDecoration(labelText: 'Manager Approval PIN', border: OutlineInputBorder(), isDense: true)),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Exchange')),
          ],
        ),
      ),
    );
    if (ok != true || origId == null || replId == null) return;
    final res = await BarV2Api.swapSales(widget.snapshot.businessUnitId ?? '', {
      if (_stationId != null) 'barStationId': _stationId,
      'originalProductId': origId,
      'replacementProductId': replId,
      'quantity': double.tryParse(qtyCtrl.text.trim()) ?? 1,
      'note': noteCtrl.text.trim(),
      'pin': pinCtrl.text.trim(),
    });
    if (mounted) setState(() => _msg = res['error']?.toString() ?? 'Sales swap approved & recorded.');
    await _loadSheet();
  }

  @override
  Widget build(BuildContext context) {
    final q = _searchCtrl.text.trim().toLowerCase();
    final visible = _lines.where((l) => q.isEmpty || l.productName.toLowerCase().contains(q)).toList();

    return Column(
      children: [
        // 10-button toolbar matching 34.png
        Container(
          color: const Color(0xFFE5E7EB),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              _tb('SAVE', Icons.save, _status == 'Finished' ? null : _saveSheet),
              _tb('LOAD SHEET', Icons.folder_open, _loadSheet),
              _tb('EXPORT', Icons.file_download, () {}),
              _tb('PURCHASE', Icons.add_shopping_cart, widget.onJumpPurchase),
              _tb('TRANSFER', Icons.compare_arrows, widget.onJumpTransfer),
              _tb('BREAKAGES', Icons.broken_image_outlined, _openSpoilageDialog),
              _tb('PREPARATION', Icons.restaurant_menu, () {}),
              _tb('SWAP SALES', Icons.swap_horiz, _openSwapSalesDialog),
              _tb('FINISH', Icons.check_circle_outline, _status == 'Finished' ? null : _finishSheet),
              _tb('REFRESH', Icons.refresh, _loadSheet),
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(children: [
            SizedBox(
              width: 220,
              child: DropdownButtonFormField<String?>(
                initialValue: _stationId,
                decoration: const InputDecoration(labelText: 'Outlet', border: OutlineInputBorder(), isDense: true),
                items: [
                  const DropdownMenuItem(value: null, child: Text('MAIN STORE')),
                  for (final s in widget.snapshot.stations) DropdownMenuItem(value: s.id, child: Text(s.name)),
                ],
                onChanged: (v) { setState(() => _stationId = v); _loadSheet(); },
              ),
            ),
            const SizedBox(width: 10),
            Chip(label: Text(_status, style: const TextStyle(fontWeight: FontWeight.w900))),
            const SizedBox(width: 10),
            if (_msg != null) Expanded(child: Text(_msg!, style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF1E3A8A)))),
            const Spacer(),
            SizedBox(
              width: 200,
              child: TextField(controller: _searchCtrl, onChanged: (_) => setState(() {}), decoration: const InputDecoration(hintText: 'Look...', border: OutlineInputBorder(), isDense: true)),
            ),
          ]),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : SingleChildScrollView(
                  scrollDirection: Axis.vertical,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      headingRowHeight: 34,
                      dataRowMinHeight: 30,
                      dataRowMaxHeight: 36,
                      columnSpacing: 14,
                      headingRowColor: WidgetStateProperty.all(const Color(0xFFE5E7EB)),
                      columns: const [
                        DataColumn(label: Text('PRODUCT')),
                        DataColumn(label: Text('UNIT')),
                        DataColumn(label: Text('OPEN'), numeric: true),
                        DataColumn(label: Text('PURCH'), numeric: true),
                        DataColumn(label: Text('RECEIVE'), numeric: true),
                        DataColumn(label: Text('ISSUE'), numeric: true),
                        DataColumn(label: Text('PREP'), numeric: true),
                        DataColumn(label: Text('TOTAL'), numeric: true),
                        DataColumn(label: Text('SALES'), numeric: true),
                        DataColumn(label: Text('RECIPE'), numeric: true),
                        DataColumn(label: Text('BREAKS'), numeric: true),
                        DataColumn(label: Text('SYSTEM'), numeric: true),
                        DataColumn(label: Text('CLOSING'), numeric: true),
                        DataColumn(label: Text('VARIANCE'), numeric: true),
                        DataColumn(label: Text('REMARKS')),
                        DataColumn(label: Text('STK SALES'), numeric: true),
                        DataColumn(label: Text('POS SALES'), numeric: true),
                      ],
                      rows: [
                        for (final l in visible)
                          DataRow(cells: [
                            DataCell(Text(l.productName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12))),
                            DataCell(Text(l.unitName, style: const TextStyle(fontSize: 11.5))),
                            DataCell(Text('${l.opening}')),
                            DataCell(Text('${l.purchases}')),
                            DataCell(Text('${l.received}')),
                            DataCell(Text('${l.issued}')),
                            DataCell(Text('${l.preparation}')),
                            DataCell(Text('${l.total}', style: const TextStyle(fontWeight: FontWeight.w800))),
                            DataCell(Text('${l.sales}')),
                            DataCell(Text('${l.recipe}')),
                            DataCell(Text('${l.breakages}')),
                            DataCell(Text('${l.system}', style: const TextStyle(fontWeight: FontWeight.w800))),
                            DataCell(SizedBox(
                              width: 58,
                              child: TextFormField(
                                initialValue: '${l.closing}',
                                enabled: _status != 'Finished',
                                keyboardType: TextInputType.number,
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                                onChanged: (v) {
                                  final parsed = double.tryParse(v) ?? l.system;
                                  setState(() { l.closing = parsed; l.variance = parsed - l.system; });
                                },
                              ),
                            )),
                            DataCell(Text(
                              '${l.variance}',
                              style: TextStyle(fontWeight: FontWeight.w900, color: l.variance == 0 ? Colors.green.shade700 : Colors.red.shade700),
                            )),
                            DataCell(SizedBox(
                              width: 110,
                              child: TextFormField(
                                initialValue: l.remarks,
                                enabled: _status != 'Finished',
                                style: const TextStyle(fontSize: 11.5),
                                onChanged: (v) => l.remarks = v,
                              ),
                            )),
                            DataCell(Text(BarClassic.tzs(l.stockSales))),
                            DataCell(Text(BarClassic.tzs(l.posSales))),
                          ]),
                      ],
                    ),
                  ),
                ),
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          color: const Color(0xFFF3F4F6),
          child: Text(
            'ITEMS: ${_lines.length}  |  EXPECTED SALES: TZS ${BarClassic.tzs(_lines.fold<double>(0, (s, l) => s + l.stockSales))}/=  |  POS SALES: TZS ${BarClassic.tzs(_lines.fold<double>(0, (s, l) => s + l.posSales))}/=',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
          ),
        ),
      ],
    );
  }

  Widget _tb(String label, IconData icon, VoidCallback? onTap) => Padding(
        padding: const EdgeInsets.only(right: 4),
        child: TextButton.icon(
          onPressed: onTap,
          icon: Icon(icon, size: 16),
          label: Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900)),
        ),
      );
}
