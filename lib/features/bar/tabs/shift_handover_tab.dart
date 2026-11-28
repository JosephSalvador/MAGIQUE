import 'package:flutter/material.dart';
import '../../../core/services/api_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens/design_tokens.dart';
import '../bar_models.dart';
import '../bar_ui_kit.dart';

class _BlindLineState {
  final TextEditingController sealedCtrl = TextEditingController();
  final TextEditingController emptyCtrl = TextEditingController(text: '0');
  final TextEditingController gramsCtrl = TextEditingController();
  bool useGramScale = false;
  double sliderFraction = 0.0;

  void dispose() {
    sealedCtrl.dispose();
    emptyCtrl.dispose();
    gramsCtrl.dispose();
  }
}

/// Tab 2: Minimalist Classic Blind Shift Handover (Visual Bottle Slider OR Digital Scale) & Breakage Control
class ShiftHandoverTab extends StatefulWidget {
  final BarWorkspaceSnapshot snapshot;
  final bool isSwahili;
  final bool canApproveBreakage;
  final Future<void> Function() onRefresh;
  final void Function(String message, {bool isError}) onNotify;

  const ShiftHandoverTab({
    super.key,
    required this.snapshot,
    required this.isSwahili,
    required this.canApproveBreakage,
    required this.onRefresh,
    required this.onNotify,
  });

  @override
  State<ShiftHandoverTab> createState() => _ShiftHandoverTabState();
}

class _ShiftHandoverTabState extends State<ShiftHandoverTab> {
  String? _selectedStationId;
  final Map<String, _BlindLineState> _inputs = {};
  final TextEditingController _incomingStaffCtrl = TextEditingController();
  Map<String, dynamic>? _lastUnmaskedResult;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _initStation();
  }

  @override
  void didUpdateWidget(covariant ShiftHandoverTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    _initStation();
  }

  void _initStation() {
    final stockStations = widget.snapshot.stations.where((s) => s.tracksStock).toList();
    if (_selectedStationId == null && stockStations.isNotEmpty) {
      _selectedStationId = stockStations.first.id;
    }
    for (final p in widget.snapshot.products) {
      _inputs.putIfAbsent(p.id, () => _BlindLineState());
    }
  }

  @override
  void dispose() {
    for (final s in _inputs.values) {
      s.dispose();
    }
    _incomingStaffCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitBlindHandover(List<BarCatalogItem> stationItems) async {
    if (_selectedStationId == null || stationItems.isEmpty || _submitting) return;
    final sw = widget.isSwahili;

    final lines = <Map<String, dynamic>>[];
    for (final item in stationItems) {
      final st = _inputs[item.id]!;
      final sealed = int.tryParse(st.sealedCtrl.text.trim());
      if (sealed == null) continue;
      final empties = int.tryParse(st.emptyCtrl.text.trim()) ?? 0;

      String method = 'None';
      double? visualFrac;
      int? grams;
      if (item.isBottleAndTot) {
        if (st.useGramScale && item.supportsScale) {
          method = 'GramScale';
          grams = int.tryParse(st.gramsCtrl.text.trim());
        } else {
          method = 'VisualSlider';
          visualFrac = st.sliderFraction;
        }
      }

      lines.add({
        'barProductId': item.id,
        'countedSealedUnits': sealed,
        'countedEmptyBottles': empties,
        'measureMethod': method,
        if (visualFrac != null) 'visualOpenFraction': visualFrac,
        if (grams != null) 'openBottleGrams': grams,
      });
    }

    if (lines.isEmpty) {
      widget.onNotify(sw ? 'Ingiza angalau idadi ya bidhaa moja.' : 'Enter at least one counted item first.', isError: true);
      return;
    }

    final pin = await BarClassic.promptPin(
      context,
      title: sw ? 'PIN ya Kufunga Shift (Blind Handover)' : 'Seal Blind Shift Handover (PIN)',
      subtitle: sw ? 'Hesabu inayotarajiwa itafunuliwa baada ya PIN.' : 'Theoretical balances will unmask immediately after PIN verification.',
      isSwahili: sw,
    );
    if (pin == null) return;

    setState(() => _submitting = true);
    final res = await ApiService.completeBarShiftHandover(
      barStationId: _selectedStationId!,
      lines: lines,
      incomingStaffName: _incomingStaffCtrl.text.trim().isEmpty ? null : _incomingStaffCtrl.text.trim(),
      pin: pin,
    );
    if (!mounted) return;
    setState(() => _submitting = false);

    if (res['success'] == true) {
      setState(() {
        _lastUnmaskedResult = res['data'] as Map<String, dynamic>?;
        for (final item in stationItems) {
          _inputs[item.id]?.sealedCtrl.clear();
          _inputs[item.id]?.gramsCtrl.clear();
        }
      });
      await widget.onRefresh();
      widget.onNotify(sw ? 'Makabidhiano ya shift yamekamilika.' : 'Blind shift handover sealed & reconciled.');
    } else {
      widget.onNotify(res['error']?.toString() ?? 'Handover failed', isError: true);
    }
  }

  Future<void> _reportBreakageDialog(List<BarCatalogItem> stationItems) async {
    if (_selectedStationId == null || stationItems.isEmpty) return;
    final sw = widget.isSwahili;
    String selectedProductId = stationItems.first.id;
    final qtyCtrl = TextEditingController(text: '1');
    final reasonCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => AlertDialog(
          backgroundColor: BarClassic.surface,
          title: Text(sw ? 'Ripoti Chupa Iliyovunjika' : 'Report Breakage / Spillage', style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800)),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: selectedProductId,
                  isExpanded: true,
                  items: stationItems.map((p) => DropdownMenuItem(value: p.id, child: Text(p.name, overflow: TextOverflow.ellipsis))).toList(),
                  onChanged: (v) {
                    if (v != null) setModal(() => selectedProductId = v);
                  },
                  decoration: InputDecoration(labelText: sw ? 'Bidhaa' : 'Product', isDense: true, border: OutlineInputBorder(borderRadius: AppRadius.radiusSm)),
                ),
                const SizedBox(height: 10),
                TextField(controller: qtyCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: sw ? 'Idadi' : 'Quantity', isDense: true, border: OutlineInputBorder(borderRadius: AppRadius.radiusSm))),
                const SizedBox(height: 10),
                TextField(controller: reasonCtrl, decoration: InputDecoration(labelText: sw ? 'Maelezo / Sababu' : 'Incident Reason', isDense: true, border: OutlineInputBorder(borderRadius: AppRadius.radiusSm))),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(sw ? 'Ghairi' : 'Cancel')),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, reasonCtrl.text.trim().isNotEmpty),
              style: ElevatedButton.styleFrom(backgroundColor: BarClassic.ink, foregroundColor: Colors.white, elevation: 0),
              child: Text(sw ? 'Tuma Ripoti' : 'Submit Report'),
            ),
          ],
        ),
      ),
    );

    if (ok == true) {
      final res = await ApiService.reportBarBreakage(
        barStationId: _selectedStationId!,
        barProductId: selectedProductId,
        quantity: int.tryParse(qtyCtrl.text.trim()) ?? 1,
        reason: reasonCtrl.text.trim(),
      );
      if (res['success'] == true) {
        await widget.onRefresh();
        widget.onNotify(sw ? 'Ripoti ya kuvunjika imetumwa kwa Meneja.' : 'Breakage logged — awaiting Manager PIN approval.');
      } else {
        widget.onNotify(res['error']?.toString() ?? 'Breakage failed', isError: true);
      }
    }
    qtyCtrl.dispose();
    reasonCtrl.dispose();
  }

  Future<void> _reviewBreakage(BarBreakageModel b, bool approve) async {
    final sw = widget.isSwahili;
    final pin = await BarClassic.promptPin(
      context,
      title: approve ? (sw ? 'Idhinisha Breakage' : 'Approve Breakage') : (sw ? 'Kataa Breakage' : 'Reject Breakage'),
      subtitle: '${b.quantity}x ${b.productName} · ${b.reason}',
      isSwahili: sw,
    );
    if (pin == null) return;
    final res = await ApiService.reviewBarBreakage(breakageId: b.id, approve: approve, pin: pin);
    if (res['success'] == true) {
      await widget.onRefresh();
      widget.onNotify(approve ? (sw ? 'Breakage imeidhinishwa.' : 'Breakage approved.') : (sw ? 'Breakage imekataliwa.' : 'Breakage rejected.'));
    } else {
      widget.onNotify(res['error']?.toString() ?? 'Review failed', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;
    final stockStations = widget.snapshot.stations.where((s) => s.tracksStock).toList();
    final stationItems = widget.snapshot.products.where((p) => p.defaultStationId == _selectedStationId && !p.isPortion).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Station Selector + Action Header
        BarClassic.card(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 10,
                runSpacing: 8,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: stockStations.map((s) {
                      final active = _selectedStationId == s.id;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: InkWell(
                          onTap: () => setState(() {
                            _selectedStationId = s.id;
                            _lastUnmaskedResult = null;
                          }),
                          borderRadius: BorderRadius.circular(5),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                            decoration: BoxDecoration(
                              color: active ? BarClassic.ink : BarClassic.subtleSurface,
                              borderRadius: BorderRadius.circular(5),
                              border: Border.all(color: active ? BarClassic.ink : BarClassic.border),
                            ),
                            child: Text(s.name, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: active ? Colors.white : BarClassic.ink)),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _reportBreakageDialog(stationItems),
                    style: OutlinedButton.styleFrom(side: const BorderSide(color: BarClassic.border)),
                    icon: const Icon(Icons.broken_image_outlined, size: 15, color: BarClassic.ink),
                    label: Text(sw ? 'Ripoti Breakage' : 'Log Breakage', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: BarClassic.ink)),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  BarClassic.tag(sw ? 'HESABU YA SIRI · EXPECTED: ???' : 'BLIND COUNT · EXPECTED HIDDEN', bg: BarClassic.subtleSurface, fg: BarClassic.ink),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _incomingStaffCtrl,
                      style: const TextStyle(fontSize: 12),
                      decoration: InputDecoration(
                        hintText: sw ? 'Jina la anayepokea shift (Incoming Bartender)' : 'Incoming custodian name (optional)',
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        border: OutlineInputBorder(borderRadius: AppRadius.radiusSm, borderSide: const BorderSide(color: BarClassic.border)),
                      ),
                    ),
                  ),
                ],
              ),
              const Divider(height: 22, color: BarClassic.border),
              if (stationItems.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: Text(
                      sw ? 'Hakuna bidhaa za stoo kwenye counter hii.' : 'No tracked stock items assigned to this station.',
                      style: const TextStyle(fontSize: 12, color: BarClassic.muted),
                    ),
                  ),
                )
              else
                ...stationItems.map((item) => _blindItemRow(item, sw)),
              const SizedBox(height: 14),
              Align(
                alignment: Alignment.centerRight,
                child: ElevatedButton(
                  onPressed: _submitting ? null : () => _submitBlindHandover(stationItems),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: BarClassic.ink,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: AppRadius.radiusSm),
                  ),
                  child: Text(
                    _submitting ? '...' : (sw ? 'Funga Shift & Funua Hesabu (PIN)' : 'Seal Blind Handover & Unmask (PIN)'),
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),

        // Instant Unmasked Handover Result
        if (_lastUnmaskedResult != null) ...[
          const SizedBox(height: 14),
          _buildUnmaskedResultCard(_lastUnmaskedResult!, sw),
        ],

        // Breakage Log
        if (widget.snapshot.breakages.isNotEmpty) ...[
          const SizedBox(height: 14),
          BarClassic.card(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BarClassic.sectionLabel(sw ? 'Kumbukumbu za Kuvunjika (Breakages)' : 'Breakage & Spillage Ledger'),
                ...widget.snapshot.breakages.map((b) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          BarClassic.tag(
                            b.status,
                            bg: b.status == 'Approved'
                                ? AppColors.successBg
                                : b.status == 'Rejected'
                                    ? AppColors.dangerBg
                                    : AppColors.warningBg,
                            fg: b.status == 'Approved'
                                ? AppColors.successGreen
                                : b.status == 'Rejected'
                                    ? AppColors.dangerRed
                                    : AppColors.warningAmber,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${b.breakageCode} · ${b.quantity}x ${b.productName} (${b.stationName}) — ${b.reason}',
                              style: const TextStyle(fontSize: 12.5, color: BarClassic.ink),
                            ),
                          ),
                          Text(BarClassic.tzs(b.costImpactTzs), style: AppTypography.tabularStyle(fontSize: 12, color: BarClassic.muted)),
                          if (widget.canApproveBreakage && b.status == 'Pending') ...[
                            const SizedBox(width: 8),
                            TextButton(onPressed: () => _reviewBreakage(b, false), child: Text(sw ? 'Kataa' : 'Reject', style: const TextStyle(color: AppColors.dangerRed, fontSize: 11.5))),
                            ElevatedButton(
                              onPressed: () => _reviewBreakage(b, true),
                              style: ElevatedButton.styleFrom(backgroundColor: BarClassic.ink, foregroundColor: Colors.white, elevation: 0, padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5)),
                              child: Text(sw ? 'Idhinisha' : 'Approve', style: const TextStyle(fontSize: 11.5)),
                            ),
                          ],
                        ],
                      ),
                    )),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _blindItemRow(BarCatalogItem item, bool sw) {
    final st = _inputs.putIfAbsent(item.id, () => _BlindLineState());

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9)))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: BarClassic.ink)),
                    Text(
                      item.isBottleAndTot
                          ? '${item.code} · ${item.totsPerBottle} tots/btl · Tol ±${item.pourToleranceTots.toStringAsFixed(0)} tots'
                          : '${item.code} · ${item.unitType}',
                      style: const TextStyle(fontSize: 11, color: BarClassic.muted),
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: 96,
                child: TextField(
                  controller: st.sealedCtrl,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  style: AppTypography.tabularStyle(fontSize: 13),
                  decoration: InputDecoration(
                    labelText: sw ? 'Zilizofungwa' : 'Sealed',
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                    border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 82,
                child: TextField(
                  controller: st.emptyCtrl,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  style: AppTypography.tabularStyle(fontSize: 13),
                  decoration: InputDecoration(
                    labelText: sw ? 'Tupu' : 'Empties',
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                    border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
                  ),
                ),
              ),
            ],
          ),
          // Open Spirit Bottle measurement: Visual Bottle Slider OR Digital Kitchen Scale (grams)
          if (item.isBottleAndTot) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Text(sw ? 'Chupa Iliyo Wazi:' : 'Open Bottle:', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: BarClassic.muted)),
                const SizedBox(width: 8),
                if (item.supportsScale) ...[
                  ChoiceChip(
                    label: Text(sw ? 'Macho (Slider)' : 'Visual Slider', style: const TextStyle(fontSize: 11)),
                    selected: !st.useGramScale,
                    onSelected: (_) => setState(() => st.useGramScale = false),
                  ),
                  const SizedBox(width: 6),
                  ChoiceChip(
                    label: Text(sw ? 'Mizani (g)' : 'Scale (g)', style: const TextStyle(fontSize: 11)),
                    selected: st.useGramScale,
                    onSelected: (_) => setState(() => st.useGramScale = true),
                  ),
                  const SizedBox(width: 12),
                ],
                if (st.useGramScale && item.supportsScale)
                  SizedBox(
                    width: 150,
                    child: TextField(
                      controller: st.gramsCtrl,
                      keyboardType: TextInputType.number,
                      style: AppTypography.tabularStyle(fontSize: 12.5),
                      decoration: InputDecoration(
                        hintText: '${item.emptyBottleWeightGrams}–${item.fullBottleWeightGrams}g',
                        suffixText: 'g',
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                        border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
                      ),
                    ),
                  )
                else
                  Expanded(
                    child: Row(
                      children: [
                        Expanded(
                          child: Slider(
                            value: st.sliderFraction,
                            min: 0.0,
                            max: 1.0,
                            divisions: 10,
                            activeColor: BarClassic.ink,
                            inactiveColor: BarClassic.border,
                            onChanged: (v) => setState(() => st.sliderFraction = double.parse(v.toStringAsFixed(1))),
                          ),
                        ),
                        SizedBox(
                          width: 62,
                          child: Text(
                            '${(st.sliderFraction * 100).round()}%',
                            textAlign: TextAlign.right,
                            style: AppTypography.tabularStyle(fontSize: 12, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildUnmaskedResultCard(Map<String, dynamic> data, bool sw) {
    final status = (data['status'] ?? '').toString();
    final isClean = status == 'ClosedClean';
    final costLoss = (data['totalVarianceCostTzs'] as num?)?.toDouble() ?? 0;
    final retailLoss = (data['totalVarianceRetailTzs'] as num?)?.toDouble() ?? 0;
    final lines = (data['lines'] as List<dynamic>?) ?? [];

    return BarClassic.card(
      padding: const EdgeInsets.all(16),
      color: isClean ? AppColors.successBg : AppColors.dangerBg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${data['shiftCode']} · ${isClean ? (sw ? 'SHIFT SAFI' : 'CLEAN CLOSURE') : (sw ? 'UPUNGUFU UMEGUNDULIKA' : 'SHORTAGE DETECTED')}',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: isClean ? AppColors.successGreen : AppColors.dangerRed),
              ),
              if (!isClean)
                Text(
                  'Cost: ${BarClassic.tzs(costLoss)} · Retail: ${BarClassic.tzs(retailLoss)}',
                  style: AppTypography.tabularStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppColors.dangerRed),
                ),
            ],
          ),
          const SizedBox(height: 8),
          ...lines.map((l) {
            final m = l as Map<String, dynamic>;
            final v = (m['varianceUnits'] as num?)?.toDouble() ?? 0;
            final tol = m['withinTolerance'] == true;
            return Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '${m['productName']}: Expected ${m['expectedSealedUnits']} (+${((m['expectedOpenFraction'] as num? ?? 0) * 100).round()}%)  vs  Counted ${m['countedSealedUnits']} (+${((m['countedOpenFraction'] as num? ?? 0) * 100).round()}%)  →  Δ ${v.toStringAsFixed(2)} ${tol ? '(OK)' : '(FLAGGED)'}',
                style: const TextStyle(fontSize: 12, color: BarClassic.ink),
              ),
            );
          }),
        ],
      ),
    );
  }
}
