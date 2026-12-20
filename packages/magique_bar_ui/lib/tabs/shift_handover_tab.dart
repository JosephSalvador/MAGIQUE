import 'package:flutter/material.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';
import '../bar_ui_kit.dart';
import '../widgets/bottle_level_slider.dart';
import '../widgets/breakage_dialog.dart';
import '../widgets/shift_opening_banner.dart';
import '../widgets/shift_unmasked_card.dart';

class _BlindLineState {
  int cratesCount = 0;
  int looseCount = 0;
  int emptyCount = 0;
  bool touched = false;
  double sliderFraction = 0.0;
  bool useGramScale = false;
  int? openBottleGrams;

  int totalSealed(int unitsPerCrate) =>
      (cratesCount * (unitsPerCrate > 1 ? unitsPerCrate : 1)) + looseCount;
}

enum ShiftAuditMode { open, close }

/// Dedicated Bar Shift View (Shift Opening or Blind Closing + Breakage).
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
  final TextEditingController _searchCtrl = TextEditingController();
  bool _onlyUncounted = false;
  double _selectedFloatPreset = 50000;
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
    final barStations = widget.snapshot.stations.where(_isBarCounter).toList();
    if ((_selectedStationId == null || !barStations.any((s) => s.id == _selectedStationId)) && barStations.isNotEmpty) {
      _selectedStationId = barStations.first.id;
    }
    for (final p in widget.snapshot.products) {
      _inputs.putIfAbsent(p.id, () => _BlindLineState());
    }
  }

  bool _isBarCounter(BarStationModel station) {
    final type = station.stationType.toLowerCase();
    return type != 'kitchen' && type != 'chipsi' && type != 'shisha';
  }

  @override
  void dispose() {
    _incomingStaffCtrl.dispose();
    _openingCashFloatCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _selectFloatPreset(double amount) {
    setState(() {
      _selectedFloatPreset = amount;
      _openingCashFloatCtrl.text = amount.round().toString();
    });
  }

  Future<void> _openStationPicker(List<BarStationModel> stockStations, bool sw) async {
    if (stockStations.isEmpty) return;
    final picked = await showDialog<String>(
      context: context,
      builder: (ctx) {
        String query = '';
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            final filtered = stockStations.where((s) {
              if (query.trim().isEmpty) return true;
              final q = query.trim().toLowerCase();
              return s.name.toLowerCase().contains(q) || s.code.toLowerCase().contains(q);
            }).toList();

            return AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: AppRadius.radiusLg),
              title: Text(
                sw ? 'Chagua Kaunta' : 'Select Counter',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: BarClassic.ink),
              ),
              content: SizedBox(
                width: 380,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (stockStations.length >= 4) ...[
                      TextField(
                        autofocus: true,
                        onChanged: (v) => setDialogState(() => query = v),
                        decoration: InputDecoration(
                          hintText: sw ? 'Tafuta kaunta...' : 'Search counter...',
                          prefixIcon: const Icon(Icons.search_rounded, size: 18),
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: AppRadius.radiusSm,
                            borderSide: const BorderSide(color: BarClassic.border),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 320),
                      child: filtered.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.symmetric(vertical: 20),
                              child: Text(
                                sw ? 'Kaunta haikupatikana' : 'No matching counter',
                                style: const TextStyle(fontSize: 13, color: BarClassic.muted),
                              ),
                            )
                          : ListView.separated(
                              shrinkWrap: true,
                              itemCount: filtered.length,
                              separatorBuilder: (_, __) => const SizedBox(height: 6),
                              itemBuilder: (_, i) {
                                final s = filtered[i];
                                final selected = s.id == _selectedStationId;
                                return InkWell(
                                  borderRadius: AppRadius.radiusSm,
                                  onTap: () => Navigator.of(ctx).pop(s.id),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                    decoration: BoxDecoration(
                                      color: selected ? BarClassic.subtleSurface : Colors.white,
                                      borderRadius: AppRadius.radiusSm,
                                      border: Border.all(
                                        color: selected ? AppColors.primaryBlue : BarClassic.border,
                                        width: selected ? 1.5 : 1,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.storefront_outlined,
                                          size: 18,
                                          color: selected ? AppColors.primaryBlue : BarClassic.muted,
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                s.name,
                                                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: BarClassic.ink),
                                              ),
                                              if (s.operatorOrVendorName != null && s.operatorOrVendorName!.isNotEmpty)
                                                Text(
                                                  s.operatorOrVendorName!,
                                                  style: const TextStyle(fontSize: 11.5, color: BarClassic.muted),
                                                ),
                                            ],
                                          ),
                                        ),
                                        if (selected)
                                          const Icon(Icons.check_circle_rounded, size: 18, color: AppColors.primaryBlue),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: Text(sw ? 'Funga' : 'Close'),
                ),
              ],
            );
          },
        );
      },
    );

    if (picked != null && picked != _selectedStationId) {
      setState(() {
        _selectedStationId = picked;
        _inputs.clear();
        for (final p in widget.snapshot.products) { _inputs[p.id] = _BlindLineState(); }
        _lastUnmaskedResult = null;
        _lastOpeningResult = null;
      });
    }
  }

  void _confirmAllMatchCurrent(List<BarCatalogItem> stationItems) {
    setState(() {
      for (final item in stationItems) {
        final line = _inputs.putIfAbsent(item.id, () => _BlindLineState());
        // Single fast counting mode: always count in bottles/units (no split crates + loose)
        line.cratesCount = 0;
        line.looseCount = item.counterSealedUnits;
        line.touched = true;
      }
    });
    widget.onNotify(
      widget.isSwahili
          ? '✓ Zote zimewekwa sawa — rekebisha penye tofauti pekee.'
          : '✓ All matched — adjust only items that differ.',
    );
  }

  Future<void> _submitShiftOpening(List<BarCatalogItem> stationItems) async {
    if (_selectedStationId == null || _submitting) return;
    final sw = widget.isSwahili;
    final floatAmt = double.tryParse(_openingCashFloatCtrl.text.replaceAll(',', '').trim()) ?? 0;

    final lines = <Map<String, dynamic>>[];
    for (final item in stationItems) {
      final st = _inputs[item.id]!;
      final total = st.totalSealed(item.unitsPerCrate);
      if (!st.touched && total == 0 && st.sliderFraction == 0) continue;

      lines.add({
        'barProductId': item.id,
        'countedSealedUnits': total,
        if (item.isBottleAndTot) 'visualOpenFraction': st.sliderFraction,
      });
    }

    final pin = await BarClassic.promptPin(
      context,
      title: sw ? 'Weka PIN' : 'Enter PIN',
      subtitle: sw ? 'Fungua zamu' : 'Open shift',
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
      setState(() => _lastOpeningResult = data);
      await widget.onRefresh();

      final leakageUnits = (data?['overnightVarianceUnits'] as num?)?.toDouble() ?? 0;
      final leakageCost = (data?['overnightVarianceCostTzs'] as num?)?.toDouble() ?? 0;

      if (leakageCost > 0) {
        widget.onNotify(
          sw
              ? 'Upungufu: ${leakageUnits.abs().toStringAsFixed(1)} (${BarClassic.tzs(leakageCost)})'
              : 'Shortage: ${leakageUnits.abs().toStringAsFixed(1)} (${BarClassic.tzs(leakageCost)})',
          isError: true,
        );
      } else {
        widget.onNotify(sw ? 'Zamu imefunguliwa' : 'Shift opened');
      }
    } else {
      widget.onNotify(res['error']?.toString() ?? 'Failed to open shift', isError: true);
    }
  }

  Future<void> _submitBlindHandover(List<BarCatalogItem> stationItems) async {
    if (_selectedStationId == null || stationItems.isEmpty || _submitting) return;
    final sw = widget.isSwahili;

    final lines = <Map<String, dynamic>>[];
    for (final item in stationItems) {
      final st = _inputs[item.id]!;
      final total = st.totalSealed(item.unitsPerCrate);
      if (!st.touched && total == 0 && st.emptyCount == 0 && st.sliderFraction == 0 && st.openBottleGrams == null) continue;
      final empties = item.requiresEmptyBottleReturn ? st.emptyCount : 0;
      final useGrams = item.isBottleAndTot && st.useGramScale && st.openBottleGrams != null;

      lines.add({
        'barProductId': item.id,
        'countedSealedUnits': total,
        'countedEmptyBottles': empties,
        'measureMethod': item.isBottleAndTot ? (useGrams ? 'GramScale' : 'VisualSlider') : 'None',
        if (item.isBottleAndTot && !useGrams) 'visualOpenFraction': st.sliderFraction,
        if (useGrams) 'openBottleGrams': st.openBottleGrams,
      });
    }

    if (lines.isEmpty) {
      widget.onNotify(sw ? 'Hesabu angalau bidhaa 1' : 'Count at least 1 item', isError: true);
      return;
    }

    final pin = await BarClassic.promptPin(
      context,
      title: sw ? 'Weka PIN' : 'Enter PIN',
      subtitle: sw ? 'Funga zamu' : 'Close shift',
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
          final st = _inputs[item.id];
          if (st != null) {
            st.cratesCount = 0;
            st.looseCount = 0;
            st.emptyCount = 0;
            st.touched = false;
            st.sliderFraction = 0.0;
            st.useGramScale = false;
            st.openBottleGrams = null;
          }
        }
      });
      await widget.onRefresh();
      widget.onNotify(sw ? 'Zamu imefungwa' : 'Shift closed');
    } else {
      widget.onNotify(res['error']?.toString() ?? 'Handover failed', isError: true);
    }
  }

  Future<void> _reviewBreakage(BarBreakageModel b, bool approve) async {
    final sw = widget.isSwahili;
    final pin = await BarClassic.promptPin(
      context,
      title: approve ? (sw ? 'Kubali' : 'Approve') : (sw ? 'Kataa' : 'Reject'),
      subtitle: '${b.quantity}x ${b.productName}',
      isSwahili: sw,
    );
    if (pin == null) return;
    final res = await ApiService.reviewBarBreakage(breakageId: b.id, approve: approve, pin: pin);
    if (res['success'] == true) {
      await widget.onRefresh();
      widget.onNotify(approve ? (sw ? 'Imekubaliwa' : 'Approved') : (sw ? 'Imekataliwa' : 'Rejected'));
    } else {
      widget.onNotify(res['error']?.toString() ?? 'Review failed', isError: true);
    }
  }

  TrafficLightTone _breakageTone(String status) {
    if (status == 'Approved') return TrafficLightTone.green;
    if (status == 'Rejected') return TrafficLightTone.red;
    return TrafficLightTone.amber;
  }

  String _breakageStatusLabel(String status, bool sw) {
    if (!sw) return status;
    if (status == 'Approved') return 'Imekubaliwa';
    if (status == 'Rejected') return 'Imekataliwa';
    return 'Inasubiri';
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;
    final isOpening = widget.mode == ShiftAuditMode.open;
    final stockStations = widget.snapshot.stations.where(_isBarCounter).toList();
    final selectedStation = stockStations.where((s) => s.id == _selectedStationId).firstOrNull;
    final stationItems = widget.snapshot.products
        .where((p) => p.defaultStationId == _selectedStationId && !p.isPortion)
        .toList();

    final countedItems = stationItems.where((p) => _inputs[p.id]?.touched == true).length;
    final query = _searchCtrl.text.trim().toLowerCase();
    final visibleItems = stationItems.where((p) {
      if (query.isNotEmpty && !p.name.toLowerCase().contains(query)) return false;
      if (_onlyUncounted && _inputs[p.id]?.touched == true) return false;
      return true;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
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
              // 1. Scalable Counter Picker + Breakage
              Row(
                children: [
                  Expanded(
                    child: stockStations.isEmpty
                        ? Text(
                            sw
                                ? 'Hakuna kaunta ya baa iliyo hai. Meneja aongeze kaunta kwenye Mipangilio ya Ukumbi.'
                                : 'No active bar counter. Ask a manager to add one in Venue Setup.',
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                          )
                        : InkWell(
                            onTap: stockStations.length > 1
                                ? () => _openStationPicker(stockStations, sw)
                                : null,
                            borderRadius: AppRadius.radiusSm,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              decoration: BoxDecoration(
                                color: BarClassic.subtleSurface,
                                borderRadius: AppRadius.radiusSm,
                                border: Border.all(color: BarClassic.border),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.storefront_outlined, size: 18, color: AppColors.primaryBlue),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          selectedStation?.name ?? (sw ? 'Chagua Kaunta' : 'Select Counter'),
                                          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: BarClassic.ink),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        if (stockStations.length > 1)
                                          Text(
                                            sw ? 'Kaunta ${stockStations.length} · Gusa kubadilisha' : '${stockStations.length} counters · Tap to switch',
                                            style: const TextStyle(fontSize: 11, color: BarClassic.muted),
                                          ),
                                      ],
                                    ),
                                  ),
                                  if (stockStations.length > 1)
                                    const Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: BarClassic.muted),
                                ],
                              ),
                            ),
                          ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    height: 46,
                    child: OutlinedButton.icon(
                      onPressed: stationItems.isEmpty
                          ? () => widget.onNotify(
                                sw ? 'Hakuna bidhaa' : 'No items',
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
                      icon: const Icon(Icons.broken_image_outlined, size: 16, color: AppColors.dangerRed),
                      label: Text(sw ? 'Kuvunjika' : 'Breakage', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // 2. Plain-Language Guide + Float or Next Staff
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: BarClassic.subtleSurface,
                  borderRadius: AppRadius.radiusSm,
                ),
                child: Row(
                  children: [
                    Icon(
                      isOpening ? Icons.wb_sunny_outlined : Icons.visibility_off_outlined,
                      size: 16,
                      color: BarClassic.muted,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isOpening
                            ? (sw
                                ? 'Hesabu chupa zilizopo kwenye kaunta kisha weka PIN kufungua zamu.'
                                : 'Count bottles on the shelf, set cash float, then enter PIN.')
                            : (sw
                                ? 'Hesabu ya siri: idadi ya mfumo imefichwa mpaka uweke PIN.'
                                : 'Blind count: expected stock stays hidden until you enter PIN.'),
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: BarClassic.muted),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              if (isOpening) ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      sw ? 'Chenji ya Droo:' : 'Cash Float:',
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: BarClassic.muted),
                    ),
                    for (final preset in const [0.0, 50000.0, 100000.0])
                      ChoiceChip(
                        showCheckmark: false,
                        label: Text(
                          preset == 0 ? '0' : '${(preset / 1000).round()}k',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: _selectedFloatPreset == preset ? Colors.white : BarClassic.ink,
                          ),
                        ),
                        selected: _selectedFloatPreset == preset,
                        selectedColor: BarClassic.ink,
                        onSelected: (_) => _selectFloatPreset(preset),
                      ),
                    SizedBox(
                      width: 150,
                      child: TextField(
                        controller: _openingCashFloatCtrl,
                        keyboardType: TextInputType.number,
                        onChanged: (v) {
                          final parsed = double.tryParse(v.replaceAll(',', '').trim()) ?? -1;
                          setState(() => _selectedFloatPreset = parsed);
                        },
                        style: AppTypography.tabularStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                        decoration: InputDecoration(
                          prefixText: 'TZS ',
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                          border: OutlineInputBorder(borderRadius: AppRadius.radiusSm, borderSide: const BorderSide(color: BarClassic.border)),
                        ),
                      ),
                    ),
                  ],
                ),
              ] else ...[
                TextField(
                  controller: _incomingStaffCtrl,
                  style: const TextStyle(fontSize: 13),
                  decoration: InputDecoration(
                    hintText: sw ? 'Jina la anayepokea zamu (si lazima)' : 'Next bartender name (optional)',
                    prefixIcon: const Icon(Icons.person_outline_rounded, size: 18),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                    border: OutlineInputBorder(borderRadius: AppRadius.radiusSm, borderSide: const BorderSide(color: BarClassic.border)),
                  ),
                ),
              ],

              const SizedBox(height: 14),

              // 3. 1-Tap "All OK" Quick Button + Progress Bar + Search
              if (stationItems.isNotEmpty) ...[
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: SizedBox(
                    height: 46,
                    child: ElevatedButton.icon(
                      onPressed: _submitting ? null : () => _confirmAllMatchCurrent(stationItems),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.successGreen,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: AppRadius.radiusSm),
                      ),
                      icon: const Icon(Icons.done_all_rounded, size: 20),
                      label: Text(
                        isOpening
                            ? (sw
                                ? '✓ Zote Sawa (Chukua Stoo Iliyopo)'
                                : '✓ All OK (Match Current Stock)')
                            : (sw
                                ? '✓ Zote Sawa (Thibitisha Haraka)'
                                : '✓ All OK (Quick Confirm)'),
                        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ),
                Row(
                  children: [
                    Text(
                      sw ? '$countedItems / ${stationItems.length} zimehesabiwa' : '$countedItems / ${stationItems.length} counted',
                      style: AppTypography.tabularStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: BarClassic.ink),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: stationItems.isEmpty ? 0 : countedItems / stationItems.length,
                          minHeight: 6,
                          backgroundColor: BarClassic.border,
                          valueColor: const AlwaysStoppedAnimation<Color>(AppColors.successGreen),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchCtrl,
                        onChanged: (_) => setState(() {}),
                        style: const TextStyle(fontSize: 13),
                        decoration: InputDecoration(
                          hintText: sw ? 'Tafuta kinywaji...' : 'Search drink...',
                          prefixIcon: const Icon(Icons.search_rounded, size: 18),
                          suffixIcon: query.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.close_rounded, size: 16),
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    setState(() {});
                                  },
                                )
                              : null,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                          border: OutlineInputBorder(borderRadius: AppRadius.radiusSm, borderSide: const BorderSide(color: BarClassic.border)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilterChip(
                      showCheckmark: false,
                      selected: _onlyUncounted,
                      selectedColor: BarClassic.ink,
                      label: Text(
                        sw ? 'Bado' : 'Left',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: _onlyUncounted ? Colors.white : BarClassic.ink,
                        ),
                      ),
                      onSelected: (v) => setState(() => _onlyUncounted = v),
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
                      sw ? 'Hakuna bidhaa kwenye kaunta hii' : 'No items on this counter',
                      style: const TextStyle(fontSize: 13, color: BarClassic.muted),
                    ),
                  ),
                )
              else if (visibleItems.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: Text(
                      sw ? 'Zote zimehesabiwa!' : 'All matching items counted!',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.successGreen),
                    ),
                  ),
                )
              else
                MagiqueDataTable<BarCatalogItem>(
                  items: visibleItems,
                  itemId: (i) => i.id,
                  title: isOpening
                      ? (sw ? 'Orodha ya Kuhesabu (Fungua Zamu)' : 'Opening Count Sheet')
                      : (sw ? 'Orodha ya Kuhesabu (Funga Zamu)' : 'Closing Count Sheet'),
                  isSwahili: sw,
                  showDensityToggle: false,
                  availablePageSizes: const [10, 25, 50],
                  initialPageSize: 10,
                  onRowTap: (item) => _openItemCountPanel(item, sw, isOpeningMode: isOpening),
                  mobileCardBuilder: (ctx, item) => _mobileCountRow(item, sw, isOpeningMode: isOpening),
                  columns: [
                    MagiqueTableColumn<BarCatalogItem>(
                      id: 'drink',
                      label: sw ? 'KINYWAJI / BIDHAA' : 'ITEM',
                      sortable: true,
                      comparator: (a, b) => a.name.compareTo(b.name),
                      cellBuilder: (ctx, item) {
                        final catStyle = BarClassic.categoryStyle(item.category);
                        return Row(
                          children: [
                            Container(
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                color: catStyle.tint,
                                borderRadius: AppRadius.radiusSm,
                              ),
                              child: Icon(catStyle.icon, size: 16, color: catStyle.accent),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.name,
                                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: BarClassic.ink),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    item.code,
                                    style: const TextStyle(fontSize: 10.5, color: BarClassic.muted),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                    MagiqueTableColumn<BarCatalogItem>(
                      id: 'counted',
                      label: sw ? 'HESABU YAKO' : 'COUNTED',
                      numeric: true,
                      cellBuilder: (ctx, item) {
                        final st = _inputs.putIfAbsent(item.id, () => _BlindLineState());
                        final totalSealed = st.totalSealed(item.unitsPerCrate);
                        final openTxt = item.isBottleAndTot
                            ? (st.openBottleGrams != null
                                ? ' · ${st.openBottleGrams}g'
                                : (st.sliderFraction > 0 ? ' · ${(st.sliderFraction * 100).round()}%' : ''))
                            : '';
                        return Text(
                          st.touched
                              ? '$totalSealed ${item.unitType}$openTxt'
                              : (sw ? '—' : '—'),
                          style: AppTypography.tabularStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: st.touched ? BarClassic.ink : BarClassic.muted,
                          ),
                        );
                      },
                    ),
                    MagiqueTableColumn<BarCatalogItem>(
                      id: 'status',
                      label: sw ? 'HALI' : 'STATUS',
                      cellBuilder: (ctx, item) {
                        final st = _inputs.putIfAbsent(item.id, () => _BlindLineState());
                        return MagiqueStatusBadge.trafficLight(
                          status: st.touched
                              ? (sw ? '✓ Sawa' : '✓ Counted')
                              : (sw ? 'Bado' : 'Pending'),
                          tone: st.touched ? TrafficLightTone.green : TrafficLightTone.amber,
                        );
                      },
                    ),
                    MagiqueTableColumn<BarCatalogItem>(
                      id: 'action',
                      label: sw ? 'HATUA' : 'ACTION',
                      isActionColumn: true,
                      cellBuilder: (ctx, item) {
                        final st = _inputs.putIfAbsent(item.id, () => _BlindLineState());
                        return Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            OutlinedButton(
                              onPressed: () => setState(() {
                                st.cratesCount = 0;
                                st.looseCount = 0;
                                st.sliderFraction = 0.0;
                                st.openBottleGrams = null;
                                st.touched = true;
                              }),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                minimumSize: const Size(36, 30),
                                side: const BorderSide(color: BarClassic.border),
                              ),
                              child: Text(
                                sw ? '0' : '0',
                                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: BarClassic.ink),
                              ),
                            ),
                            const SizedBox(width: 6),
                            ElevatedButton(
                              onPressed: () => _openItemCountPanel(item, sw, isOpeningMode: isOpening),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: st.touched ? AppColors.subtleSurface : AppColors.primaryBlue,
                                foregroundColor: st.touched ? AppColors.textPrimary : Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                minimumSize: const Size(64, 30),
                              ),
                              child: Text(
                                st.touched ? (sw ? 'Rekebisha' : 'Edit') : (sw ? 'Hesabu' : 'Count'),
                                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ),

              const SizedBox(height: 16),

              Align(
                alignment: Alignment.centerRight,
                child: SizedBox(
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: _submitting
                        ? null
                        : () => isOpening
                            ? _submitShiftOpening(stationItems)
                            : _submitBlindHandover(stationItems),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isOpening ? AppColors.successGreen : AppColors.primaryBlue,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 22),
                      shape: RoundedRectangleBorder(borderRadius: AppRadius.radiusMd),
                    ),
                    icon: const Icon(Icons.dialpad_rounded, size: 18),
                    label: Text(
                      _submitting
                          ? '...'
                          : (isOpening
                              ? (sw ? 'Fungua Zamu ($countedItems/${stationItems.length})' : 'Open Shift ($countedItems/${stationItems.length})')
                              : (sw ? 'Funga Zamu ($countedItems/${stationItems.length})' : 'Close Shift ($countedItems/${stationItems.length})')),
                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        if (_lastOpeningResult != null) ...[
          const SizedBox(height: 14),
          ShiftOpeningBanner(data: _lastOpeningResult!, isSwahili: sw),
        ],

        if (_lastUnmaskedResult != null) ...[
          const SizedBox(height: 14),
          ShiftUnmaskedResultCard(data: _lastUnmaskedResult!, isSwahili: sw),
        ],

        if (widget.snapshot.breakages.isNotEmpty) ...[
          const SizedBox(height: 14),
          MagiqueDataTable<BarBreakageModel>(
            items: widget.snapshot.breakages,
            itemId: (b) => b.id.isNotEmpty ? b.id : b.breakageCode,
            title: sw ? 'Kuvunjika' : 'Breakages',
            isSwahili: sw,
            showDensityToggle: true,
            availablePageSizes: const [10, 20, 50],
            initialPageSize: 10,
            searchHint: sw ? 'Tafuta...' : 'Search...',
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
                label: sw ? 'BIDHAA' : 'ITEM',
                sortable: true,
                comparator: (a, b) => a.breakageCode.compareTo(b.breakageCode),
                cellBuilder: (ctx, b) => Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${b.quantity}x ${b.productName}',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: BarClassic.ink),
                    ),
                    Text(
                      '${b.stationName} · ${b.reason}',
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
                cellBuilder: (ctx, b) => MagiqueStatusBadge.trafficLight(
                  status: _breakageStatusLabel(b.status, sw),
                  tone: _breakageTone(b.status),
                ),
              ),
              MagiqueTableColumn<BarBreakageModel>(
                id: 'cost',
                label: sw ? 'GHARAMA' : 'COST',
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
                              style: const TextStyle(color: AppColors.dangerRed, fontSize: 12, fontWeight: FontWeight.w700),
                            ),
                          ),
                          ElevatedButton(
                            onPressed: () => _reviewBreakage(b, true),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.successGreen,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            ),
                            child: Text(sw ? 'Kubali' : 'Approve', style: const TextStyle(fontSize: 12)),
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
      iconColor: _breakageTone(b.status).foreground,
      badge: MagiqueStatusBadge.trafficLight(
        status: _breakageStatusLabel(b.status, sw),
        tone: _breakageTone(b.status),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MagiqueDetailSection(
            title: sw ? 'Kuvunjika' : 'Breakage',
            children: [
              MagiqueDetailKeyValueRow(label: sw ? 'Bidhaa' : 'Item', value: '${b.quantity}x ${b.productName}'),
              MagiqueDetailKeyValueRow(label: sw ? 'Kaunta' : 'Counter', value: b.stationName),
              MagiqueDetailKeyValueRow(label: sw ? 'Sababu' : 'Reason', value: b.reason),
              MagiqueDetailKeyValueRow(
                label: sw ? 'Gharama' : 'Cost',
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
                child: Text(sw ? 'Kataa' : 'Reject'),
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
                child: Text(sw ? 'Kubali (PIN)' : 'Approve (PIN)'),
              ),
            ]
          : null,
    );
  }

  Widget _mobileCountRow(BarCatalogItem item, bool sw, {required bool isOpeningMode}) {
    final st = _inputs.putIfAbsent(item.id, () => _BlindLineState());
    final totalSealed = st.totalSealed(item.unitsPerCrate);
    return InkWell(
      onTap: () => _openItemCountPanel(item, sw, isOpeningMode: isOpeningMode),
      borderRadius: AppRadius.radiusMd,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: AppRadius.radiusMd,
          border: Border.all(
            color: st.touched ? AppColors.successGreen.withValues(alpha: 0.45) : BarClassic.border,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.name, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: BarClassic.ink)),
                  const SizedBox(height: 2),
                  Text(
                    st.touched ? '$totalSealed ${item.unitType}' : (sw ? 'Bado kuhesabiwa' : 'Not counted yet'),
                    style: TextStyle(fontSize: 12, color: st.touched ? AppColors.successGreen : BarClassic.muted, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
            MagiqueStatusBadge.trafficLight(
              status: st.touched ? (sw ? '✓ Sawa' : '✓ OK') : (sw ? 'Hesabu' : 'Count'),
              tone: st.touched ? TrafficLightTone.green : TrafficLightTone.amber,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openItemCountPanel(BarCatalogItem item, bool sw, {required bool isOpeningMode}) async {
    final st = _inputs.putIfAbsent(item.id, () => _BlindLineState());
    final showEmpties = !isOpeningMode && item.requiresEmptyBottleReturn;

    int crates = 0;
    int loose = st.looseCount;
    int empties = st.emptyCount;
    double fraction = st.sliderFraction;
    bool useScale = st.useGramScale;
    int? grams = st.openBottleGrams;
    final gramsCtrl = TextEditingController(text: grams?.toString() ?? '');

    await MagiqueFormPanel.show<void>(
      context: context,
      width: 460,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setPanel) {
          final totalSealed = (crates * item.unitsPerCrate) + loose;
          return Material(
            color: Colors.white,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 12, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.name,
                              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${sw ? 'Jumla' : 'Total'}: $totalSealed ${item.unitType}',
                              style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _FastCountBlock(
                          value: loose,
                          presets: const [1, 6, 12, 24],
                          label: sw ? 'Zilizofungwa' : 'Sealed',
                          isSwahili: sw,
                          onChanged: (v) => setPanel(() => loose = v),
                        ),
                        if (showEmpties) ...[
                          const SizedBox(height: 14),
                          _FastCountBlock(
                            value: empties,
                            presets: const [1, 6, 12, 24],
                            label: sw ? 'Chupa Tupu' : 'Empty Bottles',
                            isSwahili: sw,
                            onChanged: (v) => setPanel(() => empties = v),
                          ),
                        ],
                        if (item.isBottleAndTot) ...[
                          const SizedBox(height: 16),
                          if (!isOpeningMode)
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                TextButton.icon(
                                  onPressed: () => setPanel(() => useScale = !useScale),
                                  icon: Icon(useScale ? Icons.tune_rounded : Icons.scale_outlined, size: 15),
                                  label: Text(
                                    useScale
                                        ? (sw ? 'Tumia Kielelezo' : 'Use Visual Level')
                                        : (sw ? 'Tumia Mizani (g)' : 'Use Scale (g)'),
                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ],
                            ),
                          if (useScale && !isOpeningMode)
                            TextField(
                              controller: gramsCtrl,
                              keyboardType: TextInputType.number,
                              onChanged: (v) => setPanel(() => grams = int.tryParse(v.trim())),
                              style: AppTypography.tabularStyle(fontSize: 14, fontWeight: FontWeight.w700),
                              decoration: InputDecoration(
                                labelText: sw ? 'Uzito wa chupa iliyofunguliwa (gramu)' : 'Open bottle weight (grams)',
                                suffixText: 'g',
                                border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
                              ),
                            )
                          else
                            BottleLevelSlider(
                              fraction: fraction,
                              isSwahili: sw,
                              onChanged: (v) => setPanel(() => fraction = v),
                            ),
                        ],
                      ],
                    ),
                  ),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      OutlinedButton(
                        onPressed: () {
                          setState(() {
                            st.cratesCount = 0;
                            st.looseCount = 0;
                            st.emptyCount = empties;
                            st.sliderFraction = 0.0;
                            st.openBottleGrams = null;
                            st.touched = true;
                          });
                          Navigator.pop(ctx);
                        },
                        child: Text(sw ? '0 Tupu' : 'Mark 0'),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: SizedBox(
                          height: 44,
                          child: ElevatedButton.icon(
                            onPressed: () {
                              setState(() {
                                st.cratesCount = crates;
                                st.looseCount = loose;
                                st.emptyCount = empties;
                                st.sliderFraction = fraction;
                                st.useGramScale = useScale;
                                st.openBottleGrams = useScale ? grams : null;
                                st.touched = true;
                              });
                              Navigator.pop(ctx);
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primaryBlue,
                              foregroundColor: Colors.white,
                              elevation: 0,
                            ),
                            icon: const Icon(Icons.check_rounded, size: 18),
                            label: Text(sw ? 'Hifadhi Hesabu' : 'Save Count', style: const TextStyle(fontWeight: FontWeight.w800)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
    gramsCtrl.dispose();
  }
}
class _FastCountBlock extends StatelessWidget {
  final int value;
  final List<int> presets;
  final String label;
  final bool isSwahili;
  final ValueChanged<int> onChanged;

  const _FastCountBlock({
    required this.value,
    required this.presets,
    required this.label,
    required this.isSwahili,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borderLight),
        boxShadow: const [
          BoxShadow(
            color: Color(0x08000000),
            blurRadius: 4,
            offset: Offset(0, 2),
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              Text(
                value.toString(),
                style: const TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w900,
                  color: AppColors.primaryBlue,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _CountInput(value: value, onChanged: onChanged, isSwahili: isSwahili),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in presets)
                InkWell(
                  onTap: () => onChanged(value + p),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: AppColors.primaryBlue.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.primaryBlue.withOpacity(0.3)),
                    ),
                    child: Text(
                      '+$p',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primaryBlue,
                      ),
                    ),
                  ),
                ),
              InkWell(
                onTap: () => onChanged(0),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.red.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.red.withOpacity(0.3)),
                  ),
                  child: Text(
                    isSwahili ? 'Futa' : 'Clear',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.red,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CountInput extends StatefulWidget {
  final int value;
  final ValueChanged<int> onChanged;
  final bool isSwahili;
  const _CountInput({required this.value, required this.onChanged, required this.isSwahili});

  @override
  State<_CountInput> createState() => _CountInputState();
}

class _CountInputState extends State<_CountInput> {
  late final TextEditingController _controller = TextEditingController(text: widget.value.toString());

  @override
  void didUpdateWidget(covariant _CountInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (int.tryParse(_controller.text) != widget.value && oldWidget.value != widget.value) {
      _controller.text = widget.value.toString();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _controller,
    keyboardType: TextInputType.number,
    decoration: InputDecoration(
      labelText: widget.isSwahili ? 'Andika idadi' : 'Enter quantity',
      border: const OutlineInputBorder(),
    ),
    onChanged: (text) {
      final value = int.tryParse(text);
      if (value != null && value >= 0) widget.onChanged(value);
    },
  );
}
