import 'package:flutter/material.dart';
import 'package:magique_core/magique_core.dart';
import 'package:magique_hardware/magique_hardware.dart';
import '../../bar_ui_kit.dart';

/// Reports Center matching reference screenshots 04-05, 20-23.png.
/// Displays honest "MISSING COST" / "N/A" when product cost is missing — never fake 100% profit!
class PosReportsCenterScreen extends StatefulWidget {
  final String businessUnitId;
  final List<BarStationModel> stations;
  final bool isSwahili;

  const PosReportsCenterScreen({
    super.key,
    required this.businessUnitId,
    required this.stations,
    required this.isSwahili,
  });

  static Future<void> show(BuildContext context, {required String businessUnitId, required List<BarStationModel> stations, required bool isSwahili}) =>
      showDialog<void>(
        context: context,
        builder: (_) => Dialog(
          insetPadding: const EdgeInsets.all(14),
          child: SizedBox(
            width: 1200,
            height: 680,
            child: PosReportsCenterScreen(businessUnitId: businessUnitId, stations: stations, isSwahili: isSwahili),
          ),
        ),
      );

  @override
  State<PosReportsCenterScreen> createState() => _PosReportsCenterScreenState();
}

class _PosReportsCenterScreenState extends State<PosReportsCenterScreen> {
  String _reportType = 'item_profit';
  String? _stationId;
  final _searchCtrl = TextEditingController();
  bool _loading = true;
  List<ItemProfitRowModel> _profitRows = [];
  List<Map<String, dynamic>> _genericRows = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    if (_reportType == 'item_profit') {
      final res = await BarV2Api.getItemProfitReport(widget.businessUnitId, stationId: _stationId);
      final data = res['data'];
      if (mounted) {
        setState(() {
          _loading = false;
          _profitRows = data is List ? data.whereType<Map<String, dynamic>>().map(ItemProfitRowModel.fromJson).toList() : [];
        });
      }
      return;
    }
    Map<String, dynamic> res;
    if (_reportType == 'attendants') {
      res = await BarV2Api.getAttendantSalesReport(widget.businessUnitId);
    } else if (_reportType == 'grns') {
      res = await BarV2Api.listStoreGrns(widget.businessUnitId);
    } else if (_reportType == 'transfers') {
      res = await BarV2Api.listStoreTransfers(widget.businessUnitId);
    } else {
      res = await BarV2Api.listSpoilages(widget.businessUnitId);
    }
    if (!mounted) return;
    final data = res['data'];
    setState(() {
      _loading = false;
      _genericRows = data is List ? data.whereType<Map<String, dynamic>>().toList() : [];
    });
  }

  Future<void> _export(String fmt) async {
    if (_reportType == 'item_profit') {
      final rows = _profitRows
          .map((r) => [
                r.productName,
                '${r.qty}',
                BarClassic.tzs(r.turnover),
                r.costAvailable ? BarClassic.tzs(r.totalCost!) : 'MISSING COST',
                r.costAvailable ? BarClassic.tzs(r.profit!) : 'N/A',
                r.costAvailable && r.marginPercent != null ? '${r.marginPercent}%' : 'N/A',
              ])
          .toList();
      await BarBill.report('Item Profit Summary', ['Product', 'Qty', 'Turnover', 'Cost', 'Profit', 'Margin %'], rows, fmt);
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = _searchCtrl.text.trim().toLowerCase();
    return Column(
      children: [
        Container(
          color: const Color(0xFFE5E7EB),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(children: [
            ChoiceChip(label: const Text('ITEM PROFIT'), selected: _reportType == 'item_profit', onSelected: (_) { setState(() => _reportType = 'item_profit'); _load(); }),
            const SizedBox(width: 6),
            ChoiceChip(label: const Text('ATTENDANT SALES'), selected: _reportType == 'attendants', onSelected: (_) { setState(() => _reportType = 'attendants'); _load(); }),
            const SizedBox(width: 6),
            ChoiceChip(label: const Text('GRNs'), selected: _reportType == 'grns', onSelected: (_) { setState(() => _reportType = 'grns'); _load(); }),
            const SizedBox(width: 6),
            ChoiceChip(label: const Text('TRANSFERS'), selected: _reportType == 'transfers', onSelected: (_) { setState(() => _reportType = 'transfers'); _load(); }),
            const SizedBox(width: 6),
            ChoiceChip(label: const Text('SPOILAGES'), selected: _reportType == 'spoilages', onSelected: (_) { setState(() => _reportType = 'spoilages'); _load(); }),
            const Spacer(),
            IconButton(tooltip: 'Print', onPressed: () => _export('print'), icon: const Icon(Icons.print)),
            IconButton(tooltip: 'Excel', onPressed: () => _export('xlsx'), icon: const Icon(Icons.table_view)),
            IconButton(tooltip: 'PDF', onPressed: () => _export('pdf'), icon: const Icon(Icons.picture_as_pdf)),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.all(8),
          child: Row(children: [
            SizedBox(
              width: 200,
              child: DropdownButtonFormField<String?>(
                initialValue: _stationId,
                decoration: const InputDecoration(labelText: 'Outlet', border: OutlineInputBorder(), isDense: true),
                items: [
                  const DropdownMenuItem(value: null, child: Text('ALL OUTLETS')),
                  for (final s in widget.stations) DropdownMenuItem(value: s.id, child: Text(s.name)),
                ],
                onChanged: (v) { setState(() => _stationId = v); _load(); },
              ),
            ),
            const Spacer(),
            SizedBox(
              width: 220,
              child: TextField(controller: _searchCtrl, onChanged: (_) => setState(() {}), decoration: const InputDecoration(hintText: 'Search Item Here', border: OutlineInputBorder(), isDense: true)),
            ),
            IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
          ]),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _reportType == 'item_profit'
                  ? SingleChildScrollView(
                      scrollDirection: Axis.vertical,
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: DataTable(
                          headingRowHeight: 34,
                          dataRowMinHeight: 30,
                          columns: const [
                            DataColumn(label: Text('PRODUCT')),
                            DataColumn(label: Text('QTY'), numeric: true),
                            DataColumn(label: Text('U/PRICE'), numeric: true),
                            DataColumn(label: Text('DISCOUNT'), numeric: true),
                            DataColumn(label: Text('TURNOVER'), numeric: true),
                            DataColumn(label: Text('U/COST'), numeric: true),
                            DataColumn(label: Text('PROFIT'), numeric: true),
                            DataColumn(label: Text('MARGIN %')),
                          ],
                          rows: [
                            for (final r in _profitRows.where((x) => q.isEmpty || x.productName.toLowerCase().contains(q)))
                              DataRow(cells: [
                                DataCell(Text(r.productName, style: const TextStyle(fontWeight: FontWeight.w700))),
                                DataCell(Text('${r.qty}')),
                                DataCell(Text(BarClassic.tzs(r.unitPrice))),
                                DataCell(Text(BarClassic.tzs(r.discount))),
                                DataCell(Text(BarClassic.tzs(r.turnover))),
                                DataCell(Text(
                                  r.costAvailable ? BarClassic.tzs(r.unitCost!) : 'Missing Cost',
                                  style: TextStyle(color: r.costAvailable ? null : Colors.orange.shade900, fontWeight: FontWeight.w700),
                                )),
                                DataCell(Text(r.costAvailable ? BarClassic.tzs(r.profit!) : 'N/A')),
                                DataCell(Text(r.costAvailable && r.marginPercent != null ? '${r.marginPercent}%' : 'N/A')),
                              ]),
                          ],
                        ),
                      ),
                    )
                  : ListView.builder(
                      itemCount: _genericRows.length,
                      itemBuilder: (_, i) {
                        final r = _genericRows[i];
                        if (q.isNotEmpty && !r.toString().toLowerCase().contains(q)) return const SizedBox.shrink();
                        return ListTile(
                          dense: true,
                          title: Text('${r['productName'] ?? r['orderNumber'] ?? r['grnNumber'] ?? r['transferCode'] ?? ''}',
                              style: const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text('${r['attendant'] ?? r['supplierName'] ?? r['destinationLocationName'] ?? r['locationName'] ?? ''} • ${r['status'] ?? r['reason'] ?? ''}'),
                          trailing: Text(BarClassic.tzs(((r['totalAmountTzs'] ?? r['totalCostTzs'] ?? r['issuedValueTzs'] ?? r['costImpactTzs']) as num?)?.toDouble() ?? 0),
                              style: const TextStyle(fontWeight: FontWeight.w800)),
                        );
                      },
                    ),
        ),
      ],
    );
  }
}
