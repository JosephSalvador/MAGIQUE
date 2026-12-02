import 'package:flutter/material.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';
import 'package:magique_core/core/models/bar_models.dart';
import '../bar_ui_kit.dart';
import '../widgets/bottle_level_slider.dart';
import '../widgets/shift_opening_banner.dart';
import '../widgets/shift_unmasked_card.dart';
import '../widgets/breakage_dialog.dart';

class _BlindLineState {
  final TextEditingController sealedCtrl = TextEditingController();
  final TextEditingController emptyCtrl = TextEditingController(text: '0');
  double sliderFraction = 0.0;

  void dispose() {
    sealedCtrl.dispose();
    emptyCtrl.dispose();
  }
}

enum ShiftAuditMode { open, close }

/// Dedicated Bar Shift Management View (either Shift Opening OR Blind Closing + Breakage, never both as tabs).
class ShiftHandoverTab extends StatefulWidget {
  final BarWorkspaceSnapshot snapshot;
  final ShiftAuditMode mode;
  final bool isSwahili;
  final bool canApproveBreakage;
  final Future<void> Function() onRefresh;
  final void Function(String message, {bool isError}) onNotify;

  const ShiftHandoverTab({
    super.key,
    required this.snapshot,
    this.mode = ShiftAuditMode.open,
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
  final TextEditingController _openingCashFloatCtrl = TextEditingController(text: '50000');
  Map<String, dynamic>? _lastUnmaskedResult;
  Map<String, dynamic>? _lastOpeningResult;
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
    _openingCashFloatCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitShiftOpening(List<BarCatalogItem> stationItems) async {
    if (_selectedStationId == null || _submitting) return;
    final sw = widget.isSwahili;
    final floatAmt = double.tryParse(_openingCashFloatCtrl.text.replaceAll(',', '').trim()) ?? 0;

    final lines = <Map<String, dynamic>>[];
    for (final item in stationItems) {
      final st = _inputs[item.id]!;
      final sealed = int.tryParse(st.sealedCtrl.text.trim());
      if (sealed == null) continue;

      lines.add({
        'barProductId': item.id,
        'countedSealedUnits': sealed,
        if (item.isBottleAndTot) 'visualOpenFraction': st.sliderFraction,
      });
    }

    final pin = await BarClassic.promptPin(
      context,
      title: sw ? 'PIN ya Kuanza Zamu (Opening Entry)' : 'Verify Opening Custodian PIN',
      subtitle: sw
          ? 'Kagua hesabu za stoo na chenji ya droo kabla ya kuanza kuhudumia.'
          : 'Reconcile starting float and counter stock before servicing.',
      isSwahili: sw,
    );
    if (pin == null) return;

    setState(() => _submitting = true);
    final res = await ApiService.openBarShift(
      barStationId: _selectedStationId!,
      openingCashFloatTzs: floatAmt,
      lines: lines,
      pin: pin,
    );
    if (!mounted) return;
    setState(() => _submitting = false);

    if (res['success'] == true) {
      final data = res['data'] as Map<String, dynamic>?;
      setState(() {
        _lastOpeningResult = data;
      });
      await widget.onRefresh();

      final leakageUnits = (data?['overnightVarianceUnits'] as num?)?.toDouble() ?? 0;
      final leakageCost = (data?['overnightVarianceCostTzs'] as num?)?.toDouble() ?? 0;

      if (leakageCost > 0) {
        widget.onNotify(
          sw
              ? 'TAHADHARI: Upotevu wa usiku umegundulika (${leakageUnits.abs().toStringAsFixed(1)} chupa, TZS ${BarClassic.tzs(leakageCost)}).'
              : 'ALERT: Overnight leakage detected (${leakageUnits.abs().toStringAsFixed(1)} units, ${BarClassic.tzs(leakageCost)}).',
          isError: true,
        );
      } else {
        widget.onNotify(sw ? 'Shift imefunguliwa salama bila upotevu wowote.' : 'Shift opened clean. Zero overnight variance.');
      }
    } else {
      widget.onNotify(res['error']?.toString() ?? 'Opening shift failed', isError: true);
    }
  }

  Future<void> _submitBlindHandover(List<BarCatalogItem> stationItems) async {
    if (_selectedStationId == null || stationItems.isEmpty || _submitting) return;
    final sw = widget.isSwahili;

    final lines = <Map<String, dynamic>>[];
    for (final item in stationItems) {
      final st = _inputs[item.id]!;
      final sealed = int.tryParse(st.sealedCtrl.text.trim());
      if (sealed == null) continue;
      final empties = item.requiresEmptyBottleReturn ? (int.tryParse(st.emptyCtrl.text.trim()) ?? 0) : 0;

      lines.add({
        'barProductId': item.id,
        'countedSealedUnits': sealed,
        'countedEmptyBottles': empties,
        'measureMethod': item.isBottleAndTot ? 'VisualSlider' : 'None',
        if (item.isBottleAndTot) 'visualOpenFraction': st.sliderFraction,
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
        }
      });
      await widget.onRefresh();
      widget.onNotify(sw ? 'Makabidhiano ya shift yamekamilika.' : 'Blind shift handover sealed & reconciled.');
    } else {
      widget.onNotify(res['error']?.toString() ?? 'Handover failed', isError: true);
    }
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
    final isOpening = widget.mode == ShiftAuditMode.open;
    final stockStations = widget.snapshot.stations.where((s) => s.tracksStock).toList();
    final stationItems = widget.snapshot.products.where((p) => p.defaultStationId == _selectedStationId && !p.isPortion).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Station Selector + Action Header (Standardized AppColors Enterprise Card)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.cardSurface,
            borderRadius: AppRadius.radiusLg,
            border: Border.all(color: AppColors.borderLight),
            boxShadow: AppShadows.card,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: stockStations.isEmpty
                        ? Text(
                            sw ? 'Hakuna kaunta zinazofuatilia stoo bado.' : 'No stock-tracked counters configured yet.',
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                          )
                        : SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: stockStations.map((s) {
                                final active = _selectedStationId == s.id;
                                return Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: ChoiceChip(
                                    showCheckmark: false,
                                    label: Text(s.name, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                                    selected: active,
                                    onSelected: (_) => setState(() {
                                      _selectedStationId = s.id;
                                      _lastUnmaskedResult = null;
                                      _lastOpeningResult = null;
                                    }),
                                    selectedColor: AppColors.primaryBlue,
                                    labelStyle: TextStyle(color: active ? Colors.white : AppColors.textPrimary),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton.icon(
                    onPressed: stationItems.isEmpty
                        ? () => widget.onNotify(
                              sw ? 'Ongeza kinywaji kwenye kaunta hii kwanza.' : 'Add stock items to this counter before logging breakage.',
                              isError: true,
                            )
                        : () => BreakageReportDialog.show(
                              context: context,
                              stationItems: stationItems,
                              stationId: _selectedStationId ?? '',
                              isSwahili: sw,
                              onRefresh: widget.onRefresh,
                              onNotify: widget.onNotify,
                            ),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: AppColors.textPrimary,
                      side: const BorderSide(color: AppColors.borderLight),
                    ),
                    icon: const Icon(Icons.broken_image_outlined, size: 15, color: AppColors.textPrimary),
                    label: Text(sw ? 'Ripoti Breakage' : 'Log Breakage', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Parameters row depending on dedicated screen mode
              if (isOpening) ...[
                Row(
                  children: [
                    BarClassic.tag(sw ? 'UKAGUZI WA ASUBUHI / KUINGIA' : 'SHIFT TAKEOVER AUDIT', bg: AppColors.primaryBlueTint, fg: BarClassic.ink),
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 220,
                      child: TextField(
                        controller: _openingCashFloatCtrl,
                        keyboardType: TextInputType.number,
                        style: AppTypography.tabularStyle(fontSize: 13, fontWeight: FontWeight.w700),
                        decoration: InputDecoration(
                          labelText: sw ? 'Chenji ya Drooni (Float TZS)' : 'Opening Cash Float (TZS)',
                          prefixText: 'TZS ',
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          border: OutlineInputBorder(borderRadius: AppRadius.radiusSm, borderSide: const BorderSide(color: BarClassic.border)),
                        ),
                      ),
                    ),
                  ],
                ),
              ] else ...[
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
              ],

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
                ...stationItems.map((item) => _itemAuditRow(item, sw, isOpeningMode: isOpening)),

              const SizedBox(height: 14),

              Align(
                alignment: Alignment.centerRight,
                child: ElevatedButton(
                  onPressed: _submitting
                      ? null
                      : () => isOpening
                          ? _submitShiftOpening(stationItems)
                          : _submitBlindHandover(stationItems),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isOpening ? AppColors.successGreen : AppColors.primaryBlue,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: AppRadius.radiusMd),
                  ),
                  child: Text(
                    _submitting
                        ? '...'
                        : (isOpening
                            ? (sw ? 'Fungua Shift & Kagua Leakage (PIN)' : 'Open Shift & Audit Leakage (PIN)')
                            : (sw ? 'Funga Shift & Funua Hesabu (PIN)' : 'Seal Blind Handover & Unmask (PIN)')),
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),

        // Overnight Leakage Alert or Opening Confirmation
        if (_lastOpeningResult != null) ...[
          const SizedBox(height: 14),
          ShiftOpeningBanner(data: _lastOpeningResult!, isSwahili: sw),
        ],

        // Instant Unmasked Handover Result
        if (_lastUnmaskedResult != null) ...[
          const SizedBox(height: 14),
          ShiftUnmaskedResultCard(data: _lastUnmaskedResult!, isSwahili: sw),
        ],

        // Breakage Log
        if (widget.snapshot.breakages.isNotEmpty) ...[
          const SizedBox(height: 14),
          MagiqueDataTable<BarBreakageModel>(
            items: widget.snapshot.breakages,
            itemId: (b) => b.id.isNotEmpty ? b.id : b.breakageCode,
            title: sw ? 'Kumbukumbu za Kuvunjika (Breakages)' : 'Breakage & Spillage Ledger',
            isSwahili: sw,
            showDensityToggle: true,
            availablePageSizes: const [10, 20, 50],
            initialPageSize: 10,
            searchHint: sw ? 'Tafuta msimbo, bidhaa, au sababu...' : 'Search breakage code, product, or reason...',
            searchMatcher: (b, q) =>
                b.breakageCode.toLowerCase().contains(q) ||
                b.productName.toLowerCase().contains(q) ||
                b.stationName.toLowerCase().contains(q) ||
                b.reason.toLowerCase().contains(q) ||
                b.status.toLowerCase().contains(q),
            onRowTap: (b) => _showBreakageDetailDrawer(context, b, sw),
            columns: [
              MagiqueTableColumn<BarBreakageModel>(
                id: 'code_product',
                label: sw ? 'MSIMBO & BIDHAA' : 'CODE & PRODUCT',
                sortable: true,
                comparator: (a, b) => a.breakageCode.compareTo(b.breakageCode),
                cellBuilder: (ctx, b) => Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${b.breakageCode} · ${b.quantity}x ${b.productName}',
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: BarClassic.ink),
                    ),
                    Text(
                      '${b.stationName} — ${b.reason}',
                      style: const TextStyle(fontSize: 11, color: BarClassic.muted),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              MagiqueTableColumn<BarBreakageModel>(
                id: 'status',
                label: sw ? 'HALI' : 'STATUS',
                sortable: true,
                comparator: (a, b) => a.status.compareTo(b.status),
                cellBuilder: (ctx, b) => BarClassic.tag(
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
              ),
              MagiqueTableColumn<BarBreakageModel>(
                id: 'cost',
                label: sw ? 'GHARAMA (TZS)' : 'COST IMPACT',
                numeric: true,
                sortable: true,
                comparator: (a, b) => a.costImpactTzs.compareTo(b.costImpactTzs),
                cellBuilder: (ctx, b) => Text(
                  BarClassic.tzs(b.costImpactTzs),
                  style: AppTypography.tabularStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: BarClassic.ink),
                ),
              ),
              MagiqueTableColumn<BarBreakageModel>(
                id: 'actions',
                label: sw ? 'HATUA' : 'ACTION',
                isActionColumn: true,
                cellBuilder: (ctx, b) => (widget.canApproveBreakage && b.status == 'Pending')
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextButton(
                            onPressed: () => _reviewBreakage(b, false),
                            child: Text(
                              sw ? 'Kataa' : 'Reject',
                              style: const TextStyle(color: AppColors.dangerRed, fontSize: 11.5, fontWeight: FontWeight.w700),
                            ),
                          ),
                          ElevatedButton(
                            onPressed: () => _reviewBreakage(b, true),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primaryBlue,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            ),
                            child: Text(sw ? 'Idhinisha' : 'Approve', style: const TextStyle(fontSize: 11.5)),
                          ),
                        ],
                      )
                    : const Icon(Icons.chevron_right_rounded, size: 18, color: BarClassic.muted),
              ),
            ],
          ),
        ],
      ],
    );
  }

  void _showBreakageDetailDrawer(
    BuildContext context,
    BarBreakageModel b,
    bool sw,
  ) {
    MagiqueDetailDrawer.show(
      context,
      title: b.breakageCode,
      subtitle: '${b.productName} · ${b.stationName}',
      icon: Icons.broken_image_outlined,
      iconColor: AppColors.warningAmber,
      badge: BarClassic.tag(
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
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MagiqueDetailSection(
            title: sw ? 'Taarifa za Chupa Zilizovunjika' : 'Breakage & Spillage Report',
            children: [
              MagiqueDetailKeyValueRow(label: sw ? 'Bidhaa' : 'Product', value: '${b.quantity}x ${b.productName}'),
              MagiqueDetailKeyValueRow(label: sw ? 'Kaunta' : 'Counter Station', value: b.stationName),
              MagiqueDetailKeyValueRow(label: sw ? 'Sababu' : 'Reported Reason', value: b.reason),
              MagiqueDetailKeyValueRow(
                label: sw ? 'Gharama ya Hasara' : 'Cost Impact (TZS)',
                value: BarClassic.tzs(b.costImpactTzs),
                isTabular: true,
                valueColor: AppColors.dangerRed,
              ),
            ],
          ),
        ],
      ),
      footerActions: (widget.canApproveBreakage && b.status == 'Pending')
          ? [
              OutlinedButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  _reviewBreakage(b, false);
                },
                style: OutlinedButton.styleFrom(foregroundColor: AppColors.dangerRed),
                child: Text(sw ? 'Kataa (Reject)' : 'Reject Claim'),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  _reviewBreakage(b, true);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.successGreen,
                  foregroundColor: Colors.white,
                ),
                child: Text(sw ? 'Idhinisha kwa PIN' : 'Approve with PIN'),
              ),
            ]
          : null,
    );
  }

  Widget _itemAuditRow(BarCatalogItem item, bool sw, {required bool isOpeningMode}) {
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
                width: 100,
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
              if (!isOpeningMode && item.requiresEmptyBottleReturn) ...[
                const SizedBox(width: 8),
                SizedBox(
                  width: 88,
                  child: TextField(
                    controller: st.emptyCtrl,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    style: AppTypography.tabularStyle(fontSize: 13),
                    decoration: InputDecoration(
                      labelText: sw ? 'Chupa Tupu' : 'Empties',
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                      border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
                    ),
                  ),
                ),
              ],
            ],
          ),

          // Visual Bottle Level Slider (NO digital scale - clean discrete ticks)
          if (item.isBottleAndTot) ...[
            const SizedBox(height: 8),
            BottleLevelSlider(
              fraction: st.sliderFraction,
              isSwahili: sw,
              onChanged: (v) => setState(() => st.sliderFraction = v),
            ),
          ],
        ],
      ),
    );
  }
}
