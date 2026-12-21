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

/// Familiar MyPOS v5.8-style Stock Sheet shared across Web Portal and Windows POS.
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
  // Colors matching the familiar MyPOS v5.8 spreadsheet look
  static const _supplyYellow = Color(0xFFFFF9C4);
  static const _totalGray = Color(0xFFE2E8F0);
  static const _breaksRed = Color(0xFFFEE2E2);
  static const _headerBg = Color(0xFFE5ECF3);
  static const _borderColor = Color(0xFFCBD5E1);
  static const _stationCyan = Color(0xFF26C6DA);
  static const _activeGreen = Color(0xFF00C853);
  static const _titleInk = Color(0xFF0F172A);

  String _selectedKey = 'ALL'; // 'MAIN_STORE', stationId, or 'ALL'
  String _productFilter = 'active'; // active, stocked, low, all
  int _sheetTab = 0; // 0 = MAIN SHEET, 1 = VARIANCES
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

  String _formatDate(DateTime d) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final hh = d.hour == 0 ? 12 : (d.hour > 12 ? d.hour - 12 : d.hour);
    final mm = d.minute.toString().padLeft(2, '0');
    final am = d.hour >= 12 ? 'PM' : 'AM';
    return '${months[d.month - 1]} ${d.day}, ${d.year} | $hh:$mm $am';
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
        title: Text(t('Hamisha Stock Sheet', 'Export Stock Sheet')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.table_chart_outlined, color: Color(0xFF15803D)),
              title: Text(t('Nakili kwa Excel (TSV)', 'Copy for Excel (TSV)')),
              onTap: () => Navigator.pop(ctx, 'excel'),
            ),
            ListTile(
              leading: const Icon(Icons.picture_as_pdf_outlined, color: Color(0xFFDC2626)),
              title: Text(t('Fungua / Chapisha PDF', 'Export / Print PDF')),
              onTap: () => Navigator.pop(ctx, 'pdf'),
            ),
            ListTile(
              leading: const Icon(Icons.print_outlined, color: Color(0xFF1D4ED8)),
              title: const Text('Print 80mm'),
              onTap: () => Navigator.pop(ctx, 'print'),
            ),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    final data = [
      for (final r in rows)
        [
          r.shortId,
          r.name,
          r.unit,
          '${r.open}',
          '${r.purch}',
          '${r.receive}',
          '${r.issue}',
          '${r.prep}',
          '${r.total}',
          '${r.sales}',
          '${r.recipe}',
          '${r.breaks}',
          '${r.system}',
          '${r.closing}',
          '${r.variance}',
          r.remarks,
          r.stkSalesTzs.round().toString(),
          r.posSalesTzs.round().toString(),
        ]
    ];
    if (choice == 'excel') {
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

  Future<void> _finishSheet() async {
    final unit = widget.snapshot.businessUnitId;
    if (unit == null) return;
    if (_selectedKey == 'ALL') {
      widget.notify(
        t('Chagua kaunta maalum au MAIN STORE kabla ya FINISH.', 'Select a specific counter or MAIN STORE before FINISH.'),
        isError: true,
      );
      return;
    }
    final changed = _rows.where((r) => r.closing != r.system || r.remarks.trim().isNotEmpty).toList();
    if (changed.isEmpty) {
      widget.notify(t('Hakuna mabadiliko ya hesabu ya kufunga.', 'No closing count changes to submit.'));
      return;
    }
    final pin = await BarClassic.promptPin(
      context,
      title: t('Funga Stock Sheet (FINISH)', 'Finish Stock Sheet'),
      subtitle: '$_displayStationName · ${changed.length} ${t("bidhaa zilizobadilishwa", "adjusted items")}',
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
            {
              'productId': r.id,
              'closing': r.closing,
              'remarks': r.remarks.trim(),
            }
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
    widget.notify(t('Stock Sheet imefungwa na kuhifadhiwa (${res['adjusted']} bidhaa).', 'Stock sheet finished and saved (${res['adjusted']} items).'));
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

  Widget _toolbarBtn(IconData icon, String label, VoidCallback? onTap, {Color? iconColor, bool bold = false}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: _borderColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: onTap == null ? Colors.grey : (iconColor ?? _titleInk)),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: bold ? FontWeight.w900 : FontWeight.w700,
                color: onTap == null ? Colors.grey : _titleInk,
                letterSpacing: 0.2,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Fixed column widths so header & rows stay pixel-aligned
  static const double _wId = 54;
  static const double _wProduct = 210;
  static const double _wUnit = 66;
  static const double _wNum = 68;
  static const double _wTotal = 72;
  static const double _wRemarks = 150;
  static const double _wMoney = 96;

  Widget _cell(String text, double width,
      {Color bg = Colors.white,
      Color fg = _titleInk,
      FontWeight weight = FontWeight.w500,
      TextAlign align = TextAlign.right,
      bool header = false}) {
    return Container(
      width: width,
      height: header ? 30 : 28,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      alignment: align == TextAlign.left
          ? Alignment.centerLeft
          : align == TextAlign.center
              ? Alignment.center
              : Alignment.centerRight,
      decoration: BoxDecoration(
        color: bg,
        border: Border(
          right: const BorderSide(color: _borderColor, width: 0.8),
          bottom: const BorderSide(color: _borderColor, width: 0.8),
        ),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: header ? 10.5 : 11.5,
          fontWeight: header ? FontWeight.w800 : weight,
          color: fg,
        ),
      ),
    );
  }

  Widget _buildHeaderRow() {
    return Row(
      children: [
        _cell('ID', _wId, bg: _headerBg, align: TextAlign.right, header: true),
        _cell('PRODUCT', _wProduct, bg: _headerBg, align: TextAlign.left, header: true),
        _cell('UNIT', _wUnit, bg: _headerBg, align: TextAlign.left, header: true),
        _cell('OPEN', _wNum, bg: _headerBg, header: true),
        _cell('PURCH', _wNum, bg: _headerBg, header: true),
        _cell('RECEIVE', _wNum, bg: _headerBg, header: true),
        _cell('ISSUE', _wNum, bg: _headerBg, header: true),
        _cell('PREP', _wNum, bg: _headerBg, header: true),
        _cell('TOTAL', _wTotal, bg: _headerBg, header: true),
        _cell('SALES', _wNum, bg: _headerBg, header: true),
        _cell('RECIPE', _wNum, bg: _headerBg, header: true),
        _cell('BREAKS', _wNum, bg: _headerBg, header: true),
        _cell('SYSTEM', _wNum, bg: _headerBg, header: true),
        _cell('CLOSING', _wTotal, bg: _headerBg, header: true),
        _cell('VARIANCE', _wNum, bg: _headerBg, header: true),
        _cell('REMARKS', _wRemarks, bg: _headerBg, align: TextAlign.left, header: true),
        _cell('STK SALES', _wMoney, bg: _headerBg, header: true),
        _cell('POS SALES', _wMoney, bg: _headerBg, header: true),
      ],
    );
  }

  Widget _buildDataRow(_SheetRow r) {
    final closingCtrl = _closingCtrls.putIfAbsent(
      r.id,
      () => TextEditingController(text: '${r.closing}'),
    );
    final remarkCtrl = _remarkCtrls.putIfAbsent(
      r.id,
      () => TextEditingController(text: r.remarks),
    );
    final varColor = r.variance == 0
        ? const Color(0xFF16A34A)
        : r.variance > 0
            ? const Color(0xFFDC2626)
            : const Color(0xFF2563EB);

    return Row(
      children: [
        _cell(r.shortId, _wId),
        _cell(r.name, _wProduct, align: TextAlign.left, weight: FontWeight.w600),
        _cell(r.unit, _wUnit, align: TextAlign.left, fg: const Color(0xFF475569)),
        _cell('${r.open}', _wNum, bg: _supplyYellow),
        _cell('${r.purch}', _wNum, bg: _supplyYellow),
        _cell('${r.receive}', _wNum, bg: _supplyYellow),
        _cell('${r.issue}', _wNum, bg: _supplyYellow),
        _cell('${r.prep}', _wNum, bg: _supplyYellow),
        _cell('${r.total}', _wTotal, bg: _totalGray, weight: FontWeight.w800),
        _cell('${r.sales}', _wNum),
        _cell('${r.recipe}', _wNum),
        _cell('${r.breaks}', _wNum, bg: _breaksRed),
        _cell('${r.system}', _wNum, weight: FontWeight.w600),
        Container(
          width: _wTotal,
          height: 28,
          decoration: BoxDecoration(
            color: _totalGray,
            border: const Border(
              right: BorderSide(color: _borderColor, width: 0.8),
              bottom: BorderSide(color: _borderColor, width: 0.8),
            ),
          ),
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: TextField(
            controller: closingCtrl,
            textAlign: TextAlign.right,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, color: _titleInk),
            decoration: const InputDecoration(
              isDense: true,
              border: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(vertical: 2, horizontal: 2),
            ),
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
        _cell('${r.variance}', _wNum, fg: varColor, weight: FontWeight.w800),
        Container(
          width: _wRemarks,
          height: 28,
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(
              right: BorderSide(color: _borderColor, width: 0.8),
              bottom: BorderSide(color: _borderColor, width: 0.8),
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 4),
          alignment: Alignment.centerLeft,
          child: TextField(
            controller: remarkCtrl,
            style: const TextStyle(fontSize: 11, color: _titleInk),
            decoration: const InputDecoration(
              isDense: true,
              border: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(vertical: 2, horizontal: 2),
            ),
            onChanged: (v) {
              r.remarks = v;
              _draftRemarks[r.id] = v;
            },
          ),
        ),
        _cell(_money(r.stkSalesTzs), _wMoney),
        _cell(_money(r.posSalesTzs), _wMoney),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final visible = _filteredRows;
    double openingVal = 0, purchVal = 0, transfVal = 0, breakVal = 0;
    double closingVal = 0, cogsVal = 0, expSales = 0, posSales = 0;
    double shortageSp = 0, excessSp = 0;

    for (final r in visible) {
      openingVal += math.max(0, r.open) * r.costPriceTzs;
      purchVal += math.max(0, r.purch) * r.costPriceTzs;
      transfVal += math.max(0, r.receive) * r.costPriceTzs;
      breakVal += math.max(0, r.breaks) * r.costPriceTzs;
      closingVal += math.max(0, r.closing) * r.costPriceTzs;
      cogsVal += math.max(0, r.sales + r.recipe) * r.costPriceTzs;
      expSales += r.stkSalesTzs;
      posSales += r.posSalesTzs;
      if (r.variance > 0) shortageSp += r.variance * r.sellingPriceTzs;
      if (r.variance < 0) excessSp += (-r.variance) * r.sellingPriceTzs;
    }
    final totalOpeningVal = openingVal + purchVal + transfVal;
    final grossPct = posSales > 0 ? ((posSales - cogsVal) / posSales) * 100 : 0.0;

    final totalGridWidth = _wId +
        _wProduct +
        _wUnit +
        (_wNum * 5) +
        _wTotal +
        (_wNum * 4) +
        _wTotal +
        _wNum +
        _wRemarks +
        (_wMoney * 2);

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        border: Border.all(color: _borderColor),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Title header matching MyPOS v5.8
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: const BoxDecoration(
              color: Color(0xFFDBEAFE),
              border: Border(bottom: BorderSide(color: _borderColor)),
              borderRadius: BorderRadius.vertical(top: Radius.circular(6)),
            ),
            child: Row(
              children: [
                const Icon(Icons.table_rows_rounded, size: 16, color: Color(0xFF1E3A8A)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '$_displayStationName [last updated on ${_formatDate(_lastUpdated ?? DateTime.now())}]',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: _titleInk),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDCFCE7),
                    border: Border.all(color: const Color(0xFF16A34A)),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    _saving ? 'SAVING...' : 'STARTED',
                    style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: Color(0xFF166534)),
                  ),
                ),
              ],
            ),
          ),

          // 2. Top Action Toolbar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            color: const Color(0xFFF8FAFC),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _toolbarBtn(Icons.save_outlined, 'SAVE', _saving ? null : _saveDraftLocal, iconColor: const Color(0xFF1D4ED8)),
                _toolbarBtn(Icons.folder_open_outlined, 'LOAD SHEET', _loading ? null : _loadSheet, iconColor: const Color(0xFFD97706)),
                _toolbarBtn(Icons.grid_on_outlined, 'EXPORT SHEET', visible.isEmpty ? null : _exportSheet, iconColor: const Color(0xFF15803D)),
                _toolbarBtn(Icons.arrow_circle_down_outlined, 'PURCHASE', widget.onOpenPurchase, iconColor: const Color(0xFFEA580C)),
                _toolbarBtn(Icons.swap_horiz_rounded, 'TRANSFER', widget.onOpenTransfer, iconColor: const Color(0xFF0284C7)),
                _toolbarBtn(Icons.broken_image_outlined, 'BREAKAGES', _openBreakages, iconColor: const Color(0xFFDC2626)),
                PreparedFoodStock(snapshot: widget.snapshot, sw: widget.sw, refresh: () async { await widget.refresh(); await _loadSheet(); }),
                _toolbarBtn(Icons.check_rounded, 'FINISH', _saving ? null : _finishSheet, iconColor: const Color(0xFF16A34A), bold: true),
                _toolbarBtn(Icons.refresh_rounded, 'REFRESH', _loading ? null : () async { await widget.refresh(); await _loadSheet(); }, iconColor: const Color(0xFF2563EB)),
              ],
            ),
          ),

          // 3. Filter Bar (Station selector, Product filter, Date range, Search)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: const BoxDecoration(
              color: Color(0xFFEEF2F6),
              border: Border(
                top: BorderSide(color: _borderColor),
                bottom: BorderSide(color: _borderColor),
              ),
            ),
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                // Station/Store selector (Cyan accent)
                Container(
                  height: 32,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    color: _stationCyan,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: const Color(0xFF0097A7)),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _selectedKey,
                      isDense: true,
                      dropdownColor: Colors.white,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: _titleInk),
                      items: [
                        DropdownMenuItem(value: 'MAIN_STORE', child: Text(t('MAIN STORE (Stoo Kuu)', 'MAIN STORE'))),
                        for (final s in widget.snapshot.stations)
                          DropdownMenuItem(value: s.id, child: Text(s.name.toUpperCase())),
                        DropdownMenuItem(value: 'ALL', child: Text(t('KAUNTA ZOTE', 'ALL COUNTERS'))),
                      ],
                      onChanged: (v) {
                        if (v == null || v == _selectedKey) return;
                        setState(() => _selectedKey = v);
                        _loadSheet();
                      },
                    ),
                  ),
                ),

                // Product filter (Green accent)
                Container(
                  height: 32,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    color: _activeGreen,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: const Color(0xFF009624)),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _productFilter,
                      isDense: true,
                      dropdownColor: Colors.white,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: _titleInk),
                      items: const [
                        DropdownMenuItem(value: 'active', child: Text('<Active Products>')),
                        DropdownMenuItem(value: 'stocked', child: Text('<With Stock Only>')),
                        DropdownMenuItem(value: 'low', child: Text('<Low Stock>')),
                        DropdownMenuItem(value: 'all', child: Text('<All Products>')),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _productFilter = v);
                      },
                    ),
                  ),
                ),

                // Date range pickers
                InkWell(
                  onTap: () => _pickDate(true),
                  child: Container(
                    height: 32,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: _borderColor),
                    ),
                    alignment: Alignment.center,
                    child: Text('FROM [${_formatShortDate(_fromDate)}]', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: _titleInk)),
                  ),
                ),
                InkWell(
                  onTap: () => _pickDate(false),
                  child: Container(
                    height: 32,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: _borderColor),
                    ),
                    alignment: Alignment.center,
                    child: Text('TO [${_formatShortDate(_toDate)}]', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: _titleInk)),
                  ),
                ),

                // Instant search box ("Look ...")
                SizedBox(
                  width: 220,
                  height: 32,
                  child: TextField(
                    controller: _searchCtrl,
                    style: const TextStyle(fontSize: 12, color: _titleInk),
                    decoration: InputDecoration(
                      hintText: 'Look ...',
                      isDense: true,
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(4), borderSide: const BorderSide(color: _borderColor)),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(4), borderSide: const BorderSide(color: _borderColor)),
                      suffixIcon: _search.isEmpty
                          ? const Icon(Icons.search, size: 16)
                          : IconButton(
                              padding: EdgeInsets.zero,
                              icon: const Icon(Icons.clear, size: 15),
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() => _search = '');
                              },
                            ),
                    ),
                    onChanged: (v) => setState(() => _search = v),
                  ),
                ),
              ],
            ),
          ),

          if (_loading) const LinearProgressIndicator(minHeight: 2),
          if (_error != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              color: const Color(0xFFFEF2F2),
              child: Text(
                '${t("Onyo (data ya muda imeonyeshwa): ", "Note (showing workspace stock): ")}$_error',
                style: const TextStyle(fontSize: 11.5, color: Color(0xFF991B1B)),
              ),
            ),

          // 4. Tabs: MAIN SHEET (count) | VARIANCES (count)
          Container(
            padding: const EdgeInsets.only(left: 8, top: 6),
            color: const Color(0xFFE2E8F0),
            child: Row(
              children: [
                _tabChip(0, 'MAIN SHEET (${visible.length})'),
                const SizedBox(width: 4),
                _tabChip(1, 'VARIANCES ($_varianceCount)'),
              ],
            ),
          ),

          // 5. Dense Spreadsheet Grid (dual-scroll)
          SizedBox(
            height: 440,
            child: Column(
              children: [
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
                            ? Center(
                                child: Text(
                                  t('Hakuna bidhaa zinazolingana.', 'No matching products.'),
                                  style: const TextStyle(color: Color(0xFF64748B)),
                                ),
                              )
                            : ListView.builder(
                                controller: _vScrollBody,
                                itemCount: visible.length,
                                itemExtent: 28,
                                itemBuilder: (_, i) => _buildDataRow(visible[i]),
                              ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // 6. Bottom Financial Summary Footer Bar
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: const BoxDecoration(
              color: Color(0xFFF8FAFC),
              border: Border(top: BorderSide(color: _borderColor, width: 1.2)),
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(6)),
            ),
            child: Text(
              'OPENING : TZS ${_money(openingVal)}/= | '
              'PURCHASES : TZS ${_money(purchVal)}/= | '
              'TRANSFERS : TZS ${_money(transfVal)}/= | '
              'T.OPENING : TZS ${_money(totalOpeningVal)}/= | '
              'BREAKAGE : TZS ${_money(breakVal)}/= | '
              'CLOSING : TZS ${_money(closingVal)}/= | '
              'COGS : TZS ${_money(cogsVal)}/= | '
              'EXPECTED SALES : TZS ${_money(expSales)}/= | '
              'POS SALES : TZS ${_money(posSales)}/= | '
              'GROSS (%) : ${grossPct.toStringAsFixed(3)}%/= | '
              'SHORTAGE (S.P) : TZS ${_money(shortageSp)}/= | '
              'EXCESS (S.P) : TZS ${_money(excessSp)}/=',
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: _titleInk, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tabChip(int idx, String label) {
    final active = _sheetTab == idx;
    return InkWell(
      onTap: () => setState(() => _sheetTab = idx),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: active ? Colors.white : const Color(0xFFCBD5E1),
          border: Border(
            top: BorderSide(color: _borderColor, width: active ? 1.2 : 0.8),
            left: BorderSide(color: _borderColor, width: active ? 1.2 : 0.8),
            right: BorderSide(color: _borderColor, width: active ? 1.2 : 0.8),
          ),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
        ),
        child: Text(
          label,
          style: TextStyle(fontSize: 11.5, fontWeight: active ? FontWeight.w900 : FontWeight.w700, color: _titleInk),
        ),
      ),
    );
  }
}
