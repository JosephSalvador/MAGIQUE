import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_hardware/services/bar_bill.dart';
import '../bar_ui_kit.dart';
import 'breakage_dialog.dart';
import 'prepared_food_stock.dart';

class _SheetRow {
  final String id;
  final String shortId;
  final String code;
  final String name;
  final String category;
  final String unit;
  final double costPriceTzs;
  final double sellingPriceTzs;
  final bool isActive;
  final int minReorderPoint;
  final int open;
  final int purch;
  final int receive;
  final int issue;
  final int prep;
  final int total;
  final int sales;
  final int recipe;
  final int breaks;
  final int system;
  int closing;
  String remarks;

  _SheetRow({
    required this.id,
    required this.shortId,
    required this.code,
    required this.name,
    required this.category,
    required this.unit,
    required this.costPriceTzs,
    required this.sellingPriceTzs,
    required this.isActive,
    required this.minReorderPoint,
    required this.open,
    required this.purch,
    required this.receive,
    required this.issue,
    required this.prep,
    required this.total,
    required this.sales,
    required this.recipe,
    required this.breaks,
    required this.system,
    required this.closing,
    required this.remarks,
  });

  int get variance => system - closing;
  double get stkSalesTzs => math.max(0, total - breaks - closing) * sellingPriceTzs;
  double get posSalesTzs => sales * sellingPriceTzs;
}

/// Modern Magique Business OS Stock Sheet (subtle tints, 5 KPI cards, breathable table,
/// and mandatory Explain Variance modal before Finish & Submit Count).
class MyPosStockSheetView extends StatefulWidget {
  final BarWorkspaceSnapshot snapshot;
  final bool sw;
  final Future<void> Function() refresh;
  final void Function(String message, {bool isError}) notify;
  final VoidCallback? onOpenPurchase;
  final VoidCallback? onOpenTransfer;

  const MyPosStockSheetView({
    super.key,
    required this.snapshot,
    required this.sw,
    required this.refresh,
    required this.notify,
    this.onOpenPurchase,
    this.onOpenTransfer,
  });

  @override
  State<MyPosStockSheetView> createState() => _MyPosStockSheetViewState();
}

class _MyPosStockSheetViewState extends State<MyPosStockSheetView> {
  // Approved modern Magique Business OS palette
  static const _canvas = Color(0xFFF8FAFC);
  static const _surface = Color(0xFFFFFFFF);
  static const _border = Color(0xFFE2E8F0);
  static const _ink = Color(0xFF0F172A);
  static const _muted = Color(0xFF64748B);
  static const _supplyTint = Color(0xFFFFFBEB);
  static const _breakTint = Color(0xFFFEF2F2);
  static const _emerald = Color(0xFF059669);
  static const _emeraldTint = Color(0xFFECFDF5);
  static const _blue = Color(0xFF2563EB);
  static const _blueTint = Color(0xFFEFF6FF);
  static const _amber = Color(0xFFD97706);
  static const _amberTint = Color(0xFFFFFBEB);
  static const _rose = Color(0xFFDC2626);
  static const _roseTint = Color(0xFFFEF2F2);

  String _selectedKey = 'ALL';
  String _productFilter = 'active';
  int _sheetTab = 0; // 0 = All Items, 1 = Variances
  String _search = '';
  DateTime _fromDate = DateTime.now().subtract(const Duration(hours: 7));
  DateTime _toDate = DateTime.now();
  bool _loading = false;
  bool _saving = false;
  String? _error;
  DateTime? _lastUpdated;
  String _serverStationName = '';

  List<_SheetRow> _rows = [];
  final Map<String, int> _draftClosings = {};
  final Map<String, String> _draftRemarks = {};
  final Map<String, TextEditingController> _closingCtrls = {};
  final Map<String, TextEditingController> _remarkCtrls = {};

  final ScrollController _hScrollHeader = ScrollController();
  final ScrollController _hScrollBody = ScrollController();
  final ScrollController _vScrollBody = ScrollController();
  final TextEditingController _searchCtrl = TextEditingController();
  bool _syncingH = false;

  String t(String swText, String enText) => widget.sw ? swText : enText;
  String _money(num v) => BarBill.money(v);

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _fromDate = DateTime(now.year, now.month, now.day);
    _toDate = DateTime(now.year, now.month, now.day).add(const Duration(days: 1));
    _selectedKey = widget.snapshot.stations.where((s) => s.tracksStock).firstOrNull?.id ??
        widget.snapshot.stations.firstOrNull?.id ??
        'MAIN_STORE';
    _hScrollBody.addListener(() {
      if (_syncingH || !_hScrollHeader.hasClients) return;
      _syncingH = true;
      _hScrollHeader.jumpTo(_hScrollBody.offset);
      _syncingH = false;
    });
    _hScrollHeader.addListener(() {
      if (_syncingH || !_hScrollBody.hasClients) return;
      _syncingH = true;
      _hScrollBody.jumpTo(_hScrollHeader.offset);
      _syncingH = false;
    });
    _buildFallbackRows();
    _loadSheet();
  }

  @override
  void dispose() {
    _hScrollHeader.dispose();
    _hScrollBody.dispose();
    _vScrollBody.dispose();
    _searchCtrl.dispose();
    for (final c in _closingCtrls.values) {
      c.dispose();
    }
    for (final c in _remarkCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant MyPosStockSheetView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.snapshot.businessUnitId != widget.snapshot.businessUnitId) {
      _draftClosings.clear();
      _draftRemarks.clear();
      _loadSheet();
    }
  }

  void _resetControllers() {
    for (final c in _closingCtrls.values) {
      c.dispose();
    }
    for (final c in _remarkCtrls.values) {
      c.dispose();
    }
    _closingCtrls.clear();
    _remarkCtrls.clear();
  }

  String _formatShortDate(DateTime d) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${months[d.month - 1]} ${d.day}, ${d.year}';
  }

  String get _displayStationName {
    if (_serverStationName.isNotEmpty) return _serverStationName;
    if (_selectedKey == 'MAIN_STORE') return 'MAIN STORE';
    if (_selectedKey == 'ALL') return t('KAUNTA ZOTE', 'ALL COUNTERS');
    return widget.snapshot.stations
            .where((s) => s.id == _selectedKey)
            .firstOrNull
            ?.name
            .toUpperCase() ??
        'STOCK SHEET';
  }

  void _buildFallbackRows() {
    final isMainStore = _selectedKey == 'MAIN_STORE';
    final isAll = _selectedKey == 'ALL';
    final list = <_SheetRow>[];
    int idx = 1;
    for (final p in widget.snapshot.products) {
      if (!isMainStore && !isAll && p.defaultStationId != _selectedKey && !p.stationSealedUnits.containsKey(_selectedKey)) {
        continue;
      }
      final sys = isMainStore
          ? p.mainStoreUnits
          : isAll
              ? p.counterSealedUnits
              : (p.stationSealedUnits[_selectedKey] ?? (p.defaultStationId == _selectedKey ? p.counterSealedUnits : 0));
      final digits = RegExp(r'\d+$').firstMatch(p.code)?.group(0) ?? '';
      final shortId = digits.isEmpty ? '$idx' : digits.replaceFirst(RegExp(r'^0+'), '');
      list.add(_SheetRow(
        id: p.id,
        shortId: shortId.isEmpty ? '$idx' : shortId,
        code: p.code,
        name: p.name,
        category: p.category,
        unit: p.unitType,
        costPriceTzs: p.costPriceTzs.toDouble(),
        sellingPriceTzs: p.priceTzs.toDouble(),
        isActive: true,
        minReorderPoint: p.minReorderPoint,
        open: sys,
        purch: 0,
        receive: 0,
        issue: 0,
        prep: 0,
        total: sys,
        sales: 0,
        recipe: 0,
        breaks: 0,
        system: sys,
        closing: _draftClosings[p.id] ?? sys,
        remarks: _draftRemarks[p.id] ?? '',
      ));
      idx++;
    }
    _resetControllers();
    _rows = list;
    _lastUpdated = DateTime.now();
  }

  Future<void> _loadSheet() async {
    final unit = widget.snapshot.businessUnitId;
    if (unit == null || unit.isEmpty) {
      if (mounted) setState(_buildFallbackRows);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final fromUtc = DateTime(_fromDate.year, _fromDate.month, _fromDate.day, 7, 0).toUtc();
    final toUtc = DateTime(_toDate.year, _toDate.month, _toDate.day, 7, 0).toUtc();
    final safeTo = toUtc.isAfter(fromUtc) ? toUtc : fromUtc.add(const Duration(days: 1));
    final res = await ApiService.stockSheet(
      unit,
      queryParams: {
        'stationId': _selectedKey,
        'fromUtc': fromUtc.toIso8601String(),
        'toUtc': safeTo.toIso8601String(),
      },
    );
    if (!mounted) return;
    if (res['error'] != null) {
      setState(() {
        _loading = false;
        _error = res['error'].toString();
        _buildFallbackRows();
      });
      return;
    }
    final rawItems = res['items'];
    if (rawItems is List) {
      final parsed = <_SheetRow>[];
      for (final m in rawItems.whereType<Map>()) {
        final id = (m['id'] ?? '').toString();
        final sys = (m['system'] as num?)?.toInt() ?? 0;
        final serverClosing = (m['closing'] as num?)?.toInt() ?? sys;
        parsed.add(_SheetRow(
          id: id,
          shortId: (m['shortId'] ?? '').toString(),
          code: (m['code'] ?? '').toString(),
          name: (m['name'] ?? '').toString(),
          category: (m['category'] ?? '').toString(),
          unit: (m['unit'] ?? 'UNIT').toString(),
          costPriceTzs: (m['costPriceTzs'] as num?)?.toDouble() ?? 0,
          sellingPriceTzs: (m['sellingPriceTzs'] as num?)?.toDouble() ?? 0,
          isActive: m['isActive'] != false,
          minReorderPoint: (m['minReorderPoint'] as num?)?.toInt() ?? 0,
          open: (m['open'] as num?)?.toInt() ?? 0,
          purch: (m['purch'] as num?)?.toInt() ?? 0,
          receive: (m['receive'] as num?)?.toInt() ?? 0,
          issue: (m['issue'] as num?)?.toInt() ?? 0,
          prep: (m['prep'] as num?)?.toInt() ?? 0,
          total: (m['total'] as num?)?.toInt() ?? 0,
          sales: (m['sales'] as num?)?.toInt() ?? 0,
          recipe: (m['recipe'] as num?)?.toInt() ?? 0,
          breaks: (m['breaks'] as num?)?.toInt() ?? 0,
          system: sys,
          closing: _draftClosings[id] ?? serverClosing,
          remarks: _draftRemarks[id] ?? (m['remarks'] ?? '').toString(),
        ));
      }
      _resetControllers();
      setState(() {
        _rows = parsed;
        _serverStationName = (res['stationName'] ?? '').toString();
        _lastUpdated = DateTime.tryParse((res['lastUpdatedUtc'] ?? '').toString())?.toLocal() ?? DateTime.now();
        _loading = false;
      });
    } else {
      setState(() {
        _buildFallbackRows();
        _loading = false;
      });
    }
  }

  List<_SheetRow> get _filteredRows {
    final q = _search.trim().toLowerCase();
    return _rows.where((r) {
      if (_productFilter == 'active' && !r.isActive) return false;
      if (_productFilter == 'stocked' && r.system <= 0 && r.total <= 0) return false;
      if (_productFilter == 'low' && (r.minReorderPoint <= 0 || r.system > r.minReorderPoint)) return false;
      if (_sheetTab == 1 && r.variance == 0) return false;
      if (q.isNotEmpty) {
        final hay = '${r.shortId} ${r.code} ${r.name} ${r.category}'.toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();
  }

  int get _varianceCount => _rows.where((r) => r.variance != 0).length;

  void _saveDraftLocal() {
    for (final r in _rows) {
      _draftClosings[r.id] = r.closing;
      if (r.remarks.isNotEmpty) _draftRemarks[r.id] = r.remarks;
    }
    widget.notify(t('Rasimu ya Stock Sheet imehifadhiwa.', 'Stock sheet draft saved.'));
  }

  Future<void> _exportSheet() async {
    final rows = _filteredRows;
    final headers = [
      'ID', 'PRODUCT', 'UNIT', 'OPEN', 'PURCH', 'RECEIVE', 'ISSUE', 'PREP',
      'TOTAL', 'SALES', 'RECIPE', 'BREAKS', 'SYSTEM', 'CLOSING', 'VARIANCE',
      'REMARKS', 'STK SALES', 'POS SALES'
    ];
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Text(t('Hamisha Stock Sheet', 'Export Stock Sheet')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.table_chart_outlined, color: _emerald),
              title: Text(t('Pakua Excel (.xlsx)', 'Download Excel (.xlsx)')),
              onTap: () => Navigator.pop(ctx, 'xlsx'),
            ),
            ListTile(
              leading: const Icon(Icons.picture_as_pdf_outlined, color: _rose),
              title: Text(t('Pakua / Chapisha PDF', 'Export / Print PDF')),
              onTap: () => Navigator.pop(ctx, 'pdf'),
            ),
            ListTile(
              leading: const Icon(Icons.copy_all_rounded, color: _blue),
              title: Text(t('Nakili kwa Excel (TSV)', 'Copy for Excel (TSV)')),
              onTap: () => Navigator.pop(ctx, 'tsv'),
            ),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    final data = [
      for (final r in rows)
        [
          r.shortId, r.name, r.unit, '${r.open}', '${r.purch}', '${r.receive}', '${r.issue}', '${r.prep}',
          '${r.total}', '${r.sales}', '${r.recipe}', '${r.breaks}', '${r.system}', '${r.closing}',
          '${r.variance}', r.remarks, r.stkSalesTzs.round().toString(), r.posSalesTzs.round().toString(),
        ]
    ];
    if (choice == 'tsv') {
      final tsv = [headers, ...data].map((line) => line.join('\t')).join('\n');
      await Clipboard.setData(ClipboardData(text: tsv));
      if (mounted) widget.notify(t('Imenakiliwa! Bandika kwenye Excel.', 'Copied! Paste into Excel.'));
    } else {
      await BarBill.report('Stock Sheet - $_displayStationName', headers, data, choice);
    }
  }

  Future<void> _openBreakages() async {
    final targetStation = _selectedKey != 'MAIN_STORE' && _selectedKey != 'ALL'
        ? _selectedKey
        : widget.snapshot.stations.firstOrNull?.id;
    if (targetStation == null) {
      widget.notify(t('Chagua kaunta kwanza.', 'Select a counter first.'), isError: true);
      return;
    }
    await BreakageReportDialog.show(
      context: context,
      stationItems: widget.snapshot.products,
      stationId: targetStation,
      isSwahili: widget.sw,
      onRefresh: () async {
        await widget.refresh();
        await _loadSheet();
      },
      onNotify: widget.notify,
    );
  }

  /// Mandatory Explain Variance modal whenever any row has variance != 0 and empty remark.
  Future<bool> _promptExplainVariances(List<_SheetRow> unexplained) async {
    final ctrls = {for (final r in unexplained) r.id: TextEditingController(text: r.remarks)};
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final allFilled = unexplained.every((r) => ctrls[r.id]!.text.trim().isNotEmpty);
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: _amberTint, borderRadius: BorderRadius.circular(10)),
                child: const Icon(Icons.warning_amber_rounded, color: _amber),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  t('Eleza Tofauti za Hesabu (Explain Variance)', 'Explain Stock Variances'),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _ink),
                ),
              ),
            ]),
            content: SizedBox(
              width: 540,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    t('Bidhaa zifuatazo zina tofauti kati ya mfumo na hesabu halisi. Weka sababu fupi kwa kila moja kabla ya kutuma.',
                      'The following items differ from the system count. Enter a reason for each before submitting.'),
                    style: const TextStyle(fontSize: 12.5, color: _muted),
                  ),
                  const SizedBox(height: 12),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 300),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: unexplained.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final r = unexplained[i];
                        return Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: _canvas,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: _border),
                          ),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Row(children: [
                              Expanded(child: Text(r.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: _ink))),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: r.variance > 0 ? _roseTint : _blueTint,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  r.variance > 0 ? '-${r.variance} short' : '+${-r.variance} excess',
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: r.variance > 0 ? _rose : _blue),
                                ),
                              ),
                            ]),
                            const SizedBox(height: 6),
                            TextField(
                              controller: ctrls[r.id],
                              onChanged: (_) => setDlg(() {}),
                              decoration: InputDecoration(
                                hintText: t('Mfano: Chupa imevunjika / ilichelewa kuingizwa...', 'e.g. Broken bottle / unposted transfer...'),
                                isDense: true,
                                filled: true,
                                fillColor: _surface,
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                              ),
                            ),
                          ]),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('Rudi', 'Cancel'))),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: _emerald),
                onPressed: allFilled ? () => Navigator.pop(ctx, true) : null,
                child: Text(t('Endelea na Tuma', 'Confirm & Continue')),
              ),
            ],
          );
        },
      ),
    );
    if (result == true) {
      for (final r in unexplained) {
        final txt = ctrls[r.id]!.text.trim();
        r.remarks = txt;
        _draftRemarks[r.id] = txt;
        _remarkCtrls[r.id]?.text = txt;
      }
    }
    for (final c in ctrls.values) {
      c.dispose();
    }
    return result == true;
  }

  Future<void> _finishSheet() async {
    final unit = widget.snapshot.businessUnitId;
    if (unit == null) return;
    if (_selectedKey == 'ALL') {
      widget.notify(
        t('Chagua kaunta maalum au MAIN STORE kabla ya kutuma.', 'Select a specific counter or MAIN STORE before submitting.'),
        isError: true,
      );
      return;
    }
    final changed = _rows.where((r) => r.closing != r.system || r.remarks.trim().isNotEmpty).toList();
    if (changed.isEmpty) {
      widget.notify(t('Hakuna mabadiliko ya hesabu ya kufunga.', 'No closing count changes to submit.'));
      return;
    }
    final unexplained = changed.where((r) => r.variance != 0 && r.remarks.trim().isEmpty).toList();
    if (unexplained.isNotEmpty) {
      final explained = await _promptExplainVariances(unexplained);
      if (!explained || !mounted) return;
    }
    final pin = await BarClassic.promptPin(
      context,
      title: t('Funga & Tuma Stock Sheet', 'Finish & Submit Count'),
      subtitle: '$_displayStationName · ${changed.length} ${t("bidhaa", "items")}',
      isSwahili: widget.sw,
    );
    if (pin == null || !mounted) return;
    setState(() => _saving = true);
    final res = await ApiService.stockSheet(
      unit,
      action: '/save-counts',
      body: {
        'stationId': _selectedKey,
        'pin': pin,
        'finish': true,
        'counts': [
          for (final r in changed)
            {'productId': r.id, 'closing': r.closing, 'remarks': r.remarks.trim()}
        ],
      },
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (res['error'] != null) {
      widget.notify(res['error'].toString(), isError: true);
      return;
    }
    _draftClosings.clear();
    _draftRemarks.clear();
    widget.notify(t('Stock Sheet imefungwa na kuhifadhiwa (${res['adjusted']} bidhaa).', 'Stock sheet submitted (${res['adjusted']} items).'));
    await widget.refresh();
    await _loadSheet();
  }

  Future<void> _pickDate(bool isFrom) async {
    final initial = isFrom ? _fromDate : _toDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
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
    await _loadSheet();
  }

  // Fixed widths for crisp alignment across header & rows
  static const double _wId = 54;
  static const double _wProduct = 220;
  static const double _wUnit = 66;
  static const double _wNum = 66;
  static const double _wTotal = 72;
  static const double _wVar = 78;
  static const double _wRemarks = 170;
  static const double _wMoney = 96;

  Widget _cell(String text, double width,
      {Color bg = _surface,
      Color fg = _ink,
      FontWeight weight = FontWeight.w500,
      TextAlign align = TextAlign.right,
      bool header = false}) {
    return Container(
      width: width,
      height: header ? 36 : 34,
      padding: const EdgeInsets.symmetric(horizontal: 7),
      alignment: align == TextAlign.left
          ? Alignment.centerLeft
          : align == TextAlign.center
              ? Alignment.center
              : Alignment.centerRight,
      decoration: BoxDecoration(
        color: bg,
        border: const Border(
          right: BorderSide(color: Color(0xFFF1F5F9), width: 0.8),
          bottom: BorderSide(color: _border, width: 0.7),
        ),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: header ? 10.5 : 11.5,
          fontWeight: header ? FontWeight.w800 : weight,
          color: header ? _muted : fg,
          letterSpacing: header ? 0.3 : 0,
        ),
      ),
    );
  }

  Widget _buildHeaderRow() {
    return Row(children: [
      _cell('ID', _wId, bg: _canvas, align: TextAlign.right, header: true),
      _cell('PRODUCT', _wProduct, bg: _canvas, align: TextAlign.left, header: true),
      _cell('UNIT', _wUnit, bg: _canvas, align: TextAlign.left, header: true),
      _cell('OPEN', _wNum, bg: _supplyTint, header: true),
      _cell('PURCH', _wNum, bg: _supplyTint, header: true),
      _cell('RECV', _wNum, bg: _supplyTint, header: true),
      _cell('ISSUE', _wNum, bg: _supplyTint, header: true),
      _cell('PREP', _wNum, bg: _supplyTint, header: true),
      _cell('TOTAL', _wTotal, bg: const Color(0xFFF1F5F9), header: true),
      _cell('SALES', _wNum, bg: _canvas, header: true),
      _cell('RECIPE', _wNum, bg: _canvas, header: true),
      _cell('BREAKS', _wNum, bg: _breakTint, header: true),
      _cell('SYSTEM', _wNum, bg: _canvas, header: true),
      _cell('CLOSING', _wTotal, bg: _blueTint, header: true),
      _cell('VARIANCE', _wVar, bg: _canvas, align: TextAlign.center, header: true),
      _cell('REMARKS', _wRemarks, bg: _canvas, align: TextAlign.left, header: true),
      _cell('STK SALES', _wMoney, bg: _canvas, header: true),
      _cell('POS SALES', _wMoney, bg: _canvas, header: true),
    ]);
  }

  Widget _buildDataRow(_SheetRow r) {
    final closingCtrl = _closingCtrls.putIfAbsent(r.id, () => TextEditingController(text: '${r.closing}'));
    final remarkCtrl = _remarkCtrls.putIfAbsent(r.id, () => TextEditingController(text: r.remarks));
    final vColor = r.variance == 0 ? _emerald : (r.variance > 0 ? _rose : _blue);
    final vTint = r.variance == 0 ? _emeraldTint : (r.variance > 0 ? _roseTint : _blueTint);

    return Row(children: [
      _cell(r.shortId, _wId, fg: _muted),
      _cell(r.name, _wProduct, align: TextAlign.left, weight: FontWeight.w700),
      _cell(r.unit, _wUnit, align: TextAlign.left, fg: _muted),
      _cell('${r.open}', _wNum, bg: _supplyTint),
      _cell('${r.purch}', _wNum, bg: _supplyTint),
      _cell('${r.receive}', _wNum, bg: _supplyTint),
      _cell('${r.issue}', _wNum, bg: _supplyTint),
      _cell('${r.prep}', _wNum, bg: _supplyTint),
      _cell('${r.total}', _wTotal, bg: const Color(0xFFF8FAFC), weight: FontWeight.w800),
      _cell('${r.sales}', _wNum),
      _cell('${r.recipe}', _wNum),
      _cell('${r.breaks}', _wNum, bg: _breakTint, fg: r.breaks > 0 ? _rose : _muted),
      _cell('${r.system}', _wNum, weight: FontWeight.w700),
      Container(
        width: _wTotal,
        height: 34,
        decoration: const BoxDecoration(
          color: _blueTint,
          border: Border(
            right: BorderSide(color: Color(0xFFF1F5F9), width: 0.8),
            bottom: BorderSide(color: _border, width: 0.7),
          ),
        ),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 5),
        child: TextField(
          controller: closingCtrl,
          textAlign: TextAlign.right,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: _blue),
          decoration: const InputDecoration(isDense: true, border: InputBorder.none, contentPadding: EdgeInsets.symmetric(vertical: 4, horizontal: 2)),
          onChanged: (v) {
            final next = int.tryParse(v);
            if (next != null) {
              setState(() {
                r.closing = next;
                _draftClosings[r.id] = next;
              });
            }
          },
        ),
      ),
      Container(
        width: _wVar,
        height: 34,
        decoration: const BoxDecoration(
          color: _surface,
          border: Border(
            right: BorderSide(color: Color(0xFFF1F5F9), width: 0.8),
            bottom: BorderSide(color: _border, width: 0.7),
          ),
        ),
        alignment: Alignment.center,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(color: vTint, borderRadius: BorderRadius.circular(999)),
          child: Text(
            r.variance == 0 ? '0' : (r.variance > 0 ? '-${r.variance}' : '+${-r.variance}'),
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: vColor),
          ),
        ),
      ),
      Container(
        width: _wRemarks,
        height: 34,
        decoration: const BoxDecoration(
          color: _surface,
          border: Border(
            right: BorderSide(color: Color(0xFFF1F5F9), width: 0.8),
            bottom: BorderSide(color: _border, width: 0.7),
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 6),
        alignment: Alignment.centerLeft,
        child: TextField(
          controller: remarkCtrl,
          style: const TextStyle(fontSize: 11.5, color: _ink),
          decoration: InputDecoration(
            hintText: r.variance != 0 ? t('Sababu...', 'Reason...') : '',
            hintStyle: const TextStyle(fontSize: 11, color: _amber),
            isDense: true,
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
          ),
          onChanged: (v) {
            r.remarks = v;
            _draftRemarks[r.id] = v;
          },
        ),
      ),
      _cell(_money(r.stkSalesTzs), _wMoney),
      _cell(_money(r.posSalesTzs), _wMoney, weight: FontWeight.w700),
    ]);
  }

  Widget _kpiCard(String label, String value, String sub, Color color, Color tint, IconData icon) => Expanded(
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: _surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _border),
          ),
          child: Row(children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, size: 18, color: color),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: _muted), overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(value, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w900, color: _ink), overflow: TextOverflow.ellipsis),
                Text(sub, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: color), overflow: TextOverflow.ellipsis),
              ]),
            ),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final visible = _filteredRows;
    double openingVal = 0, purchVal = 0, transfVal = 0, breakVal = 0;
    double closingVal = 0, cogsVal = 0, posSales = 0;
    double shortageSp = 0, excessSp = 0;
    for (final r in visible) {
      openingVal += math.max(0, r.open) * r.costPriceTzs;
      purchVal += math.max(0, r.purch) * r.costPriceTzs;
      transfVal += math.max(0, r.receive) * r.costPriceTzs;
      breakVal += math.max(0, r.breaks) * r.costPriceTzs;
      closingVal += math.max(0, r.closing) * r.costPriceTzs;
      cogsVal += math.max(0, r.sales + r.recipe) * r.costPriceTzs;
      posSales += r.posSalesTzs;
      if (r.variance > 0) shortageSp += r.variance * r.sellingPriceTzs;
      if (r.variance < 0) excessSp += (-r.variance) * r.sellingPriceTzs;
    }
    final grossPct = posSales > 0 ? ((posSales - cogsVal) / posSales) * 100 : 0.0;
    final totalGridWidth = _wId + _wProduct + _wUnit + (_wNum * 5) + _wTotal + (_wNum * 4) + _wTotal + _wVar + _wRemarks + (_wMoney * 2);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // 1. Modern Toolbar Card
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: _surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: _border)),
        child: Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(color: _blueTint, borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0xFFBFDBFE))),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _selectedKey,
                isDense: true,
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: _blue),
                items: [
                  DropdownMenuItem(value: 'MAIN_STORE', child: Text(t('MAIN STORE (Stoo Kuu)', 'MAIN STORE'))),
                  for (final s in widget.snapshot.stations) DropdownMenuItem(value: s.id, child: Text(s.name)),
                  DropdownMenuItem(value: 'ALL', child: Text(t('Kaunta Zote', 'All Counters'))),
                ],
                onChanged: (v) {
                  if (v == null || v == _selectedKey) return;
                  setState(() => _selectedKey = v);
                  _loadSheet();
                },
              ),
            ),
          ),
          Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(color: _canvas, borderRadius: BorderRadius.circular(10), border: Border.all(color: _border)),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _productFilter,
                isDense: true,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _ink),
                items: [
                  DropdownMenuItem(value: 'active', child: Text(t('Bidhaa Zinazouzwa', 'Active Products'))),
                  DropdownMenuItem(value: 'stocked', child: Text(t('Zenye Stock', 'With Stock'))),
                  DropdownMenuItem(value: 'low', child: Text(t('Zinazopungua', 'Low Stock'))),
                  DropdownMenuItem(value: 'all', child: Text(t('Bidhaa Zote', 'All Products'))),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _productFilter = v);
                },
              ),
            ),
          ),
          OutlinedButton.icon(
            onPressed: () => _pickDate(true),
            icon: const Icon(Icons.calendar_today_outlined, size: 14),
            label: Text(_formatShortDate(_fromDate), style: const TextStyle(fontSize: 12)),
          ),
          OutlinedButton.icon(
            onPressed: () => _pickDate(false),
            icon: const Icon(Icons.event_outlined, size: 14),
            label: Text(_formatShortDate(_toDate), style: const TextStyle(fontSize: 12)),
          ),
          SizedBox(
            width: 210,
            height: 36,
            child: TextField(
              controller: _searchCtrl,
              style: const TextStyle(fontSize: 12.5, color: _ink),
              decoration: InputDecoration(
                hintText: t('Tafuta bidhaa...', 'Search product...'),
                prefixIcon: const Icon(Icons.search_rounded, size: 17),
                isDense: true,
                filled: true,
                fillColor: _canvas,
                contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: _border)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: _border)),
              ),
              onChanged: (v) => setState(() => _search = v),
            ),
          ),
          const SizedBox(width: 4),
          OutlinedButton.icon(onPressed: _openBreakages, icon: const Icon(Icons.broken_image_outlined, size: 15, color: _rose), label: Text(t('Breakages', 'Breakages'))),
          PreparedFoodStock(snapshot: widget.snapshot, sw: widget.sw, refresh: () async { await widget.refresh(); await _loadSheet(); }),
          OutlinedButton.icon(onPressed: visible.isEmpty ? null : _exportSheet, icon: const Icon(Icons.download_rounded, size: 15, color: _emerald), label: Text(t('Export', 'Export Excel'))),
          OutlinedButton.icon(onPressed: _saving ? null : _saveDraftLocal, icon: const Icon(Icons.save_outlined, size: 15), label: Text(t('Hifadhi Rasimu', 'Save Draft'))),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: _emerald, padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10)),
            onPressed: _saving ? null : _finishSheet,
            icon: const Icon(Icons.check_circle_outline_rounded, size: 16),
            label: Text(_saving ? '...' : t('Funga & Tuma Hesabu', 'Finish & Submit Count')),
          ),
        ]),
      ),
      const SizedBox(height: 12),

      // 2. Five Crisp KPI Cards
      Row(children: [
        _kpiCard(t('Opening Value', 'Opening Value'), 'TZS ${_money(openingVal)}', '$_displayStationName', _blue, _blueTint, Icons.inventory_2_outlined),
        const SizedBox(width: 10),
        _kpiCard(t('Purch & Transfers', 'Purchases & Transfers'), 'TZS ${_money(purchVal + transfVal)}', 'GRN ${_money(purchVal)} · TRF ${_money(transfVal)}', _amber, _amberTint, Icons.local_shipping_outlined),
        const SizedBox(width: 10),
        _kpiCard(t('Closing Value', 'Closing Value'), 'TZS ${_money(closingVal)}', '${t('Breakage', 'Breakage')}: ${_money(breakVal)}', _emerald, _emeraldTint, Icons.fact_check_outlined),
        const SizedBox(width: 10),
        _kpiCard(t('COGS & Margin', 'COGS & Margin'), '${grossPct.toStringAsFixed(1)}%', 'POS ${_money(posSales)} · COGS ${_money(cogsVal)}', _blue, _blueTint, Icons.trending_up_rounded),
        const SizedBox(width: 10),
        _kpiCard(t('Variance (S.P)', 'Variance Shortage / Excess'), '-${_money(shortageSp)}', '+${_money(excessSp)} excess · $_varianceCount items', shortageSp > 0 ? _rose : _emerald, shortageSp > 0 ? _roseTint : _emeraldTint, Icons.difference_outlined),
      ]),
      const SizedBox(height: 12),

      // 3. Modern Table Card
      Container(
        decoration: BoxDecoration(color: _surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: _border)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(children: [
              ChoiceChip(label: Text('${t('Bidhaa Zote', 'Main Sheet')} (${visible.length})'), selected: _sheetTab == 0, onSelected: (_) => setState(() => _sheetTab = 0)),
              const SizedBox(width: 8),
              ChoiceChip(
                label: Text('${t('Tofauti', 'Variances')} ($_varianceCount)'),
                selected: _sheetTab == 1,
                selectedColor: _roseTint,
                onSelected: (_) => setState(() => _sheetTab = 1),
              ),
              const Spacer(),
              Text(
                _lastUpdated != null ? '${t('Imesasishwa', 'Updated')}: ${_lastUpdated!.toString().substring(0, 16)}' : '',
                style: const TextStyle(fontSize: 11, color: _muted),
              ),
              IconButton(
                tooltip: t('Onyesha Upya', 'Refresh'),
                onPressed: _loading ? null : () async { await widget.refresh(); await _loadSheet(); },
                icon: const Icon(Icons.refresh_rounded, size: 18, color: _muted),
              ),
            ]),
          ),
          if (_loading) const LinearProgressIndicator(minHeight: 2),
          if (_error != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              color: _roseTint,
              child: Text('${t("Onyo (data ya muda imeonyeshwa): ", "Showing workspace stock: ")}$_error', style: const TextStyle(fontSize: 11.5, color: _rose)),
            ),
          const Divider(height: 1, color: _border),
          SizedBox(
            height: 440,
            child: Column(children: [
              SingleChildScrollView(
                controller: _hScrollHeader,
                scrollDirection: Axis.horizontal,
                child: SizedBox(width: totalGridWidth, child: _buildHeaderRow()),
              ),
              Expanded(
                child: Scrollbar(
                  controller: _vScrollBody,
                  thumbVisibility: true,
                  child: SingleChildScrollView(
                    controller: _hScrollBody,
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: totalGridWidth,
                      child: visible.isEmpty
                          ? Center(child: Text(t('Hakuna bidhaa zinazolingana.', 'No matching products.'), style: const TextStyle(color: _muted)))
                          : ListView.builder(
                              controller: _vScrollBody,
                              itemCount: visible.length,
                              itemExtent: 34,
                              itemBuilder: (_, i) => _buildDataRow(visible[i]),
                            ),
                    ),
                  ),
                ),
              ),
            ]),
          ),
        ]),
      ),
    ]);
  }
}
