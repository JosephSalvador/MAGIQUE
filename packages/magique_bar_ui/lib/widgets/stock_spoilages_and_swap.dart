import 'package:flutter/material.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_hardware/services/bar_bill.dart';
import 'reference_pos_style.dart';

/// Modern Spoilages & Breakages recording tab for Storekeeper Desk.
class StockSpoilagesPanel extends StatefulWidget {
  final BarWorkspaceSnapshot snapshot;
  final bool sw;
  final bool canApproveStock;
  final Future<void> Function() refresh;
  final void Function(String message, {bool isError}) notify;

  const StockSpoilagesPanel({
    super.key,
    required this.snapshot,
    required this.sw,
    this.canApproveStock = false,
    required this.refresh,
    required this.notify,
  });

  @override
  State<StockSpoilagesPanel> createState() => _StockSpoilagesPanelState();
}

class _StockSpoilagesPanelState extends State<StockSpoilagesPanel> {
  String? _stationId;
  String? _productId;
  final _qtyCtrl = TextEditingController(text: '1');
  final _reasonCtrl = TextEditingController(text: 'Broken Bottle');
  bool _busy = false;
  final List<({String stationId, String productId, String name, int qty, String reason, double unitCost})> _batch = [];

  static const _reasons = ['Broken Bottle', 'Spillage', 'Expired', 'Damaged Crate'];
  String t(String a, String b) => widget.sw ? a : b;

  @override
  void initState() {
    super.initState();
    _stationId = widget.snapshot.stations.firstOrNull?.id;
    _productId = widget.snapshot.products.firstOrNull?.id;
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _reasonCtrl.dispose();
    super.dispose();
  }

  void _addLine() {
    final st = _stationId;
    final p = widget.snapshot.products.where((x) => x.id == _productId).firstOrNull;
    final qty = int.tryParse(_qtyCtrl.text.trim()) ?? 0;
    if (st == null || p == null || qty <= 0) {
      widget.notify(t('Chagua kaunta, bidhaa na idadi sahihi.', 'Select counter, product and valid quantity.'), isError: true);
      return;
    }
    setState(() {
      _batch.add((stationId: st, productId: p.id, name: p.name, qty: qty, reason: _reasonCtrl.text.trim().isEmpty ? 'Broken Bottle' : _reasonCtrl.text.trim(), unitCost: p.costPriceTzs.toDouble()));
      _qtyCtrl.text = '1';
    });
  }

  Future<void> _submitBatch() async {
    if (_batch.isEmpty) return;
    setState(() => _busy = true);
    int okCount = 0;
    for (final line in _batch) {
      final res = await ApiService.reportBarBreakage(
        barStationId: line.stationId,
        barProductId: line.productId,
        quantity: line.qty,
        reason: line.reason,
      );
      if (res['success'] == true) {
        okCount++;
      } else {
        widget.notify('${line.name}: ${res['error'] ?? 'Failed'}', isError: true);
      }
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (okCount > 0) _batch.clear();
    });
    if (okCount > 0) {
      widget.notify(t('Matukio $okCount ya uharibifu yamerekodiwa.', '$okCount spoilage incident(s) recorded.'));
      await widget.refresh();
    }
  }

  Future<void> _reviewBreakage(BarBreakageModel b, bool approve) async {
    final pinCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Text(approve ? t('Idhinisha Uharibifu', 'Approve Breakage') : t('Kataa Uharibifu', 'Reject Breakage')),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('${b.quantity}x ${b.productName} · ${b.reason}', style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          TextField(
            controller: pinCtrl,
            obscureText: true,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: t('PIN ya Meneja', 'Manager PIN')),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('Ghairi', 'Cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: approve ? ReferencePos.green : ReferencePos.red),
            onPressed: () => Navigator.pop(ctx, pinCtrl.text.trim().length >= 4),
            child: Text(approve ? t('Idhinisha', 'Approve') : t('Kataa', 'Reject')),
          ),
        ],
      ),
    );
    if (ok == true) {
      final res = await ApiService.reviewBarBreakage(breakageId: b.id, approve: approve, pin: pinCtrl.text.trim());
      if (mounted) {
        if (res['success'] == true) {
          widget.notify(approve ? t('Uharibifu umeidhinishwa.', 'Breakage approved.') : t('Uharibifu umekataliwa.', 'Breakage rejected.'));
          await widget.refresh();
        } else {
          widget.notify((res['error'] ?? 'Review failed').toString(), isError: true);
        }
      }
    }
    pinCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final totalLoss = _batch.fold<double>(0, (s, l) => s + l.qty * l.unitCost);
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(
        flex: 6,
        child: ReferencePos.card(Padding(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t('Rekodi Uharibifu / Breakages', 'Record Spoilages & Breakages'),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: ReferencePos.navy)),
            const SizedBox(height: 14),
            Wrap(spacing: 12, runSpacing: 12, children: [
              SizedBox(
                width: 210,
                child: DropdownButtonFormField<String>(
                  initialValue: _stationId,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: t('Kaunta', 'Counter')),
                  items: [for (final s in widget.snapshot.stations) DropdownMenuItem(value: s.id, child: Text(s.name))],
                  onChanged: (v) => setState(() => _stationId = v),
                ),
              ),
              SizedBox(
                width: 260,
                child: DropdownButtonFormField<String>(
                  initialValue: _productId,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: t('Bidhaa', 'Product')),
                  items: [for (final p in widget.snapshot.products) DropdownMenuItem(value: p.id, child: Text(p.name, overflow: TextOverflow.ellipsis))],
                  onChanged: (v) => setState(() => _productId = v),
                ),
              ),
              SizedBox(
                width: 90,
                child: TextField(
                  controller: _qtyCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: t('Idadi', 'Qty')),
                ),
              ),
            ]),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final r in _reasons)
                ChoiceChip(
                  label: Text(r),
                  selected: _reasonCtrl.text == r,
                  selectedColor: const Color(0xFFFEF2F2),
                  onSelected: (_) => setState(() => _reasonCtrl.text = r),
                ),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: TextField(controller: _reasonCtrl, decoration: InputDecoration(labelText: t('Sababu', 'Reason / Note')))),
              const SizedBox(width: 10),
              OutlinedButton.icon(onPressed: _busy ? null : _addLine, icon: const Icon(Icons.add), label: Text(t('Ongeza', 'Add to Batch'))),
            ]),
            const SizedBox(height: 14),
            if (_batch.isNotEmpty) ...[
              for (var i = 0; i < _batch.length; i++)
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.broken_image_outlined, color: ReferencePos.red, size: 18),
                  title: Text('${_batch[i].qty}x ${_batch[i].name}', style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(_batch[i].reason),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text('TZS ${BarBill.money(_batch[i].qty * _batch[i].unitCost)}', style: const TextStyle(fontWeight: FontWeight.w800, color: ReferencePos.red)),
                    IconButton(onPressed: () => setState(() => _batch.removeAt(i)), icon: const Icon(Icons.delete_outline, size: 18)),
                  ]),
                ),
              const Divider(),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text('${t('Hasara ya Gharama', 'Total Cost Loss')}: TZS ${BarBill.money(totalLoss)}',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: ReferencePos.red)),
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: ReferencePos.red),
                  onPressed: _busy ? null : _submitBatch,
                  icon: const Icon(Icons.check),
                  label: Text(_busy ? '...' : t('Rekodi Uharibifu', 'Record Spoilages')),
                ),
              ]),
            ],
          ]),
        )),
      ),
      const SizedBox(width: 14),
      Expanded(
        flex: 4,
        child: ReferencePos.card(Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t('Matukio ya Leo', "Today's Recorded Incidents"),
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: ReferencePos.navy)),
            const SizedBox(height: 10),
            if (widget.snapshot.breakages.isEmpty)
              Padding(padding: const EdgeInsets.all(16), child: Text(t('Hakuna matukio bado.', 'No breakage incidents recorded.'), style: const TextStyle(color: ReferencePos.muted)))
            else
              for (final b in widget.snapshot.breakages.take(15))
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: b.status == 'Pending' ? const Color(0xFFFFFBEB) : ReferencePos.background,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: b.status == 'Pending' ? const Color(0xFFFCD34D) : ReferencePos.border),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      const Icon(Icons.warning_amber_rounded, color: ReferencePos.red, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${b.quantity}x ${b.productName}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                          Text('${b.stationName} · ${b.reason} · ${b.status}', style: const TextStyle(fontSize: 11, color: ReferencePos.muted)),
                        ]),
                      ),
                      Text('TZS ${BarBill.money(b.costImpactTzs)}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: ReferencePos.red)),
                    ]),
                    if (b.status == 'Pending') ...[
                      const SizedBox(height: 6),
                      if (widget.canApproveStock)
                        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                          OutlinedButton(
                            onPressed: () => _reviewBreakage(b, false),
                            child: Text(t('Kataa', 'Reject'), style: const TextStyle(fontSize: 11, color: ReferencePos.red)),
                          ),
                          const SizedBox(width: 6),
                          FilledButton(
                            style: FilledButton.styleFrom(backgroundColor: ReferencePos.green, padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4)),
                            onPressed: () => _reviewBreakage(b, true),
                            child: Text(t('Idhinisha (PIN)', 'Approve (PIN)'), style: const TextStyle(fontSize: 11)),
                          ),
                        ])
                      else
                        Text(t('Inasubiri idhini ya Meneja', 'Pending Manager Approval'),
                            style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFFB45309))),
                    ],
                  ]),
                ),
          ]),
        )),
      ),
    ]);
  }
}

/// Modern Sales Swap tab (atomically corrects wrongly punched order items & stock).
class StockSalesSwapPanel extends StatefulWidget {
  final BarWorkspaceSnapshot snapshot;
  final bool sw;
  final Future<void> Function() refresh;
  final void Function(String message, {bool isError}) notify;

  const StockSalesSwapPanel({
    super.key,
    required this.snapshot,
    required this.sw,
    required this.refresh,
    required this.notify,
  });

  @override
  State<StockSalesSwapPanel> createState() => _StockSalesSwapPanelState();
}

class _StockSalesSwapPanelState extends State<StockSalesSwapPanel> {
  String? _stationId;
  String? _fromProductId;
  String? _toProductId;
  final _reasonCtrl = TextEditingController();
  final _pinCtrl = TextEditingController();
  bool _loading = false;
  bool _swapping = false;
  List<Map<String, dynamic>> _candidates = [];
  List<Map<String, dynamic>> _smartMatches = [];
  final Set<String> _selectedIds = {};

  String t(String a, String b) => widget.sw ? a : b;

  @override
  void initState() {
    super.initState();
    _stationId = widget.snapshot.stations.firstOrNull?.id;
    _fromProductId = widget.snapshot.products.firstOrNull?.id;
    if (widget.snapshot.products.length > 1) {
      _toProductId = widget.snapshot.products[1].id;
    }
  }

  @override
  void dispose() {
    _reasonCtrl.dispose();
    _pinCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadCandidates() async {
    final unit = widget.snapshot.businessUnitId;
    if (unit == null || unit.isEmpty) return;
    setState(() => _loading = true);
    final res = await ApiService.getSalesSwapCandidates(
      businessUnitId: unit,
      stationId: _stationId,
      fromProductId: _fromProductId,
      fromUtc: DateTime.now().toUtc().subtract(const Duration(hours: 36)),
      toUtc: DateTime.now().toUtc().add(const Duration(minutes: 10)),
    );
    if (!mounted) return;
    if (res['error'] != null) {
      setState(() => _loading = false);
      widget.notify(res['error'].toString(), isError: true);
      return;
    }
    setState(() {
      _loading = false;
      _candidates = (res['items'] as List? ?? []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      _smartMatches = (res['smartMatches'] as List? ?? []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      _selectedIds.clear();
    });
  }

  Future<void> _executeSwap() async {
    final unit = widget.snapshot.businessUnitId;
    if (unit == null || _selectedIds.isEmpty || _fromProductId == null || _toProductId == null) return;
    if (_reasonCtrl.text.trim().isEmpty || _pinCtrl.text.trim().length < 4) {
      widget.notify(t('Weka sababu na PIN ya Meneja (4 digits).', 'Enter audit reason and 4-digit Manager PIN.'), isError: true);
      return;
    }
    setState(() => _swapping = true);
    final res = await ApiService.executeSalesSwap(
      businessUnitId: unit,
      stationId: _stationId,
      orderItemIds: _selectedIds.toList(),
      fromProductId: _fromProductId!,
      toProductId: _toProductId!,
      reason: _reasonCtrl.text.trim(),
      pin: _pinCtrl.text.trim(),
    );
    if (!mounted) return;
    setState(() => _swapping = false);
    if (res['success'] == true) {
      _pinCtrl.clear();
      _reasonCtrl.clear();
      widget.notify(t('Mabadiliko ya mauzo yamekamilika (${res['reference']}).', 'Sales swapped cleanly (${res['reference']}).'));
      await widget.refresh();
      await _loadCandidates();
    } else {
      widget.notify((res['error'] ?? 'Swap failed').toString(), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ReferencePos.card(Padding(
      padding: const EdgeInsets.all(18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(t('Sales Swap — Rekebisha Bidhaa Iliyokosewa Kuuza', 'Sales Swap — Correct Wrongly Punched Sales'),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: ReferencePos.navy)),
        const SizedBox(height: 12),
        Wrap(spacing: 12, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
          SizedBox(
            width: 200,
            child: DropdownButtonFormField<String>(
              initialValue: _stationId,
              isExpanded: true,
              decoration: InputDecoration(labelText: t('Eneo / Kaunta', 'Location')),
              items: [for (final s in widget.snapshot.stations) DropdownMenuItem(value: s.id, child: Text(s.name))],
              onChanged: (v) => setState(() => _stationId = v),
            ),
          ),
          SizedBox(
            width: 250,
            child: DropdownButtonFormField<String>(
              initialValue: _fromProductId,
              isExpanded: true,
              decoration: InputDecoration(labelText: t('Iliyouzwa Kimakosa', 'Sales Punched As')),
              items: [for (final p in widget.snapshot.products) DropdownMenuItem(value: p.id, child: Text(p.name, overflow: TextOverflow.ellipsis))],
              onChanged: (v) => setState(() => _fromProductId = v),
            ),
          ),
          const Icon(Icons.swap_horiz_rounded, color: ReferencePos.blue),
          SizedBox(
            width: 250,
            child: DropdownButtonFormField<String>(
              initialValue: _toProductId,
              isExpanded: true,
              decoration: InputDecoration(labelText: t('Badilisha na Bidhaa Halisi', 'Exchange With')),
              items: [for (final p in widget.snapshot.products) DropdownMenuItem(value: p.id, child: Text(p.name, overflow: TextOverflow.ellipsis))],
              onChanged: (v) => setState(() => _toProductId = v),
            ),
          ),
          FilledButton.icon(
            onPressed: _loading ? null : _loadCandidates,
            icon: const Icon(Icons.search_rounded, size: 16),
            label: Text(_loading ? '...' : t('Pakia Mauzo', 'Load Sales')),
          ),
        ]),
        if (_smartMatches.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(spacing: 6, runSpacing: 6, children: [
            Text(t('Mapendekezo: ', 'Smart Matches: '), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: ReferencePos.muted)),
            for (final m in _smartMatches.take(5))
              ActionChip(
                label: Text('${m['name']} (${BarBill.money((m['priceTzs'] as num?) ?? 0)})', style: const TextStyle(fontSize: 11.5)),
                onPressed: () => setState(() => _toProductId = m['id']?.toString()),
              ),
          ]),
        ],
        const SizedBox(height: 14),
        if (_candidates.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(color: ReferencePos.background, borderRadius: BorderRadius.circular(10)),
            child: Center(child: Text(t('Chagua bidhaa iliyokosewa kisha bonyeza "Pakia Mauzo".', 'Select the wrongly punched item and click "Load Sales".'), style: const TextStyle(color: ReferencePos.muted))),
          )
        else ...[
          for (final c in _candidates)
            CheckboxListTile(
              dense: true,
              value: _selectedIds.contains(c['orderItemId']?.toString()),
              onChanged: (v) {
                final id = c['orderItemId']?.toString() ?? '';
                setState(() => v == true ? _selectedIds.add(id) : _selectedIds.remove(id));
              },
              title: Text('${c['orderNumber']} · ${c['tableLabel']} · ${c['quantity']}x ${c['itemName']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              subtitle: Text('${c['waiterName']} · TZS ${BarBill.money((c['lineTotalTzs'] as num?) ?? 0)}', style: const TextStyle(fontSize: 11.5)),
            ),
          const Divider(height: 20),
          Wrap(spacing: 12, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
            SizedBox(width: 320, child: TextField(controller: _reasonCtrl, decoration: InputDecoration(labelText: t('Sababu ya Ukaguzi (Audit Note)', 'Audit Note')))),
            SizedBox(width: 140, child: TextField(controller: _pinCtrl, obscureText: true, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: t('PIN ya Meneja', 'Manager PIN')))),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: ReferencePos.blue),
              onPressed: _swapping || _selectedIds.isEmpty ? null : _executeSwap,
              icon: const Icon(Icons.swap_horiz_rounded),
              label: Text(_swapping ? '...' : t('Thibitisha Mabadiliko', 'Confirm Exchange')),
            ),
          ]),
        ],
      ]),
    ));
  }
}
