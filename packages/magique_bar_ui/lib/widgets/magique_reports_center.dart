import 'package:flutter/material.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_hardware/services/bar_bill.dart';

class _R {
  static const canvas = Color(0xFFF8FAFC);
  static const surface = Color(0xFFFFFFFF);
  static const border = Color(0xFFE2E8F0);
  static const ink = Color(0xFF0F172A);
  static const muted = Color(0xFF64748B);
  static const emerald = Color(0xFF059669);
  static const emeraldTint = Color(0xFFECFDF5);
  static const blue = Color(0xFF2563EB);
  static const blueTint = Color(0xFFEFF6FF);
  static const amber = Color(0xFFD97706);
  static const amberTint = Color(0xFFFFFBEB);
  static const rose = Color(0xFFDC2626);
  static const roseTint = Color(0xFFFEF2F2);
  static const purple = Color(0xFF7C3AED);
  static const purpleTint = Color(0xFFF5F3FF);
}

/// Modern 5-Tab Management Reports Center shared across Magique POS Office & Web Portal.
/// Tabs:
///  0. Sales & Item Profit
///  1. Purchases (GRN) & Suppliers
///  2. Transfers & Stock Value
///  3. Spoilages & Cancellations
///  4. Signed Debts & Activity Log (with Receive Debt action)
class MagiqueReportsCenter extends StatefulWidget {
  final BarWorkspaceSnapshot snapshot;
  final bool isSwahili;
  final List<int>? allowedTabs;
  final void Function(String message, {bool isError})? onNotify;

  const MagiqueReportsCenter({
    super.key,
    required this.snapshot,
    required this.isSwahili,
    this.allowedTabs,
    this.onNotify,
  });

  static Future<void> showModal(BuildContext context,
          {required BarWorkspaceSnapshot snapshot,
          required bool isSwahili,
          List<int>? allowedTabs}) =>
      showDialog<void>(
        context: context,
        builder: (ctx) => Dialog(
          insetPadding: const EdgeInsets.all(20),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: SizedBox(
            width: 1280,
            height: 780,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Column(children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  color: const Color(0xFF0F172A),
                  child: Row(children: [
                    const Icon(Icons.analytics_outlined, color: Colors.white),
                    const SizedBox(width: 10),
                    Text(isSwahili ? 'Kituo cha Ripoti (Reports Center)' : 'Management Reports Center',
                        style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
                    const Spacer(),
                    IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close_rounded, color: Colors.white)),
                  ]),
                ),
                Expanded(child: MagiqueReportsCenter(snapshot: snapshot, isSwahili: isSwahili, allowedTabs: allowedTabs)),
              ]),
            ),
          ),
        ),
      );

  @override
  State<MagiqueReportsCenter> createState() => _MagiqueReportsCenterState();
}

class _MagiqueReportsCenterState extends State<MagiqueReportsCenter> {
  int _tab = 0;
  String? _stationId;
  DateTime _fromDate = DateTime.now();
  DateTime _toDate = DateTime.now().add(const Duration(days: 1));
  bool _loading = false;
  String? _error;
  Map<String, dynamic>? _data;

  String t(String sw, String en) => widget.isSwahili ? sw : en;
  String money(num v) => BarBill.money(v);

  List<int> get _visibleTabIndices => widget.allowedTabs ?? const [0, 1, 2, 3, 4];

  @override
  void initState() {
    super.initState();
    _tab = _visibleTabIndices.first;
    final now = DateTime.now();
    _fromDate = DateTime(now.year, now.month, now.day);
    _toDate = DateTime(now.year, now.month, now.day).add(const Duration(days: 1));
    _load();
  }

  Future<void> _load() async {
    final unit = widget.snapshot.businessUnitId;
    if (unit == null || unit.isEmpty) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    final res = await ApiService.getBarReportsCenter(
      businessUnitId: unit,
      fromUtc: _fromDate.toUtc(),
      toUtc: _toDate.toUtc(),
      stationId: _stationId,
    );
    if (!mounted) return;
    if (res['error'] != null) {
      setState(() {
        _loading = false;
        _error = res['error'].toString();
      });
      return;
    }
    setState(() {
      _loading = false;
      _data = res;
    });
  }

  Future<void> _pickDate(bool isFrom) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isFrom ? _fromDate : _toDate,
      firstDate: DateTime(2024),
      lastDate: DateTime.now().add(const Duration(days: 7)),
    );
    if (picked == null) return;
    setState(() {
      if (isFrom) {
        _fromDate = picked;
      } else {
        _toDate = picked;
      }
    });
    _load();
  }

  void _notify(String msg, {bool isError = false}) {
    if (widget.onNotify != null) {
      widget.onNotify!(msg, isError: isError);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: isError ? _R.rose : _R.emerald));
    }
  }

  Future<void> _receiveDebtDialog(Map<String, dynamic> debt) async {
    final unit = widget.snapshot.businessUnitId;
    if (unit == null) return;
    final bal = ((debt['balanceTzs'] as num?) ?? 0).toDouble();
    final amtCtrl = TextEditingController(text: bal.toStringAsFixed(0));
    final refCtrl = TextEditingController();
    final pinCtrl = TextEditingController();
    String method = 'Cash';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Text(t('Pokea Deni (Receive Debt)', 'Receive Signed Debt')),
          content: SizedBox(
            width: 380,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('${debt['signerName']} · ${debt['orderNumber']}', style: const TextStyle(fontWeight: FontWeight.w800)),
              Text('${t('Salio la Deni', 'Balance Due')}: TZS ${money(bal)}', style: const TextStyle(color: _R.amber, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              Row(children: [
                ChoiceChip(label: const Text('Cash'), selected: method == 'Cash', onSelected: (_) => setDlg(() => method = 'Cash')),
                const SizedBox(width: 8),
                ChoiceChip(label: const Text('M-Pesa'), selected: method == 'M-Pesa', onSelected: (_) => setDlg(() => method = 'M-Pesa')),
              ]),
              const SizedBox(height: 10),
              TextField(controller: amtCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Amount (TZS)', isDense: true)),
              if (method != 'Cash') ...[
                const SizedBox(height: 10),
                TextField(controller: refCtrl, decoration: const InputDecoration(labelText: 'M-Pesa Reference Code', isDense: true)),
              ],
              const SizedBox(height: 10),
              TextField(controller: pinCtrl, obscureText: true, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Cashier / Manager PIN', isDense: true)),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('Ghairi', 'Cancel'))),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: _R.emerald),
              onPressed: () => Navigator.pop(ctx, pinCtrl.text.trim().length >= 4),
              child: Text(t('Thibitisha Malipo', 'Confirm Settlement')),
            ),
          ],
        ),
      ),
    );
    if (ok == true) {
      final res = await ApiService.receiveSignedBarBill(
        businessUnitId: unit,
        orderId: debt['orderId'].toString(),
        amountTzs: double.tryParse(amtCtrl.text.replaceAll(',', '')) ?? bal,
        paymentMethod: method,
        referenceCode: refCtrl.text.trim(),
        pin: pinCtrl.text.trim(),
      );
      if (res['success'] == true) {
        _notify(t('Malipo ya deni yamepokelewa.', 'Signed debt payment recorded.'));
        _load();
      } else {
        _notify((res['error'] ?? 'Failed').toString(), isError: true);
      }
    }
    amtCtrl.dispose();
    refCtrl.dispose();
    pinCtrl.dispose();
  }

  Widget _card({required Widget child, EdgeInsetsGeometry padding = const EdgeInsets.all(14)}) => Container(
        padding: padding,
        decoration: BoxDecoration(color: _R.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: _R.border)),
        child: child,
      );

  Widget _kpi(String label, String value, Color color, Color tint, IconData icon) => Expanded(
        child: _card(
          child: Row(children: [
            Container(padding: const EdgeInsets.all(9), decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(10)), child: Icon(icon, size: 19, color: color)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: const TextStyle(fontSize: 11, color: _R.muted, fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: _R.ink), overflow: TextOverflow.ellipsis),
              ]),
            ),
          ]),
        ),
      );

  Widget _exportBar(String title, List<String> headers, List<List<String>> rows) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final fmt in [('print', 'Print'), ('xlsx', 'Excel'), ('pdf', 'PDF')])
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child: OutlinedButton(
                onPressed: rows.isEmpty ? null : () => BarBill.report(title, headers, rows, fmt.$1),
                child: Text(fmt.$2, style: const TextStyle(fontSize: 11.5)),
              ),
            ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final tabs = [
      (Icons.trending_up_rounded, t('Mauzo & Faida', 'Sales & Item Profit')),
      (Icons.local_shipping_outlined, t('Manunuzi (GRN)', 'Purchases (GRN) & Suppliers')),
      (Icons.swap_horiz_rounded, t('Transfers & Thamani', 'Transfers & Stock Value')),
      (Icons.warning_amber_rounded, t('Uharibifu & Voids', 'Spoilages & Cancellations')),
      (Icons.verified_user_outlined, t('Madeni & Ukaguzi', 'Signed Debts & Activity Log')),
    ];

    return Container(
      color: _R.canvas,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // Top filter & tabs bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: const BoxDecoration(color: _R.surface, border: Border(bottom: BorderSide(color: _R.border))),
          child: Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            for (final i in _visibleTabIndices)
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => setState(() => _tab = i),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: _tab == i ? _R.blueTint : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: _tab == i ? _R.blue : Colors.transparent),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(tabs[i].$1, size: 15, color: _tab == i ? _R.blue : _R.muted),
                    const SizedBox(width: 6),
                    Text(tabs[i].$2, style: TextStyle(fontSize: 12, fontWeight: _tab == i ? FontWeight.w800 : FontWeight.w600, color: _tab == i ? _R.blue : _R.ink)),
                  ]),
                ),
              ),
            const SizedBox(width: 8),
            DropdownButton<String?>(
              value: _stationId,
              hint: Text(t('Kaunta Zote', 'All Outlets'), style: const TextStyle(fontSize: 12)),
              items: [
                DropdownMenuItem<String?>(value: null, child: Text(t('Kaunta Zote', 'All Outlets'))),
                for (final s in widget.snapshot.stations) DropdownMenuItem<String?>(value: s.id, child: Text(s.name)),
              ],
              onChanged: (v) {
                setState(() => _stationId = v);
                _load();
              },
            ),
            OutlinedButton.icon(onPressed: () => _pickDate(true), icon: const Icon(Icons.calendar_today_outlined, size: 14), label: Text(_fromDate.toIso8601String().substring(0, 10), style: const TextStyle(fontSize: 11.5))),
            OutlinedButton.icon(onPressed: () => _pickDate(false), icon: const Icon(Icons.event_outlined, size: 14), label: Text(_toDate.toIso8601String().substring(0, 10), style: const TextStyle(fontSize: 11.5))),
            IconButton(onPressed: _load, icon: const Icon(Icons.refresh_rounded, size: 18)),
          ]),
        ),
        if (_loading) const LinearProgressIndicator(minHeight: 2),
        if (_error != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            color: _error!.contains('404') ? _R.amberTint : _R.roseTint,
            child: Text(
              _error!.contains('404')
                  ? t('Kituo cha Ripoti kinahitaji server ya ofisini isasishwe (Upgrade.cmd — v2.3.2). Baada ya upgrade, bonyeza Refresh.',
                      'Reports Center requires upgrading the office server (Upgrade.cmd — v2.3.2). After upgrading, click Refresh.')
                  : _error!,
              style: TextStyle(color: _error!.contains('404') ? _R.amber : _R.rose, fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: IndexedStack(
              index: _tab,
              children: [
                _buildSalesProfit(),
                _buildPurchasesGrn(),
                _buildTransfersStock(),
                _buildSpoilagesVoids(),
                _buildSignedDebtsAudit(),
              ],
            ),
          ),
        ),
      ]),
    );
  }

  Widget _buildSalesProfit() {
    final sec = _data?['salesAndProfit'] as Map<String, dynamic>? ?? {};
    final kpis = sec['kpis'] as Map<String, dynamic>? ?? {};
    final items = (sec['items'] as List? ?? []).whereType<Map>().toList();
    final rows = [
      for (final r in items)
        ['${r['name']}', '${r['outlet']}', '${r['qty']}', money((r['totalSalesTzs'] as num?) ?? 0), money((r['cogsTzs'] as num?) ?? 0), money((r['grossProfitTzs'] as num?) ?? 0), '${r['marginPercent']}%']
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        _kpi('Turnover', 'TZS ${money((kpis['turnoverTzs'] as num?) ?? 0)}', _R.blue, _R.blueTint, Icons.point_of_sale_rounded),
        const SizedBox(width: 10),
        _kpi('COGS', 'TZS ${money((kpis['cogsTzs'] as num?) ?? 0)}', _R.amber, _R.amberTint, Icons.inventory_2_outlined),
        const SizedBox(width: 10),
        _kpi('Gross Profit', 'TZS ${money((kpis['grossProfitTzs'] as num?) ?? 0)}', _R.emerald, _R.emeraldTint, Icons.trending_up_rounded),
        const SizedBox(width: 10),
        _kpi('Margin %', '${kpis['marginPercent'] ?? 0}%', _R.purple, _R.purpleTint, Icons.percent_rounded),
      ]),
      const SizedBox(height: 14),
      _card(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(t('Muhtasari wa Faida kwa Bidhaa', 'Item Profit Summary'), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800))),
          _exportBar('Sales & Item Profit', ['Item', 'Outlet', 'Qty', 'Sales', 'COGS', 'Profit', 'Margin'], rows),
        ]),
        const SizedBox(height: 10),
        if (items.isEmpty)
          Padding(padding: const EdgeInsets.all(20), child: Center(child: Text(t('Hakuna mauzo katika kipindi hiki.', 'No sales in selected period.'), style: const TextStyle(color: _R.muted))))
        else
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columns: const [
                DataColumn(label: Text('Product')), DataColumn(label: Text('Outlet')),
                DataColumn(label: Text('Qty'), numeric: true), DataColumn(label: Text('Sales (TZS)'), numeric: true),
                DataColumn(label: Text('COGS'), numeric: true), DataColumn(label: Text('Gross Profit'), numeric: true),
                DataColumn(label: Text('Margin %'), numeric: true),
              ],
              rows: [
                for (final r in items)
                  DataRow(cells: [
                    DataCell(Text('${r['name']}', style: const TextStyle(fontWeight: FontWeight.w700))),
                    DataCell(Text('${r['outlet']}')),
                    DataCell(Text('${r['qty']}')),
                    DataCell(Text(money((r['totalSalesTzs'] as num?) ?? 0))),
                    DataCell(Text(money((r['cogsTzs'] as num?) ?? 0))),
                    DataCell(Text(money((r['grossProfitTzs'] as num?) ?? 0), style: const TextStyle(color: _R.emerald, fontWeight: FontWeight.w800))),
                    DataCell(Text('${r['marginPercent']}%')),
                  ])
              ],
            ),
          ),
      ])),
    ]);
  }

  Widget _buildPurchasesGrn() {
    final sec = _data?['purchasesGrn'] as Map<String, dynamic>? ?? {};
    final kpis = sec['kpis'] as Map<String, dynamic>? ?? {};
    final list = (sec['rows'] as List? ?? []).whereType<Map>().toList();
    final rows = [for (final r in list) ['${r['grnNumber']}', '${r['supplierName']}', '${r['productName']}', '${r['totalUnits']}', money((r['totalCostTzs'] as num?) ?? 0), '${r['status']}']];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        _kpi('GRNs Posted', '${kpis['totalGrns'] ?? 0}', _R.blue, _R.blueTint, Icons.receipt_long_outlined),
        const SizedBox(width: 10),
        _kpi('Units Received', money((kpis['totalUnits'] as num?) ?? 0), _R.emerald, _R.emeraldTint, Icons.inventory_outlined),
        const SizedBox(width: 10),
        _kpi('Total Spend', 'TZS ${money((kpis['totalCostTzs'] as num?) ?? 0)}', _R.amber, _R.amberTint, Icons.payments_outlined),
      ]),
      const SizedBox(height: 14),
      _card(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(t('Orodha ya Manunuzi (GRN)', 'GRN Register'), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800))),
          _exportBar('Purchases GRN', ['GRN #', 'Supplier', 'Product', 'Units', 'Cost', 'Status'], rows),
        ]),
        const SizedBox(height: 10),
        if (list.isEmpty)
          Padding(padding: const EdgeInsets.all(20), child: Center(child: Text(t('Hakuna GRN katika kipindi hiki.', 'No GRNs in selected period.'), style: const TextStyle(color: _R.muted))))
        else
          for (final r in list)
            ListTile(
              dense: true,
              title: Text('${r['grnNumber']} · ${r['productName']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              subtitle: Text('${r['supplierName']} · ${r['totalUnits']} units · ${r['status']}', style: const TextStyle(fontSize: 11.5)),
              trailing: Text('TZS ${money((r['totalCostTzs'] as num?) ?? 0)}', style: const TextStyle(fontWeight: FontWeight.w900)),
            ),
      ])),
    ]);
  }

  Widget _buildTransfersStock() {
    final sec = _data?['transfersAndStock'] as Map<String, dynamic>? ?? {};
    final kpis = sec['kpis'] as Map<String, dynamic>? ?? {};
    final list = (sec['transfers'] as List? ?? []).whereType<Map>().toList();
    final rows = [for (final r in list) ['${r['transferCode']}', '${r['stationName']}', '${r['productName']}', '${r['issuedUnits']}', money((r['totalValueTzs'] as num?) ?? 0)]];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        _kpi('Main Store Value', 'TZS ${money((kpis['mainStoreValueTzs'] as num?) ?? 0)}', _R.blue, _R.blueTint, Icons.warehouse_outlined),
        const SizedBox(width: 10),
        _kpi('Counters Value', 'TZS ${money((kpis['counterValueTzs'] as num?) ?? 0)}', _R.emerald, _R.emeraldTint, Icons.storefront_outlined),
        const SizedBox(width: 10),
        _kpi('Total Stock Value', 'TZS ${money((kpis['totalStockValueTzs'] as num?) ?? 0)}', _R.purple, _R.purpleTint, Icons.account_balance_outlined),
      ]),
      const SizedBox(height: 14),
      _card(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(t('Orodha ya Transfers', 'Transfer Register'), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800))),
          _exportBar('Transfers & Stock', ['Code', 'Counter', 'Product', 'Issued', 'Value'], rows),
        ]),
        const SizedBox(height: 10),
        if (list.isEmpty)
          Padding(padding: const EdgeInsets.all(20), child: Center(child: Text(t('Hakuna transfers.', 'No transfers in selected period.'), style: const TextStyle(color: _R.muted))))
        else
          for (final r in list)
            ListTile(
              dense: true,
              title: Text('${r['transferCode']} · ${r['productName']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              subtitle: Text('Main Store → ${r['stationName']} · ${r['issuedUnits']} units · ${r['status']}', style: const TextStyle(fontSize: 11.5)),
              trailing: Text('TZS ${money((r['totalValueTzs'] as num?) ?? 0)}', style: const TextStyle(fontWeight: FontWeight.w900)),
            ),
      ])),
    ]);
  }

  Widget _buildSpoilagesVoids() {
    final sec = _data?['spoilagesAndCancellations'] as Map<String, dynamic>? ?? {};
    final kpis = sec['kpis'] as Map<String, dynamic>? ?? {};
    final spoil = (sec['spoilages'] as List? ?? []).whereType<Map>().toList();
    final cancels = (sec['cancellations'] as List? ?? []).whereType<Map>().toList();
    final rows = [
      for (final s in spoil) ['Spoilage', '${s['productName']}', '${s['quantity']}', money((s['costImpactTzs'] as num?) ?? 0), '${s['reason']}'],
      for (final c in cancels) ['Void', '${c['itemName']}', '${c['quantity']}', money((c['amountTzs'] as num?) ?? 0), '${c['reason']}'],
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        _kpi('Spoilage Loss', 'TZS ${money((kpis['spoilageLossTzs'] as num?) ?? 0)}', _R.rose, _R.roseTint, Icons.broken_image_outlined),
        const SizedBox(width: 10),
        _kpi('Void Amount', 'TZS ${money((kpis['voidAmountTzs'] as num?) ?? 0)}', _R.amber, _R.amberTint, Icons.cancel_outlined),
        const SizedBox(width: 10),
        _kpi('Total Incidents', '${(kpis['spoilageCount'] ?? 0) + (kpis['voidCount'] ?? 0)}', _R.ink, const Color(0xFFF1F5F9), Icons.report_problem_outlined),
      ]),
      const SizedBox(height: 14),
      _card(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(t('Uharibifu na Voids', 'Spoilages & Voided Orders'), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800))),
          _exportBar('Spoilages & Voids', ['Type', 'Item', 'Qty', 'Amount', 'Reason'], rows),
        ]),
        const SizedBox(height: 10),
        if (spoil.isEmpty && cancels.isEmpty)
          Padding(padding: const EdgeInsets.all(20), child: Center(child: Text(t('Hakuna matukio.', 'No spoilages or voids.'), style: const TextStyle(color: _R.muted))))
        else ...[
          for (final s in spoil)
            ListTile(dense: true, leading: const Icon(Icons.broken_image_outlined, color: _R.rose, size: 18), title: Text('${s['quantity']}x ${s['productName']}'), subtitle: Text('Spoilage · ${s['reason']}'), trailing: Text('TZS ${money((s['costImpactTzs'] as num?) ?? 0)}', style: const TextStyle(color: _R.rose, fontWeight: FontWeight.w800))),
          for (final c in cancels)
            ListTile(dense: true, leading: const Icon(Icons.cancel_outlined, color: _R.amber, size: 18), title: Text('${c['orderNumber']} · ${c['quantity']}x ${c['itemName']}'), subtitle: Text('Void · ${c['waiterName']} · ${c['reason']}'), trailing: Text('TZS ${money((c['amountTzs'] as num?) ?? 0)}', style: const TextStyle(color: _R.amber, fontWeight: FontWeight.w800))),
        ],
      ])),
    ]);
  }

  Widget _buildSignedDebtsAudit() {
    final sec = _data?['signedDebtsAndAudit'] as Map<String, dynamic>? ?? {};
    final kpis = sec['kpis'] as Map<String, dynamic>? ?? {};
    final debts = (sec['signedDebts'] as List? ?? []).whereType<Map>().toList();
    final logs = (sec['activityLog'] as List? ?? []).whereType<Map>().toList();
    final rows = [for (final d in debts) ['${d['orderNumber']}', '${d['signerName']}', '${d['signerRole']}', money((d['balanceTzs'] as num?) ?? 0), d['released'] == true ? 'Settled' : 'Open']];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        _kpi('Open Signed Debts', 'TZS ${money((kpis['openDebtsTzs'] as num?) ?? 0)}', _R.amber, _R.amberTint, Icons.draw_rounded),
        const SizedBox(width: 10),
        _kpi('Open Bills Count', '${kpis['openDebtsCount'] ?? 0}', _R.rose, _R.roseTint, Icons.pending_actions_rounded),
        const SizedBox(width: 10),
        _kpi('Settled Debts', 'TZS ${money((kpis['settledDebtsTzs'] as num?) ?? 0)}', _R.emerald, _R.emeraldTint, Icons.task_alt_rounded),
      ]),
      const SizedBox(height: 14),
      _card(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(t('Madeni ya Bili Zilizosainiwa', 'Signed Bills / Outstanding Debts'), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800))),
          _exportBar('Signed Debts', ['Order', 'Signer', 'Role', 'Balance', 'Status'], rows),
        ]),
        const SizedBox(height: 8),
        if (debts.isEmpty)
          Padding(padding: const EdgeInsets.all(16), child: Center(child: Text(t('Hakuna bili zilizosainiwa.', 'No signed bills recorded.'), style: const TextStyle(color: _R.muted))))
        else
          for (final d in debts)
            ListTile(
              dense: true,
              leading: CircleAvatar(backgroundColor: d['released'] == true ? _R.emeraldTint : _R.amberTint, child: Icon(Icons.draw_rounded, size: 17, color: d['released'] == true ? _R.emerald : _R.amber)),
              title: Text('${d['signerName']} (${d['signerRole']}) · ${d['orderNumber']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
              subtitle: Text('${d['reason']}', style: const TextStyle(fontSize: 11.5)),
              trailing: d['released'] == true
                  ? Text(t('Imelipwa', 'Settled'), style: const TextStyle(color: _R.emerald, fontWeight: FontWeight.w800))
                  : Row(mainAxisSize: MainAxisSize.min, children: [
                      Text('TZS ${money((d['balanceTzs'] as num?) ?? 0)}', style: const TextStyle(color: _R.amber, fontWeight: FontWeight.w900)),
                      const SizedBox(width: 8),
                      FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: _R.emerald, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6)),
                        onPressed: () => _receiveDebtDialog(Map<String, dynamic>.from(d)),
                        child: Text(t('Pokea Deni', 'Receive Debt'), style: const TextStyle(fontSize: 11.5)),
                      ),
                    ]),
            ),
      ])),
      const SizedBox(height: 14),
      _card(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(t('Kumbukumbu ya Matukio (Activity Log)', 'Audit Activity Log'), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        if (logs.isEmpty)
          Padding(padding: const EdgeInsets.all(14), child: Center(child: Text(t('Hakuna matukio bado.', 'No audit entries yet.'), style: const TextStyle(color: _R.muted))))
        else
          for (final l in logs.take(40))
            ListTile(
              dense: true,
              leading: const Icon(Icons.verified_user_outlined, size: 17, color: _R.blue),
              title: Text('${l['action']} · ${l['actorName']} (${l['actorEmployeeCode']})', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              subtitle: Text('${l['resource']} · ${l['timestamp']}', style: const TextStyle(fontSize: 10.5, color: _R.muted)),
            ),
      ])),
    ]);
  }
}
