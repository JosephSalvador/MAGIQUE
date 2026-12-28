import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_hardware/services/bar_bill.dart';
import 'package:magique_hardware/services/workstation_hardware_store.dart';
import 'owner_reports.dart';

/// Executive Owner Workspace (`MAGIQUE GROUP · Owner`).
/// Strictly read-only on daily operations (approvals remain with Managers).
/// Owner governance (`Business settings & access`) handles Branches, Users,
/// Roles & permissions, Business policies & Alert thresholds, and Admin Delegation.
class OwnerWorkspace extends StatefulWidget {
  final BarWorkspaceSnapshot snapshot;
  final String? fallbackBusinessUnitId;
  final bool isSwahili;
  final VoidCallback onRefresh;
  final void Function(String message, {bool isError}) onNotify;
  final VoidCallback? onPrinterSettings;
  final VoidCallback? onLock;
  final VoidCallback? onSignOut;
  final VoidCallback? onLanguage;
  final Future<Map<String, dynamic>> Function(
      String action, Map<String, dynamic> body)? request;

  const OwnerWorkspace({
    super.key,
    required this.snapshot,
    this.fallbackBusinessUnitId,
    required this.isSwahili,
    required this.onRefresh,
    required this.onNotify,
    this.onPrinterSettings,
    this.onLock,
    this.onSignOut,
    this.onLanguage,
    this.request,
  });

  @override
  State<OwnerWorkspace> createState() => _OwnerWorkspaceState();
}

class _OwnerWorkspaceState extends State<OwnerWorkspace> {
  // Magique design tokens
  static const Color _plum = Color(0xFF674258);
  static const Color _plumSoft = Color(0xFFF4EEF2);
  static const Color _canvas = Color(0xFFF3F4F6);
  static const Color _surface = Color(0xFFFFFFFF);
  static const Color _border = Color(0xFFE2E8F0);
  static const Color _inputBorder = Color(0xFFCBD5E1);
  static const Color _divider = Color(0xFFE5E7EB);
  static const Color _ink = Color(0xFF111827);
  static const Color _muted = Color(0xFF64748B);
  static const Color _teal = Color(0xFF0F766E);
  static const Color _tealSoft = Color(0xFFECFDF5);
  static const Color _amber = Color(0xFFB45309);
  static const Color _amberSoft = Color(0xFFFFFBEB);
  static const Color _blue = Color(0xFF1D4ED8);
  static const Color _danger = Color(0xFFDC2626);
  static const Color _dangerSoft = Color(0xFFFEF2F2);
  static const Color _rowTint = Color(0xFFF8FAFC);

  static const _tabular = [FontFeature.tabularFigures()];
  static const int _pageSize = 12;

  // Navigation
  int _tab = 0; // 0 Overview, 1 Performance, 2 Money & debts, 3 Stock & purchases, 4 Reports & Audit, 5 Settings & access
  bool _showAccount = false;
  int _perfSub = 0; // 0 Branches, 1 Periods, 2 Shifts, 3 Categories & products, 4 Gross profit
  int _moneySub = 0; // 0 Collections, 1 Customer debts, 2 Staff debts, 3 Debt payments, 4 Expenses, 5 Shortages/excesses
  int _stockSub = 0; // 0 Stock value, 1 Purchases, 2 Supplier costs, 3 Low stock, 4 Damage & counts
  int _reportsSub = 0; // 0 Reports (9), 1 Manager decisions, 2 Audit trail
  int _settingsSub = 0; // 0 Branches, 1 Users, 2 Roles & permissions, 3 Business policies, 4 Delegation

  // Global filters
  String? _selectedBranchId; // null = ALL branches
  String _datePreset = '30d'; // Today | Yesterday | 30d | Custom
  DateTime _from = DateTime.now().subtract(const Duration(days: 29));
  DateTime _to = DateTime.now();

  // Data state
  bool _loading = true;
  bool _busy = false;
  bool _isOfflineCache = false;
  String? _error;
  Map<String, dynamic> _data = {};
  Timer? _poll;
  int _loadGen = 0;

  // Right-side Inspector (`Details` | `History`)
  Map<String, dynamic>? _inspector; // {title, details: List<(k,v)>, history: List<String>}
  int _inspectorMode = 0; // 0 Details, 1 History

  // Reports state
  String _reportKey = 'business_summary';
  bool _reportDetailed = false;
  int _reportPage = 0;
  String _auditSourceFilter = 'ALL';
  int _auditPage = 0;
  int _decisionsPage = 0;

  // Policy & Delegation controllers
  final _lowStockCtrl = TextEditingController();
  final _shortageCtrl = TextEditingController();
  final _highExpCtrl = TextEditingController();
  final _staleMinCtrl = TextEditingController();
  final _autoLockCtrl = TextEditingController();
  final _delegationNoteCtrl = TextEditingController();
  bool _reqPinMgr = true;
  bool _reqReasonDisable = true;
  bool _admBranches = false;
  bool _admUsers = true;
  bool _admPrinters = true;
  bool _admAudit = true;

  String t(String sw, String en) => widget.isSwahili ? sw : en;
  String get _unit {
    final direct = widget.snapshot.businessUnitId?.trim() ?? '';
    if (direct.isNotEmpty) return direct;
    final fb = widget.fallbackBusinessUnitId?.trim() ?? '';
    if (fb.isNotEmpty) return fb;
    return '00000000-0000-0000-0000-000000000000';
  }
  String money(Object? v) =>
      BarBill.money(v is num ? v : num.tryParse('$v') ?? 0);
  double numVal(Object? v) =>
      v is num ? v.toDouble() : double.tryParse('$v') ?? 0.0;
  int intVal(Object? v) =>
      v is int ? v : (v is num ? v.round() : int.tryParse('$v') ?? 0);
  List<Map<String, dynamic>> rows(Object? v) => v is List
      ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
      : [];
  Map<String, dynamic> mapOf(Object? v) =>
      v is Map ? Map<String, dynamic>.from(v) : {};

  String get _actorName {
    final nm = '${_data['actor']?['fullName'] ?? ''}'.trim();
    return nm.isEmpty ? (widget.isSwahili ? 'Mmiliki' : 'Owner') : nm;
  }

  List<Map<String, dynamic>> get _branches => rows(_data['branches']);
  List<Map<String, dynamic>> get _allBranches => rows(_data['allBranches']);
  Map<String, dynamic> get _overview => mapOf(_data['overview']);
  List<Map<String, dynamic>> get _alerts => rows(_data['ownerAlerts']);
  Map<String, dynamic> get _performance => mapOf(_data['performance']);
  Map<String, dynamic> get _money => mapOf(_data['moneyAndDebts']);
  Map<String, dynamic> get _stock => mapOf(_data['stockAndPurchases']);
  List<Map<String, dynamic>> get _decisions => rows(_data['managerDecisions']);
  List<Map<String, dynamic>> get _auditTrail => rows(_data['auditTrail']);
  Map<String, dynamic> get _gov => mapOf(_data['governance']);

  String get _selectedBranchLabel {
    if (_selectedBranchId == null) return t('Matawi yote', 'All branches');
    final b = _allBranches.where((x) => x['id'] == _selectedBranchId).firstOrNull;
    return '${b?['name'] ?? t('Tawi', 'Branch')}';
  }

  Future<Map<String, dynamic>> _call(String action, Map<String, dynamic> body) =>
      widget.request?.call(action, body) ??
      ApiService.barControls(_unit, action: action, body: body);

  String _uuid() {
    final r = Random.secure();
    final b = List<int>.generate(16, (_) => r.nextInt(256));
    b[6] = (b[6] & 15) | 64;
    b[8] = (b[8] & 63) | 128;
    final h = b.map((v) => v.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
  }

  String _fmtDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  String _fmtTime(dynamic raw) {
    final dt = DateTime.tryParse('${raw ?? ''}')?.toLocal();
    if (dt == null) return '';
    return '${_fmtDate(dt)} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  @override
  void initState() {
    super.initState();
    _load();
    _poll = Timer.periodic(const Duration(seconds: 45), (_) {
      if (!_busy) _load(silent: true);
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    for (final c in [
      _lowStockCtrl,
      _shortageCtrl,
      _highExpCtrl,
      _staleMinCtrl,
      _autoLockCtrl,
      _delegationNoteCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _syncPolicyControllers() {
    final p = mapOf(_gov['policies']);
    final d = mapOf(_gov['delegation']);
    _lowStockCtrl.text = '${intVal(p['lowStockAlertUnits'] ?? 12)}';
    _shortageCtrl.text = numVal(p['shortageAlertTzs'] ?? 10000).toStringAsFixed(0);
    _highExpCtrl.text = numVal(p['highExpenseAlertTzs'] ?? 100000).toStringAsFixed(0);
    _staleMinCtrl.text = '${intVal(p['branchStaleMinutes'] ?? 60)}';
    _autoLockCtrl.text = '${intVal(p['autoLockIdleMinutes'] ?? 15)}';
    _reqPinMgr = p['requirePinForManagerApprovals'] != false;
    _reqReasonDisable = p['requireReasonForUserDisable'] != false;
    _admBranches = d['adminCanManageBranches'] == true;
    _admUsers = d['adminCanManageUsers'] != false;
    _admPrinters = d['adminCanConfigurePrinters'] != false;
    _admAudit = d['adminCanViewAudit'] != false;
    _delegationNoteCtrl.text = '${d['notes'] ?? ''}';
  }

  Future<void> _load({bool silent = false}) async {
    final gen = ++_loadGen;
    final branchKey = _selectedBranchId ?? 'ALL';
    if (!silent && mounted) setState(() => _loading = true);
    try {
      final res = await _call('owner/workspace', {
        if (_selectedBranchId != null) 'branchId': _selectedBranchId,
        'fromUtc': DateTime(_from.year, _from.month, _from.day).toUtc().toIso8601String(),
        'toUtc': DateTime(_to.year, _to.month, _to.day, 23, 59, 59).toUtc().toIso8601String(),
      });
      if (!mounted || gen != _loadGen) return;
      if (res['error'] != null) {
        final cached = widget.request == null
            ? await ApiService.readCachedOwnerWorkspaceSnapshot(branchKey)
            : null;
        if (!mounted || gen != _loadGen) return;
        if (cached != null) {
          setState(() {
            _data = cached;
            _isOfflineCache = true;
            _loading = false;
            _error = null;
            _syncPolicyControllers();
          });
          return;
        }
        setState(() {
          _loading = false;
          _error = '${res['error']}';
        });
        return;
      }
      if (widget.request == null) {
        unawaited(ApiService.cacheOwnerWorkspaceSnapshot(branchKey, res));
      }
      setState(() {
        _data = res;
        _isOfflineCache = false;
        _loading = false;
        _error = null;
        _syncPolicyControllers();
      });
    } catch (e) {
      if (!mounted || gen != _loadGen) return;
      final cached = widget.request == null
          ? await ApiService.readCachedOwnerWorkspaceSnapshot(branchKey)
          : null;
      if (!mounted || gen != _loadGen) return;
      if (cached != null) {
        setState(() {
          _data = cached;
          _isOfflineCache = true;
          _loading = false;
          _error = null;
          _syncPolicyControllers();
        });
        return;
      }
      setState(() {
        _loading = false;
        _error = '$e';
      });
    }
  }

  Future<Map<String, dynamic>?> _exec(Map<String, dynamic> cmd, {String? okMessage}) async {
    if (_busy) return null;
    setState(() => _busy = true);
    try {
      final res = await _call('owner/command', {'requestId': _uuid(), ...cmd});
      if (!mounted) return null;
      if (res['error'] != null) {
        widget.onNotify('${res['error']}', isError: true);
        return null;
      }
      if (okMessage != null) widget.onNotify(okMessage);
      await _load(silent: true);
      widget.onRefresh();
      return res;
    } catch (e) {
      if (mounted) widget.onNotify('$e', isError: true);
      return null;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _openInspector(String title, List<(String, String)> details, [List<String>? history]) {
    setState(() {
      _inspector = {
        'title': title,
        'details': details,
        'history': history ?? [t('Hakuna historia ya ziada iliyorekodiwa.', 'No additional history recorded.')],
      };
      _inspectorMode = 0;
    });
  }

  void _applyDatePreset(String preset) {
    final now = DateTime.now();
    setState(() {
      _datePreset = preset;
      if (preset == 'Today') {
        _from = now;
        _to = now;
      } else if (preset == 'Yesterday') {
        final y = now.subtract(const Duration(days: 1));
        _from = y;
        _to = y;
      } else if (preset == '30d') {
        _from = now.subtract(const Duration(days: 29));
        _to = now;
      }
    });
    _load();
  }

  // ==================== BUILD ROOT ====================

  @override
  Widget build(BuildContext context) {
    return Container(
      color: _canvas,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeaderCard(),
          const SizedBox(height: 12),
          _buildTopNav(),
          const SizedBox(height: 12),
          if (_isOfflineCache) _buildOfflineCacheBanner(),
          if (_error != null) _buildErrorBanner(_error!),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(48),
              child: Center(child: CircularProgressIndicator()),
            )
          else
            _buildWorkspaceBody(),
        ],
      ),
    );
  }

  Widget _buildHeaderCard() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border),
      ),
      child: Material(
        color: Colors.transparent,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 10,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t('MAGIQUE GROUP · Mmiliki', 'MAGIQUE GROUP · Owner'),
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: _ink, letterSpacing: -0.2),
                ),
                const SizedBox(height: 2),
                Text(
                  '$_actorName · $_selectedBranchLabel · ${_fmtDate(_from)} → ${_fmtDate(_to)}',
                  style: const TextStyle(fontSize: 12.5, color: _muted),
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 210,
                  child: DropdownButtonFormField<String?>(
                    value: _selectedBranchId,
                    isExpanded: true,
                    decoration: _inputDeco(dense: true),
                    items: [
                      DropdownMenuItem<String?>(value: null, child: Text(t('Matawi yote', 'All branches'))),
                      for (final b in _allBranches)
                        DropdownMenuItem<String?>(value: '${b['id']}', child: Text('${b['name']}', overflow: TextOverflow.ellipsis)),
                    ],
                    onChanged: (v) {
                      setState(() => _selectedBranchId = v);
                      _load();
                    },
                  ),
                ),
                for (final (k, lbl) in [
                  ('Today', t('Leo', 'Today')),
                  ('Yesterday', t('Jana', 'Yesterday')),
                  ('30d', t('Siku 30', '30 days')),
                ])
                  ChoiceChip(
                    selected: _datePreset == k,
                    selectedColor: _plumSoft,
                    label: Text(lbl, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                    onSelected: (_) => _applyDatePreset(k),
                  ),
                OutlinedButton.icon(
                  style: _outlineBtn(),
                  onPressed: () async {
                    final picked = await showDateRangePicker(
                      context: context,
                      firstDate: DateTime(2023),
                      lastDate: DateTime.now().add(const Duration(days: 1)),
                      initialDateRange: DateTimeRange(start: _from, end: _to),
                    );
                    if (picked != null) {
                      setState(() {
                        _datePreset = 'Custom';
                        _from = picked.start;
                        _to = picked.end;
                      });
                      _load();
                    }
                  },
                  icon: const Icon(Icons.date_range_outlined, size: 16),
                  label: Text(t('Tarehe', 'Custom')),
                ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    backgroundColor: _showAccount ? _plumSoft : _surface,
                    foregroundColor: _showAccount ? _plum : _ink,
                    side: BorderSide(color: _showAccount ? _plum : _border),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () => setState(() => _showAccount = !_showAccount),
                  icon: Icon(_showAccount ? Icons.arrow_back_rounded : Icons.person_outline_rounded, size: 16),
                  label: Text(
                    _showAccount ? t('Rudi kazini', 'Back') : '$_actorName · ${t('Akaunti', 'Account')}',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopNav() {
    final labels = [
      t('Muhtasari', 'Overview'),
      t('Utendaji wa biashara', 'Business performance'),
      t('Fedha na madeni', 'Money & debts'),
      t('Stoo na manunuzi', 'Stock & purchases'),
      t('Ripoti & Ukaguzi', 'Reports & Audit'),
      t('Mipangilio ya biashara', 'Business settings & access'),
    ];
    return LayoutBuilder(builder: (context, c) {
      if (c.maxWidth < 900) {
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (var i = 0; i < labels.length; i++)
                Padding(padding: const EdgeInsets.only(right: 8), child: _navPill(i, labels[i])),
            ],
          ),
        );
      }
      return Row(
        children: [
          for (var i = 0; i < labels.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(child: _navPill(i, labels[i])),
          ],
        ],
      );
    });
  }

  Widget _navPill(int idx, String label) {
    final active = !_showAccount && _tab == idx;
    return InkWell(
      onTap: () => setState(() {
        _showAccount = false;
        _tab = idx;
      }),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 44,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: active ? _plum : _surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: active ? _plum : _border),
        ),
        child: Text(
          label,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: active ? Colors.white : _ink),
        ),
      ),
    );
  }

  Widget _buildWorkspaceBody() {
    final main = _showAccount
        ? _buildAccountControls()
        : switch (_tab) {
            1 => _buildPerformanceTab(),
            2 => _buildMoneyTab(),
            3 => _buildStockTab(),
            4 => _buildReportsTab(),
            5 => _buildSettingsTab(),
            _ => _buildOverviewTab(),
          };
    if (_inspector == null || _showAccount) return main;
    return LayoutBuilder(builder: (context, c) {
      if (c.maxWidth >= 1060) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 7, child: main),
            const SizedBox(width: 14),
            SizedBox(width: 370, child: _buildInspectorPanel(_inspector!)),
          ],
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [_buildInspectorPanel(_inspector!), const SizedBox(height: 14), main],
      );
    });
  }

  // ==================== ACCOUNT CONTROLS ====================

  Widget _buildAccountControls() {
    return _sectionShell(
      title: t('Mipangilio ya Akaunti ya Mmiliki', 'Owner account controls'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _twoCol(
            _labeledField(
              t('Lugha', 'Language'),
              DropdownButtonFormField<bool>(
                value: widget.isSwahili,
                isExpanded: true,
                decoration: _inputDeco(),
                items: const [
                  DropdownMenuItem(value: true, child: Text('Kiswahili')),
                  DropdownMenuItem(value: false, child: Text('English')),
                ],
                onChanged: (v) {
                  if (v != null && v != widget.isSwahili) widget.onLanguage?.call();
                },
              ),
            ),
            _labeledField(
              t('Printa', 'Workstation printer'),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  alignment: Alignment.centerLeft,
                  minimumSize: const Size.fromHeight(48),
                  side: const BorderSide(color: _inputBorder),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: widget.onPrinterSettings,
                icon: const Icon(Icons.print_outlined, size: 18, color: _plum),
                label: Text(t('Mipangilio ya printa (A4 / 80 mm)', 'Printer setup (A4 / 80 mm)'),
                    style: const TextStyle(color: _ink, fontWeight: FontWeight.w600)),
              ),
            ),
          ),
          const SizedBox(height: 14),
          _infoBanner('${t('Picha ya mwisho ya taarifa', 'Last snapshot')}: ${_fmtTime(_data['snapshotAt'])}'),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              OutlinedButton(
                style: _outlineBtn(),
                onPressed: () async {
                  try {
                    final cfg = await WorkstationHardwareStore.instance.load();
                    final route = cfg.printRoutes['reports'];
                    final devs = await BarBill.printers();
                    final target = devs.where((d) => d.url == route).firstOrNull;
                    if (target == null) {
                      widget.onNotify(t('Chagua printa ya ripoti kwanza.', 'Configure reports printer first.'), isError: true);
                      return;
                    }
                    await BarBill.testPrinter(target);
                    widget.onNotify(t('Jaribio limetumwa.', 'Test print submitted.'));
                  } catch (e) {
                    widget.onNotify('$e', isError: true);
                  }
                },
                child: Text(t('Jaribu printa', 'Test print')),
              ),
              OutlinedButton(style: _outlineBtn(), onPressed: _load, child: Text(t('Onyesha upya', 'Refresh'))),
              if (widget.onLock != null)
                OutlinedButton(style: _outlineBtn(), onPressed: widget.onLock, child: Text(t('Funga skrini', 'Lock screen'))),
              if (widget.onSignOut != null)
                OutlinedButton(style: _outlineBtn(danger: true), onPressed: widget.onSignOut, child: Text(t('Toka', 'Sign out'))),
            ],
          ),
        ],
      ),
    );
  }

  // ==================== TAB 0: OVERVIEW ====================

  Widget _buildOverviewTab() {
    final salesTrend = rows(_overview['salesTrend']);
    final branchComp = rows(_overview['branchComparison']);
    final shiftComp = rows(_overview['shiftComparison']);
    final catMix = rows(_overview['categoryMix']);
    final hourly = rows(_overview['hourlySales']).where((h) => numVal(h['sales']) > 0).toList();

    return _sectionShell(
      title: t('Muhtasari wa Kikundi', 'Overview - charts and KPIs'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _infoBanner(t(
            'Mmiliki anaangalia biashara, madeni, stoo, manunuzi na ukaguzi. Idhini za kila siku zinabaki kwa Meneja.',
            'Owner oversees business, debts, stock, purchases and audit. Daily operational approvals remain with Managers.',
          )),
          // 4 KPI Cards
          LayoutBuilder(builder: (context, c) {
            final cols = c.maxWidth >= 900 ? 4 : (c.maxWidth >= 520 ? 2 : 1);
            final cards = [
              _kpiCard(t('Jumla ya mauzo', 'Total sales'), 'TSh ${money(_overview['totalSales'])}',
                  '${_branches.length} ${t('matawi', 'branches')}', _plum, onTap: () => setState(() => _tab = 1)),
              _kpiCard(t('Makusanyo', 'Funds received'), 'TSh ${money(_overview['fundsReceived'])}',
                  t('Fedha halisi zilizopokelewa', 'Actual funds received'), _teal, onTap: () => setState(() => _tab = 2)),
              _kpiCard(t('Madeni (Wateja / Wafanyakazi)', 'Customer / Staff debts'),
                  'TSh ${money(_overview['customerDebtTotal'])}',
                  '${t('Wafanyakazi', 'Staff')}: TSh ${money(_overview['staffDebtTotal'])}', _amber,
                  onTap: () => setState(() {
                        _tab = 2;
                        _moneySub = 1;
                      })),
              _kpiCard(t('Thamani ya stoo', 'Stock valuation'), 'TSh ${money(_overview['stockValuation'])}',
                  '${t('Tahadhari za Mmiliki', 'Owner alerts')}: ${intVal(_overview['ownerAlertsCount'])}', _blue,
                  onTap: () => setState(() => _tab = 3)),
            ];
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final card in cards)
                  SizedBox(width: (c.maxWidth - (cols - 1) * 12) / cols, child: card),
              ],
            );
          }),
          const SizedBox(height: 16),
          // 5 Clickable Executive Charts
          _twoCol(
            _chartCard(t('1. Mwenendo wa mauzo', '1. Sales trend'),
                [for (final x in salesTrend.take(10)) ('${x['date']}', numVal(x['sales']))], _plum),
            _chartCard(t('2. Ulinganisho wa matawi', '2. Branch comparison'),
                [for (final x in branchComp) ('${x['branchName']}', numVal(x['sales']))], _teal),
          ),
          const SizedBox(height: 12),
          _twoCol(
            _chartCard(t('3. Ulinganisho wa zamu', '3. Shift comparison'),
                [for (final x in shiftComp) ('${x['shift']}', numVal(x['sales']))], _blue),
            _chartCard(t('4. Mauzo kwa kundi', '4. Categories mix'),
                [for (final x in catMix) ('${x['category']}', numVal(x['sales']))], _amber),
          ),
          const SizedBox(height: 12),
          _chartCard(t('5. Mauzo kwa saa (EAT)', '5. Hourly sales (EAT)'),
              [for (final x in hourly.take(12)) ('${x['label']}', numVal(x['sales']))], _plum),
          const SizedBox(height: 16),
          // Clickable Owner Alerts, Branch Freshness, Staff Debt
          _twoCol(
            _cardPanel(
              title: '${t('Tahadhari za Mmiliki', 'Owner alerts')} (${_alerts.length})',
              child: _alerts.isEmpty
                  ? _emptyHint(t('Hakuna tahadhari kwa sasa.', 'No active alerts.'))
                  : Column(
                      children: [
                        for (final a in _alerts.take(6))
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text('${a['title']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                            subtitle: Text('${a['branchName']} · ${a['summary']}', style: const TextStyle(fontSize: 12, color: _muted)),
                            trailing: _pill('${a['severity']}', a['severity'] == 'Critical' ? _dangerSoft : _amberSoft,
                                a['severity'] == 'Critical' ? _danger : _amber),
                            onTap: () => _openInspector('${a['title']}', [
                              (t('Tawi', 'Branch'), '${a['branchName']}'),
                              (t('Aina', 'Kind'), '${a['kind']}'),
                              (t('Ukali', 'Severity'), '${a['severity']}'),
                              (t('Maelezo', 'Summary'), '${a['summary']}'),
                              if (numVal(a['amount']) != 0) (t('Kiasi', 'Amount'), 'TSh ${money(a['amount'])}'),
                            ], ['${_fmtTime(a['createdAt'])} · ${a['summary']}']),
                          ),
                      ],
                    ),
            ),
            _cardPanel(
              title: t('Uhai wa data za matawi', 'Branch freshness & staff debt'),
              child: Column(
                children: [
                  for (final b in _branches)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text('${b['name']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                      subtitle: Text(
                        '${t('Madeni wafanyakazi', 'Staff debt')}: TSh ${money(b['staffDebtTotal'])} · ${t('Idhini', 'Pending')}: ${b['pendingApprovals']}',
                        style: const TextStyle(fontSize: 12, color: _muted),
                      ),
                      trailing: _pill('${b['freshnessStatus']}',
                          b['freshnessStatus'] == 'Live' ? _tealSoft : _amberSoft,
                          b['freshnessStatus'] == 'Live' ? _teal : _amber),
                      onTap: () => _openInspector('${b['name']}', [
                        (t('Mauzo', 'Sales'), 'TSh ${money(b['sales'])}'),
                        (t('Makusanyo', 'Collected'), 'TSh ${money(b['fundsReceived'])}'),
                        (t('Madeni wateja', 'Customer debt'), 'TSh ${money(b['customerDebtTotal'])}'),
                        (t('Madeni wafanyakazi', 'Staff debt'), 'TSh ${money(b['staffDebtTotal'])}'),
                        (t('Thamani ya stoo', 'Stock value'), 'TSh ${money(b['stockValuation'])}'),
                        (t('Hali ya data', 'Freshness'), '${b['freshnessStatus']}'),
                      ], ['${t('Shughuli ya mwisho', 'Last activity')}: ${_fmtTime(b['lastActivityUtc'])}']),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chartCard(String title, List<(String, double)> entries, Color color) {
    final maxVal = entries.isEmpty ? 1.0 : entries.map((e) => e.$2).reduce(max).clamp(1.0, double.infinity);
    return _cardPanel(
      title: title,
      trailing: TextButton(
        onPressed: () => _openInspector(
          title,
          [for (final (k, v) in entries) (k, 'TSh ${money(v)}')],
          ['${entries.length} ${t('vipengele vilivyopimwa', 'data points measured')}'],
        ),
        child: Text(t('Maelezo', 'Details'), style: const TextStyle(fontSize: 12)),
      ),
      child: entries.isEmpty
          ? _emptyHint(t('Hakuna data kwenye kipindi hiki.', 'No data in this period.'))
          : Column(
              children: [
                for (final (lbl, val) in entries)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(child: Text(lbl, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600))),
                            const SizedBox(width: 8),
                            Text('TSh ${money(val)}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _muted, fontFeatures: _tabular)),
                          ],
                        ),
                        const SizedBox(height: 3),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: (val / maxVal).clamp(0.0, 1.0),
                            minHeight: 7,
                            backgroundColor: _canvas,
                            valueColor: AlwaysStoppedAnimation<Color>(color),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }

  // ==================== TAB 1: BUSINESS PERFORMANCE ====================

  Widget _buildPerformanceTab() {
    return _sectionShell(
      title: t('Utendaji wa biashara', 'Business performance'),
      subTabs: [
        _subTabBtn(t('Matawi', 'Branches'), _perfSub == 0, () => setState(() => _perfSub = 0)),
        _subTabBtn(t('Vipindi', 'Periods'), _perfSub == 1, () => setState(() => _perfSub = 1)),
        _subTabBtn(t('Zamu', 'Shifts'), _perfSub == 2, () => setState(() => _perfSub = 2)),
        _subTabBtn(t('Makundi & bidhaa', 'Categories & products'), _perfSub == 3, () => setState(() => _perfSub = 3)),
        _subTabBtn(t('Makadirio ya faida ghafi', 'Gross profit estimate'), _perfSub == 4, () => setState(() => _perfSub = 4)),
      ],
      child: switch (_perfSub) {
        1 => _simpleRowsTable(rows(_performance['periods']), [
            (t('Kipindi', 'Period'), (r) => '${r['label']}'),
            (t('Bili', 'Orders'), (r) => '${r['orders']}'),
            (t('Mauzo · TSh', 'Sales · TSh'), (r) => money(r['sales'])),
          ]),
        2 => _simpleRowsTable(rows(_performance['shifts']), [
            (t('Zamu', 'Shift'), (r) => '${r['shift']}'),
            (t('Bili', 'Orders'), (r) => '${r['orders']}'),
            (t('Mauzo · TSh', 'Sales · TSh'), (r) => money(r['sales'])),
          ]),
        3 => _simpleRowsTable(rows(_performance['products']), [
            (t('Bidhaa', 'Product'), (r) => '${r['name']}'),
            (t('Kundi', 'Category'), (r) => '${r['category']}'),
            (t('Idadi', 'Qty'), (r) => '${r['qtySold']}'),
            (t('Mapato', 'Revenue'), (r) => money(r['revenue'])),
          ], onRow: (p) => _openInspector('${p['name']}', [
            (t('Tawi', 'Branch'), '${p['branchName']}'),
            (t('Idadi iliyouzwa', 'Qty sold'), '${p['qtySold']}'),
            (t('Mapato', 'Revenue'), 'TSh ${money(p['revenue'])}'),
            (t('Gharama ya kununulia', 'Unit cost'), p['hasCompleteCost'] == true ? 'TSh ${money(p['costRecorded'])}' : t('Gharama haipo', 'Missing cost')),
            (t('Faida ghafi (makadirio)', 'Est. gross profit'), p['hasCompleteCost'] == true ? 'TSh ${money(p['estimatedGrossProfit'])}' : t('Haijakamilika', 'Incomplete')),
          ])),
        4 => _buildGrossProfitView(),
        _ => _simpleRowsTable(_branches, [
            (t('Tawi', 'Branch'), (r) => '${r['name']}'),
            (t('Mauzo', 'Sales'), (r) => money(r['sales'])),
            (t('Makusanyo', 'Collected'), (r) => money(r['fundsReceived'])),
            (t('Madeni wateja', 'Cust. debt'), (r) => money(r['customerDebtTotal'])),
            (t('Hali', 'Freshness'), (r) => '${r['freshnessStatus']}'),
          ], onRow: (b) => _openInspector('${b['name']}', [
            (t('Msimbo', 'Code'), '${b['code']}'),
            (t('Eneo', 'Location'), '${b['officeLocation']}'),
            (t('Mauzo', 'Sales'), 'TSh ${money(b['sales'])}'),
            (t('Makusanyo', 'Collected'), 'TSh ${money(b['fundsReceived'])}'),
            (t('Thamani ya stoo', 'Stock val'), 'TSh ${money(b['stockValuation'])}'),
          ])),
      },
    );
  }

  Widget _buildGrossProfitView() {
    final gp = mapOf(_performance['grossProfit']);
    final readiness = numVal(gp['readinessPct']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _infoBanner(t(
          'Utayari wa data za gharama: ${readiness.toStringAsFixed(1)}%. Bidhaa zisizo na gharama ya kununulia hazifanyiwi makadirio ya uongo.',
          'Profit data readiness: ${readiness.toStringAsFixed(1)}%. Items missing recorded purchase cost are excluded from profit estimates.',
        )),
        LinearProgressIndicator(
          value: (readiness / 100).clamp(0.0, 1.0),
          minHeight: 10,
          backgroundColor: _canvas,
          valueColor: AlwaysStoppedAnimation<Color>(readiness >= 90 ? _teal : _amber),
        ),
        const SizedBox(height: 14),
        _twoCol(
          _kpiCard(t('Mapato yenye gharama', 'Revenue with cost'), 'TSh ${money(gp['revenueWithCost'])}',
              '${intVal(gp['itemsWithCostCount'])} ${t('mistari', 'items')}', _teal),
          _kpiCard(t('Faida ghafi (makadirio)', 'Gross profit estimate'), 'TSh ${money(gp['estimatedGrossProfit'])}',
              'Margin: ${numVal(gp['grossMarginPct']).toStringAsFixed(1)}%', _plum),
        ),
        const SizedBox(height: 12),
        _detailRow(t('Jumla ya mapato', 'Total revenue'), 'TSh ${money(gp['totalRevenue'])}'),
        _detailRow(t('Gharama ya bidhaa (COGS)', 'Estimated COGS'), 'TSh ${money(gp['estimatedCostOfGoods'])}'),
        _detailRow(t('Mistari isiyo na gharama', 'Items missing cost'), '${intVal(gp['itemsMissingCostCount'])}'),
      ],
    );
  }

  // ==================== TAB 2: MONEY & DEBTS (Read-Only) ====================

  Widget _buildMoneyTab() {
    return _sectionShell(
      title: t('Fedha na madeni (Kusoma pekee)', 'Money & debts'),
      subTabs: [
        _subTabBtn(t('Makusanyo', 'Collections'), _moneySub == 0, () => setState(() => _moneySub = 0)),
        _subTabBtn(t('Madeni ya wateja', 'Customer debts'), _moneySub == 1, () => setState(() => _moneySub = 1)),
        _subTabBtn(t('Madeni ya wafanyakazi', 'Staff debts'), _moneySub == 2, () => setState(() => _moneySub = 2)),
        _subTabBtn(t('Malipo ya madeni', 'Debt payments'), _moneySub == 3, () => setState(() => _moneySub = 3)),
        _subTabBtn(t('Matumizi', 'Expenses'), _moneySub == 4, () => setState(() => _moneySub = 4)),
        _subTabBtn(t('Upungufu / ziada', 'Shortages / excesses'), _moneySub == 5, () => setState(() => _moneySub = 5)),
      ],
      child: switch (_moneySub) {
        1 => _simpleRowsTable(rows(_money['customerDebts']), [
            (t('Tawi', 'Branch'), (r) => '${r['branchName']}'),
            (t('Akaunti', 'Account'), (r) => '${r['accountName']}'),
            (t('Bili', 'Bills'), (r) => '${r['billCount']}'),
            (t('Deni · TSh', 'Remaining'), (r) => money(r['remainingTotal'])),
          ], onRow: (c) => _openInspector('${c['accountName']}', [
            (t('Tawi', 'Branch'), '${c['branchName']}'),
            (t('Awali', 'Original'), 'TSh ${money(c['originalTotal'])}'),
            (t('Imefutwa', 'Written off'), 'TSh ${money(c['writtenOffTotal'])}'),
            (t('Iliyobaki', 'Remaining'), 'TSh ${money(c['remainingTotal'])}'),
          ], [for (final b in rows(c['bills'])) '${b['orderId']}: ${money(b['remaining'])} / ${money(b['original'])}'])),
        2 => _simpleRowsTable(rows(_money['staffDebts']), [
            (t('Namba', 'Number'), (r) => '${r['number']}'),
            (t('Mfanyakazi', 'Staff'), (r) => '${r['staffName']}'),
            (t('Chanzo', 'Source'), (r) => '${r['sourceType']}'),
            (t('Iliyobaki', 'Remaining'), (r) => money(r['remainingAmountTzs'])),
            (t('Hali', 'Status'), (r) => '${r['status']}'),
          ], onRow: (d) => _openInspector('${d['number']} · ${d['staffName']}', [
            (t('Tawi', 'Branch'), '${d['branchName']}'),
            (t('Chanzo', 'Source'), '${d['sourceType']}'),
            (t('Awali', 'Original'), 'TSh ${money(d['originalAmountTzs'])}'),
            (t('Imelipwa', 'Paid'), 'TSh ${money(d['paidAmountTzs'])}'),
            (t('Iliyobaki', 'Remaining'), 'TSh ${money(d['remainingAmountTzs'])}'),
          ], [for (final e in rows(d['entries'])) '${e['kind']}: TSh ${money(e['amountTzs'])} (${e['reason']})'])),
        3 => _simpleRowsTable(rows(_money['debtPayments']), [
            (t('Tawi', 'Branch'), (r) => '${r['branchName']}'),
            (t('Akaunti', 'Account'), (r) => '${r['accountName']}'),
            (t('Njia', 'Method'), (r) => '${r['method']}'),
            (t('Kiasi · TSh', 'Amount'), (r) => money(r['amount'])),
          ]),
        4 => _simpleRowsTable(rows(_money['expenses']), [
            (t('Tawi', 'Branch'), (r) => '${r['branchName']}'),
            (t('Sababu', 'Reason'), (r) => '${r['reason']}'),
            (t('Kiasi · TSh', 'Amount'), (r) => money(r['amount'])),
            (t('Hali', 'Status'), (r) => '${r['status']}'),
          ], onRow: (e) => _openInspector(t('Matumizi', 'Expense'), [
            (t('Tawi', 'Branch'), '${e['branchName']}'),
            (t('Aliyeomba', 'Requested by'), '${e['requestedByName']}'),
            (t('Kiasi', 'Amount'), 'TSh ${money(e['amount'])}'),
            (t('Hali', 'Status'), '${e['status']}'),
            (t('Uamuzi', 'Decision'), '${e['decision'] ?? ''}'),
          ])),
        5 => _simpleRowsTable(rows(_money['shortagesExcesses']), [
            (t('Tawi', 'Branch'), (r) => '${r['branchName']}'),
            (t('Mhudumu', 'Waiter'), (r) => '${r['waiterName']}'),
            (t('Aina', 'Kind'), (r) => '${r['kind']}'),
            (t('Tofauti', 'Diff'), (r) => money(r['difference'])),
            (t('Hali', 'Status'), (r) => '${r['approvalStatus']}'),
          ], onRow: (s) => _openInspector('${s['kind']} · ${s['waiterName']}', [
            (t('Tawi', 'Branch'), '${s['branchName']}'),
            (t('Tofauti', 'Difference'), 'TSh ${money(s['difference'])}'),
            (t('Sababu', 'Reason'), '${s['reason']}'),
            (t('Hali', 'Approval'), '${s['approvalStatus']}'),
            (t('Deni la mfanyakazi?', 'Charged to staff debt?'), s['chargedToStaffDebt'] == true ? t('Ndiyo', 'Yes') : t('Hapana', 'No')),
          ])),
        _ => _simpleRowsTable(rows(_money['collections']), [
            (t('Tawi', 'Branch'), (r) => '${r['branchName']}'),
            (t('Mhudumu', 'Waiter'), (r) => '${r['waiterName'] ?? ''}'),
            (t('Njia', 'Method'), (r) => '${r['method']}'),
            (t('Kiasi · TSh', 'Amount'), (r) => money(r['amount'])),
          ]),
      },
    );
  }

  // ==================== TAB 3: STOCK & PURCHASES ====================

  Widget _buildStockTab() {
    return _sectionShell(
      title: t('Stoo na manunuzi', 'Stock & purchases'),
      subTabs: [
        _subTabBtn(t('Thamani ya stoo', 'Stock value'), _stockSub == 0, () => setState(() => _stockSub = 0)),
        _subTabBtn(t('Manunuzi', 'Purchases'), _stockSub == 1, () => setState(() => _stockSub = 1)),
        _subTabBtn(t('Gharama za wasambazaji', 'Supplier costs'), _stockSub == 2, () => setState(() => _stockSub = 2)),
        _subTabBtn(t('Zinazokaribia kuisha', 'Low stock'), _stockSub == 3, () => setState(() => _stockSub = 3)),
        _subTabBtn(t('Uharibifu & Hesabu', 'Damage & counts'), _stockSub == 4, () => setState(() => _stockSub = 4)),
      ],
      child: switch (_stockSub) {
        1 => _simpleRowsTable(rows(_stock['purchases']), [
            (t('Namba', 'Number'), (r) => '${r['number']}'),
            (t('Msambazaji', 'Supplier'), (r) => '${r['supplierName']}'),
            (t('Jumla · TSh', 'Total'), (r) => money(r['totalCostTzs'])),
            (t('Hali', 'Status'), (r) => '${r['status']}'),
          ], onRow: (p) => _openInspector('${p['number']}', [
            (t('Tawi', 'Branch'), '${p['branchName']}'),
            (t('Msambazaji', 'Supplier'), '${p['supplierName']}'),
            (t('Jumla', 'Total'), 'TSh ${money(p['totalCostTzs'])}'),
            (t('Hali', 'Status'), '${p['status']}'),
            (t('Meneja', 'Manager'), '${p['decidedByName'] ?? ''}'),
          ], [for (final l in rows(p['lines'])) '${l['productName']}: ${l['baseUnits']} ${l['baseUnit']} — TSh ${money(l['totalCostTzs'])}'])),
        2 => _simpleRowsTable(rows(_stock['supplierCosts']), [
            (t('Bidhaa', 'Product'), (r) => '${r['productName']}'),
            (t('Msambazaji', 'Supplier'), (r) => '${r['supplierName']}'),
            (t('Awali', 'Previous'), (r) => money(r['previousCostTzs'])),
            (t('Mpya', 'New'), (r) => money(r['newCostTzs'])),
          ]),
        3 => _simpleRowsTable(rows(_stock['lowStock']), [
            (t('Tawi', 'Branch'), (r) => '${r['branchName']}'),
            (t('Bidhaa', 'Product'), (r) => '${r['name']}'),
            (t('Stoo kuu', 'Main store'), (r) => '${r['mainStoreUnits']} ${r['baseUnit']}'),
            (t('Kiwango', 'Min'), (r) => '${r['minReorderPoint']}'),
          ]),
        4 => _simpleRowsTable(rows(_stock['damagesAndCounts']), [
            (t('Namba', 'Number'), (r) => '${r['number']}'),
            (t('Aina', 'Kind'), (r) => '${r['kind']}'),
            (t('Muhtasari', 'Summary'), (r) => '${r['summary']}'),
            (t('Thamani', 'Value'), (r) => money(r['value'])),
            (t('Hali', 'Status'), (r) => '${r['status']}'),
          ], onRow: (d) => _openInspector('${d['number']}', [
            (t('Tawi', 'Branch'), '${d['branchName']}'),
            (t('Sababu', 'Reason'), '${d['reason']}'),
            (t('Uamuzi wa meneja', 'Manager decision'), '${d['decision'] ?? ''} (${d['decidedByName'] ?? ''})'),
          ])),
        _ => _simpleRowsTable(rows(_stock['stockValue']), [
            (t('Tawi', 'Branch'), (r) => '${r['branchName']}'),
            (t('Bidhaa', 'Product'), (r) => '${r['name']}'),
            (t('Jumla', 'Total units'), (r) => '${r['totalUnits']} ${r['baseUnit']}'),
            (t('Thamani · TSh', 'Valuation'), (r) => money(r['valuation'])),
          ], onRow: (s) => _openInspector('${s['name']}', [
            (t('Msimbo', 'Code'), '${s['code']}'),
            (t('Stoo kuu', 'Main store'), '${s['mainStoreUnits']} ${s['baseUnit']}'),
            (t('Outlet', 'Outlets'), '${s['frontBarUnits']} ${s['baseUnit']}'),
            (t('Bei kununulia', 'Unit cost'), 'TSh ${money(s['costPriceTzs'])}'),
            (t('Thamani', 'Valuation'), 'TSh ${money(s['valuation'])}'),
          ])),
      },
    );
  }

  // ==================== TAB 4: REPORTS (9) & AUDIT ====================

  Widget _buildReportsTab() {
    return _sectionShell(
      title: t('Ripoti & Ukaguzi', 'Reports & Audit'),
      subTabs: [
        _subTabBtn(t('Ripoti (9)', 'Reports (9)'), _reportsSub == 0, () => setState(() => _reportsSub = 0)),
        _subTabBtn(t('Maamuzi ya meneja', 'Manager decisions'), _reportsSub == 1, () => setState(() => _reportsSub = 1)),
        _subTabBtn(t('Kumbukumbu ya ukaguzi', 'Audit trail'), _reportsSub == 2, () => setState(() => _reportsSub = 2)),
      ],
      child: switch (_reportsSub) {
        1 => _buildManagerDecisionsList(),
        2 => _buildAuditTrailList(),
        _ => _buildNineReportsView(),
      },
    );
  }

  Widget _buildNineReportsView() {
    final ds = OwnerReports.build(
      data: _data,
      reportKey: _reportKey,
      detailed: _reportDetailed,
      branchLabel: _selectedBranchLabel,
      from: _from,
      to: _to,
      sw: widget.isSwahili,
    );
    final totalPages = max(1, (ds.rows.length / _pageSize).ceil());
    final page = _reportPage.clamp(0, totalPages - 1);
    final pageRows = ds.rows.skip(page * _pageSize).take(_pageSize).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _twoCol(
          _labeledField(
            t('Chagua ripoti · aina 9', 'Report · 9 types'),
            DropdownButtonFormField<String>(
              value: _reportKey,
              isExpanded: true,
              decoration: _inputDeco(),
              items: [for (final k in OwnerReports.keys) DropdownMenuItem(value: k, child: Text(OwnerReports.label(k, widget.isSwahili)))],
              onChanged: (v) => setState(() {
                _reportKey = v ?? 'business_summary';
                _reportPage = 0;
              }),
            ),
          ),
          _labeledField(
            t('Muonekano', 'View'),
            DropdownButtonFormField<bool>(
              value: _reportDetailed,
              isExpanded: true,
              decoration: _inputDeco(),
              items: [
                DropdownMenuItem(value: false, child: Text(t('Muhtasari', 'Summary'))),
                DropdownMenuItem(value: true, child: Text(t('Maelezo kamili', 'Detailed'))),
              ],
              onChanged: (v) => setState(() {
                _reportDetailed = v ?? false;
                _reportPage = 0;
              }),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ElevatedButton(style: _primaryBtn(), onPressed: () => _load(silent: true), child: Text(t('Onyesha ripoti', 'Show report'))),
            for (final (fmt, lbl) in [('pdf', 'PDF'), ('xlsx', 'Excel'), ('printA4', 'Print A4'), ('print', 'Print 80 mm')])
              OutlinedButton(
                style: _outlineBtn(),
                onPressed: () async {
                  try {
                    await BarBill.report(ds.title, ds.headers, ds.rows, fmt, paperWidthMm: fmt == 'print' ? 80 : null);
                  } catch (e) {
                    widget.onNotify('$e', isError: true);
                  }
                },
                child: Text(lbl),
              ),
          ],
        ),
        const SizedBox(height: 12),
        _infoBanner('${ds.title} · ${ds.subtitle}\n${ds.note}'),
        _tableHeader([for (final h in ds.headers) (h, 1)]),
        if (pageRows.isEmpty)
          _emptyHint(t('Hakuna taarifa.', 'No records found.'))
        else
          for (final row in pageRows)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: _divider))),
              child: Row(
                children: [for (final cell in row) Expanded(child: Text(cell, style: const TextStyle(fontSize: 12.5, fontFeatures: _tabular)))],
              ),
            ),
        const SizedBox(height: 10),
        _pager(page, totalPages, ds.rows.length, (n) => setState(() => _reportPage = n)),
      ],
    );
  }

  Widget _buildManagerDecisionsList() {
    final totalPages = max(1, (_decisions.length / _pageSize).ceil());
    final page = _decisionsPage.clamp(0, totalPages - 1);
    final items = _decisions.skip(page * _pageSize).take(_pageSize).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _simpleRowsTable(items, [
          (t('Chanzo', 'Source'), (r) => '${r['source']}'),
          (t('Rejea', 'Ref'), (r) => '${r['reference']}'),
          (t('Aina', 'Type'), (r) => '${r['type']}'),
          (t('Meneja', 'Manager'), (r) => '${r['decidedByName'] ?? ''}'),
          (t('Hali', 'Status'), (r) => '${r['status']}'),
        ], onRow: (d) => _openInspector('${d['reference']}', [
          (t('Chanzo', 'Source'), '${d['source']}'),
          (t('Tawi', 'Branch'), '${d['branchName']}'),
          (t('Meneja', 'Manager'), '${d['decidedByName'] ?? ''}'),
          (t('Sababu ya uamuzi', 'Decision'), '${d['decision'] ?? ''}'),
          (t('Hali', 'Status'), '${d['status']}'),
        ])),
        const SizedBox(height: 10),
        _pager(page, totalPages, _decisions.length, (n) => setState(() => _decisionsPage = n)),
      ],
    );
  }

  Widget _buildAuditTrailList() {
    final filtered = _auditTrail.where((a) => _auditSourceFilter == 'ALL' || a['source'] == _auditSourceFilter).toList();
    final totalPages = max(1, (filtered.length / _pageSize).ceil());
    final page = _auditPage.clamp(0, totalPages - 1);
    final items = filtered.skip(page * _pageSize).take(_pageSize).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 6,
          children: [
            for (final src in ['ALL', 'Owner', 'Manager', 'Cashier', 'Storekeeper'])
              ChoiceChip(
                selected: _auditSourceFilter == src,
                selectedColor: _plumSoft,
                label: Text(src == 'ALL' ? t('Vyote', 'All') : src),
                onSelected: (_) => setState(() {
                  _auditSourceFilter = src;
                  _auditPage = 0;
                }),
              ),
          ],
        ),
        const SizedBox(height: 10),
        _simpleRowsTable(items, [
          (t('Chanzo', 'Source'), (r) => '${r['source']}'),
          (t('Mtumiaji', 'Actor'), (r) => '${r['actorName']}'),
          (t('Kitendo', 'Action'), (r) => '${r['action']}'),
          (t('Maelezo', 'Summary'), (r) => '${r['summary']}'),
        ], onRow: (a) => _openInspector('${a['action']}', [
          (t('Chanzo', 'Source'), '${a['source']}'),
          (t('Tawi', 'Branch'), '${a['branchName']}'),
          (t('Mtumiaji', 'Actor'), '${a['actorName']}'),
          (t('Muda', 'Time'), _fmtTime(a['createdAt'])),
          (t('Kabla', 'Before'), '${a['beforeSummary'] ?? ''}'),
          (t('Baada', 'After'), '${a['afterSummary'] ?? ''}'),
        ])),
        const SizedBox(height: 10),
        _pager(page, totalPages, filtered.length, (n) => setState(() => _auditPage = n)),
      ],
    );
  }

  // ==================== TAB 5: BUSINESS SETTINGS & ACCESS ====================

  Widget _buildSettingsTab() {
    return _sectionShell(
      title: t('Mipangilio ya biashara na ufikiaji', 'Business settings & access'),
      subTabs: [
        _subTabBtn(t('Matawi', 'Branches'), _settingsSub == 0, () => setState(() => _settingsSub = 0)),
        _subTabBtn(t('Watumiaji', 'Users'), _settingsSub == 1, () => setState(() => _settingsSub = 1)),
        _subTabBtn(t('Majukumu & ruhusa', 'Roles & permissions'), _settingsSub == 2, () => setState(() => _settingsSub = 2)),
        _subTabBtn(t('Sera za biashara', 'Business policies'), _settingsSub == 3, () => setState(() => _settingsSub = 3)),
        _subTabBtn(t('Kukasimu (Delegation)', 'Delegation'), _settingsSub == 4, () => setState(() => _settingsSub = 4)),
      ],
      child: switch (_settingsSub) {
        1 => _buildUsersSettings(),
        2 => _buildRolesMatrixView(),
        3 => _buildPoliciesSettings(),
        4 => _buildDelegationSettings(),
        _ => _buildBranchesSettings(),
      },
    );
  }

  Widget _buildBranchesSettings() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: ElevatedButton.icon(
            style: _primaryBtn(),
            onPressed: (_busy || _isOfflineCache) ? null : () => _openBranchForm(),
            icon: const Icon(Icons.add_business_outlined, size: 18),
            label: Text(t('+ Tawi jipya', '+ New branch')),
          ),
        ),
        const SizedBox(height: 12),
        for (final b in _allBranches)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: _divider))),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${b['name']} (${b['code']})', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                      Text('${b['officeLocation']} · ${b['isActive'] == true ? 'Active' : 'Inactive'}',
                          style: const TextStyle(fontSize: 12, color: _muted)),
                    ],
                  ),
                ),
                OutlinedButton(
                  style: _smallBtn(),
                  onPressed: (_busy || _isOfflineCache) ? null : () => _openBranchForm(existing: b),
                  child: Text(t('Angalia / Hariri', 'View / Edit')),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _openBranchForm({Map<String, dynamic>? existing}) async {
    final isEdit = existing != null;
    final codeCtrl = TextEditingController(text: '${existing?['code'] ?? ''}');
    final nameCtrl = TextEditingController(text: '${existing?['name'] ?? ''}');
    final locCtrl = TextEditingController(text: '${existing?['officeLocation'] ?? ''}');
    bool isActive = existing?['isActive'] != false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(isEdit ? t('Hariri tawi', 'Edit branch') : t('Tawi jipya', 'New branch')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: codeCtrl, enabled: !isEdit, decoration: _inputDeco(hint: t('Msimbo (mfano: MQ-ARUSHA)', 'Code (e.g. MQ-ARUSHA)'))),
              const SizedBox(height: 10),
              TextField(controller: nameCtrl, decoration: _inputDeco(hint: t('Jina la tawi', 'Branch name'))),
              const SizedBox(height: 10),
              TextField(controller: locCtrl, decoration: _inputDeco(hint: t('Eneo / Mji', 'Location / City'))),
              if (isEdit)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(t('Tawi linafanya kazi', 'Branch active')),
                  value: isActive,
                  onChanged: (v) => setDlg(() => isActive = v ?? true),
                ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('Ghairi', 'Cancel'))),
            ElevatedButton(style: _primaryBtn(), onPressed: () => Navigator.pop(ctx, true), child: Text(t('Hifadhi', 'Save'))),
          ],
        ),
      ),
    );
    if (ok == true) {
      await _exec(
        {
          'operation': isEdit ? 'UpdateBranch' : 'CreateBranch',
          if (isEdit) 'branchId': existing['id'],
          'code': codeCtrl.text.trim(),
          'name': nameCtrl.text.trim(),
          'officeLocation': locCtrl.text.trim(),
          if (isEdit) 'isActive': isActive,
        },
        okMessage: t('Tawi limehifadhiwa na kurekodiwa kwenye ukaguzi.', 'Branch saved and audited.'),
      );
    }
    codeCtrl.dispose();
    nameCtrl.dispose();
    locCtrl.dispose();
  }

  Widget _buildUsersSettings() {
    final users = rows(_gov['users']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: ElevatedButton.icon(
            style: _primaryBtn(),
            onPressed: (_busy || _isOfflineCache) ? null : () => _openUserForm(),
            icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
            label: Text(t('+ Mtumiaji mpya', '+ New user')),
          ),
        ),
        const SizedBox(height: 12),
        for (final u in users)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: _divider))),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${u['fullName']} (${u['employeeCode']})', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                      Text('${u['role']} · ${u['branchName']} · ${u['accountStatus']}',
                          style: const TextStyle(fontSize: 12, color: _muted)),
                    ],
                  ),
                ),
                Wrap(
                  spacing: 6,
                  children: [
                    OutlinedButton(style: _smallBtn(), onPressed: (_busy || _isOfflineCache) ? null : () => _openUserForm(existing: u), child: Text(t('Hariri', 'Edit'))),
                    if (u['accountStatus'] == 'Active')
                      OutlinedButton(
                        style: _smallBtn(),
                        onPressed: (_busy || _isOfflineCache) ? null : () => _openDisableUserDialog(u),
                        child: Text(t('Zima', 'Disable')),
                      ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _openUserForm({Map<String, dynamic>? existing}) async {
    final isEdit = existing != null;
    final nameCtrl = TextEditingController(text: '${existing?['fullName'] ?? ''}');
    final codeCtrl = TextEditingController(text: '${existing?['employeeCode'] ?? ''}');
    final emailCtrl = TextEditingController(text: '${existing?['email'] ?? ''}');
    final pwdCtrl = TextEditingController();
    final pinCtrl = TextEditingController();
    String role = '${existing?['role'] ?? 'WaiterFloorStaff'}';
    String? branchId = existing?['businessUnitId']?.toString() ?? (_allBranches.isNotEmpty ? '${_allBranches.first['id']}' : null);

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(isEdit ? t('Hariri ufikiaji', 'Edit user access') : t('Mtumiaji mpya', 'New user')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!isEdit) ...[
                TextField(controller: codeCtrl, decoration: _inputDeco(hint: 'EMP-099')),
                const SizedBox(height: 8),
                TextField(controller: nameCtrl, decoration: _inputDeco(hint: t('Jina kamili', 'Full name'))),
                const SizedBox(height: 8),
                TextField(controller: emailCtrl, decoration: _inputDeco(hint: 'name@magique.co.tz')),
                const SizedBox(height: 8),
                TextField(controller: pwdCtrl, obscureText: true, decoration: _inputDeco(hint: t('Nenosiri la awali (hiari)', 'Initial password (optional)'))),
                const SizedBox(height: 8),
                TextField(controller: pinCtrl, obscureText: true, keyboardType: TextInputType.number, maxLength: 4, decoration: _inputDeco(hint: t('PIN ya tarakimu 4 (hiari)', 'Initial 4-digit PIN (optional)'))),
                const SizedBox(height: 8),
              ],
              DropdownButtonFormField<String>(
                value: role,
                isExpanded: true,
                decoration: _inputDeco(),
                items: const [
                  DropdownMenuItem(value: 'BarOperationsManager', child: Text('Manager')),
                  DropdownMenuItem(value: 'MainStoreManager', child: Text('Storekeeper')),
                  DropdownMenuItem(value: 'BarCashier', child: Text('Cashier')),
                  DropdownMenuItem(value: 'WaiterFloorStaff', child: Text('Waiter')),
                  DropdownMenuItem(value: 'SystemAdministrator', child: Text('Admin')),
                ],
                onChanged: (v) => setDlg(() => role = v ?? role),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String?>(
                value: _allBranches.any((b) => '${b['id']}' == branchId) ? branchId : null,
                isExpanded: true,
                decoration: _inputDeco(),
                items: [for (final b in _allBranches) DropdownMenuItem(value: '${b['id']}', child: Text('${b['name']}'))],
                onChanged: (v) => setDlg(() => branchId = v),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('Ghairi', 'Cancel'))),
            ElevatedButton(style: _primaryBtn(), onPressed: () => Navigator.pop(ctx, true), child: Text(t('Hifadhi', 'Save'))),
          ],
        ),
      ),
    );
    if (ok == true) {
      final empCode = codeCtrl.text.trim();
      final initPwd = pwdCtrl.text.trim();
      final initPin = pinCtrl.text.trim();
      final res = await _exec(
        {
          'operation': isEdit ? 'UpdateUserAccess' : 'CreateUser',
          if (isEdit) 'userId': existing['id'] else 'employeeCode': empCode,
          if (!isEdit) 'fullName': nameCtrl.text.trim(),
          if (!isEdit) 'email': emailCtrl.text.trim(),
          if (!isEdit && initPwd.isNotEmpty) 'initialPassword': initPwd,
          if (!isEdit && initPin.isNotEmpty) 'initialPin': initPin,
          'role': role,
          if (branchId != null) 'branchId': branchId,
        },
        okMessage: t('Ufikiaji wa mtumiaji umehifadhiwa.', 'User access saved.'),
      );
      if (!isEdit && mounted && res != null && (res['initialPassword'] != null || res['initialPin'] != null)) {
        final createdUser = mapOf(res['user']);
        final shownCode = '${createdUser['employeeCode'] ?? empCode}';
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(t('Taarifa za kuingia za awali', 'Initial sign-in credentials')),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${t('Msimbo wa mfanyakazi', 'Employee code')}: $shownCode', style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                if (res['initialPassword'] != null)
                  SelectableText('${t('Nenosiri la awali', 'Initial password')}: ${res['initialPassword']}'),
                const SizedBox(height: 4),
                if (res['initialPin'] != null)
                  SelectableText('${t('PIN ya awali', 'Initial 4-digit PIN')}: ${res['initialPin']}'),
                const SizedBox(height: 10),
                Text(
                  t(
                    'Mtumiaji atalazimika kubadilisha nenosiri na PIN atakapoingia mara ya kwanza.',
                    'The user must change both password and PIN on their first sign-in.',
                  ),
                  style: const TextStyle(fontSize: 12, color: _muted),
                ),
              ],
            ),
            actions: [
              ElevatedButton(style: _primaryBtn(), onPressed: () => Navigator.pop(ctx), child: Text(t('Sawa', 'Done'))),
            ],
          ),
        );
      }
    }
    nameCtrl.dispose();
    codeCtrl.dispose();
    emailCtrl.dispose();
    pwdCtrl.dispose();
    pinCtrl.dispose();
  }

  Future<void> _openDisableUserDialog(Map<String, dynamic> u) async {
    final reasonCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${t('Zima akaunti', 'Disable user')} · ${u['fullName']}'),
        content: TextField(
          controller: reasonCtrl,
          maxLines: 2,
          decoration: _inputDeco(hint: t('Sababu ya lazima...', 'Mandatory reason...')),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('Ghairi', 'Cancel'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: _danger, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(t('Zima akaunti', 'Disable')),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _exec(
        {'operation': 'DisableUser', 'userId': u['id'], 'reason': reasonCtrl.text.trim()},
        okMessage: t('Akaunti imezimwa na kurekodiwa.', 'User disabled and audited.'),
      );
    }
    reasonCtrl.dispose();
  }

  Widget _buildRolesMatrixView() {
    final roles = rows(_gov['rolesMatrix']);
    return Column(
      children: [
        for (final r in roles)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('${r['displayName']}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
            subtitle: Text('${r['scope']}', style: const TextStyle(fontSize: 12, color: _muted)),
            trailing: OutlinedButton(
              style: _smallBtn(),
              onPressed: () => _openInspector(
                '${r['displayName']}',
                [
                  (t('Eneo', 'Scope'), '${r['scope']}'),
                  (t('Inaruhusiwa', 'Allowed'), (r['allowed'] as List? ?? []).join(' · ')),
                  (t('Hairuhusiwi', 'Restricted'), (r['restricted'] as List? ?? []).join(' · ')),
                ],
                [t('Muundo wa ruhusa za mfumo.', 'Authoritative system permissions matrix.')],
              ),
              child: Text(t('Ruhusa', 'Details')),
            ),
          ),
      ],
    );
  }

  Widget _buildPoliciesSettings() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _twoCol(
          _labeledField(t('Kiwango cha tahadhari ya stoo (units)', 'Low-stock alert threshold'), TextField(controller: _lowStockCtrl, keyboardType: TextInputType.number, decoration: _inputDeco())),
          _labeledField(t('Tahadhari ya upungufu (TSh)', 'Shortage alert threshold (TSh)'), TextField(controller: _shortageCtrl, keyboardType: TextInputType.number, decoration: _inputDeco())),
        ),
        const SizedBox(height: 10),
        _twoCol(
          _labeledField(t('Tahadhari ya matumizi makubwa (TSh)', 'High expense alert (TSh)'), TextField(controller: _highExpCtrl, keyboardType: TextInputType.number, decoration: _inputDeco())),
          _labeledField(t('Muda wa tawi kutokutuma data (dakika)', 'Branch stale threshold (min)'), TextField(controller: _staleMinCtrl, keyboardType: TextInputType.number, decoration: _inputDeco())),
        ),
        const SizedBox(height: 8),
        CheckboxListTile(contentPadding: EdgeInsets.zero, title: Text(t('Lazimisha PIN kwa idhini za Meneja', 'Require PIN for Manager approvals')), value: _reqPinMgr, onChanged: (v) => setState(() => _reqPinMgr = v ?? true)),
        CheckboxListTile(contentPadding: EdgeInsets.zero, title: Text(t('Lazimisha sababu wakati wa kuzima mtumiaji', 'Require reason to disable users')), value: _reqReasonDisable, onChanged: (v) => setState(() => _reqReasonDisable = v ?? true)),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: ElevatedButton(
            style: _primaryBtn(),
            onPressed: (_busy || _isOfflineCache)
                ? null
                : () => _exec({
                      'operation': 'SavePolicies',
                      'policies': {
                        'lowStockAlertUnits': int.tryParse(_lowStockCtrl.text.trim()) ?? 12,
                        'shortageAlertTzs': double.tryParse(_shortageCtrl.text.trim()) ?? 10000,
                        'highExpenseAlertTzs': double.tryParse(_highExpCtrl.text.trim()) ?? 100000,
                        'branchStaleMinutes': int.tryParse(_staleMinCtrl.text.trim()) ?? 60,
                        'requirePinForManagerApprovals': _reqPinMgr,
                        'requireReasonForUserDisable': _reqReasonDisable,
                        'autoLockIdleMinutes': int.tryParse(_autoLockCtrl.text.trim()) ?? 15,
                      },
                    }, okMessage: t('Sera za biashara zimehifadhiwa.', 'Business policies saved.')),
            child: Text(t('Hifadhi sera', 'Save policies')),
          ),
        ),
      ],
    );
  }

  Widget _buildDelegationSettings() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _infoBanner(t(
          'Mmiliki anachagua majukumu ambayo Admin anaweza kusimamia kwa niaba yake.',
          'Owner configures which governance tasks System Admin may perform.',
        )),
        CheckboxListTile(contentPadding: EdgeInsets.zero, title: Text(t('Admin anaweza kusimamia matawi', 'Admin can manage branches')), value: _admBranches, onChanged: (v) => setState(() => _admBranches = v ?? false)),
        CheckboxListTile(contentPadding: EdgeInsets.zero, title: Text(t('Admin anaweza kusimamia watumiaji', 'Admin can manage users')), value: _admUsers, onChanged: (v) => setState(() => _admUsers = v ?? true)),
        CheckboxListTile(contentPadding: EdgeInsets.zero, title: Text(t('Admin anaweza kusanidi printa', 'Admin can configure printers')), value: _admPrinters, onChanged: (v) => setState(() => _admPrinters = v ?? true)),
        CheckboxListTile(contentPadding: EdgeInsets.zero, title: Text(t('Admin anaweza kuangalia ukaguzi', 'Admin can view audit trail')), value: _admAudit, onChanged: (v) => setState(() => _admAudit = v ?? true)),
        const SizedBox(height: 8),
        TextField(controller: _delegationNoteCtrl, maxLines: 2, decoration: _inputDeco(hint: t('Maelezo ya ziada...', 'Delegation notes...'))),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: ElevatedButton(
            style: _primaryBtn(),
            onPressed: (_busy || _isOfflineCache)
                ? null
                : () => _exec({
                      'operation': 'SaveDelegation',
                      'delegation': {
                        'adminCanManageBranches': _admBranches,
                        'adminCanManageUsers': _admUsers,
                        'adminCanConfigurePrinters': _admPrinters,
                        'adminCanViewAudit': _admAudit,
                        'notes': _delegationNoteCtrl.text.trim(),
                      },
                    }, okMessage: t('Mipangilio ya kukasimu imehifadhiwa.', 'Delegation settings saved.')),
            child: Text(t('Hifadhi kukasimu', 'Save delegation')),
          ),
        ),
      ],
    );
  }

  // ==================== RIGHT-SIDE DETAILS | HISTORY INSPECTOR ====================

  Widget _buildInspectorPanel(Map<String, dynamic> info) {
    final details = info['details'] as List<(String, String)>;
    final history = info['history'] as List<String>;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border),
      ),
      child: Material(
        color: Colors.transparent,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text('${info['title']}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800))),
                IconButton(icon: const Icon(Icons.close_rounded, size: 19), onPressed: () => setState(() => _inspector = null)),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(child: _subTabBtn(t('Maelezo', 'Details'), _inspectorMode == 0, () => setState(() => _inspectorMode = 0))),
                const SizedBox(width: 8),
                Expanded(child: _subTabBtn(t('Historia', 'History'), _inspectorMode == 1, () => setState(() => _inspectorMode = 1))),
              ],
            ),
            const Divider(height: 18),
            if (_inspectorMode == 0)
              for (final (k, v) in details) _detailRow(k, v)
            else
              for (final h in history)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text('• $h', style: const TextStyle(fontSize: 12.5, color: _ink)),
                ),
          ],
        ),
      ),
    );
  }

  // ==================== SHARED HELPERS ====================

  Widget _simpleRowsTable(
    List<Map<String, dynamic>> items,
    List<(String, String Function(Map<String, dynamic>))> cols, {
    void Function(Map<String, dynamic>)? onRow,
  }) {
    if (items.isEmpty) return _emptyHint(t('Hakuna rekodi.', 'No records found.'));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _tableHeader([for (final (lbl, _) in cols) (lbl, 1), if (onRow != null) ('', 1)]),
        for (final r in items.take(30))
          Container(
            padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: _divider))),
            child: Row(
              children: [
                for (final (_, fn) in cols)
                  Expanded(child: Text(fn(r), overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontFeatures: _tabular))),
                if (onRow != null)
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: OutlinedButton(style: _smallBtn(), onPressed: () => onRow(r), child: Text(t('Maelezo', 'Details'))),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _sectionShell({required String title, List<Widget>? subTabs, required Widget child}) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 8,
            children: [
              Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: _ink)),
              _pill(t('Eneo la Mmiliki', 'Owner workspace'), _plumSoft, _plum),
            ],
          ),
          if (subTabs != null && subTabs.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: subTabs),
          ],
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(color: _surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: _border)),
            child: Material(color: Colors.transparent, child: child),
          ),
        ],
      );

  Widget _cardPanel({required String title, Widget? trailing, required Widget child}) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: _surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: _border)),
        child: Material(
          color: Colors.transparent,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [Expanded(child: Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800))), if (trailing != null) trailing]),
              const SizedBox(height: 8),
              child,
            ],
          ),
        ),
      );

  Widget _kpiCard(String label, String value, String sub, Color accent, {VoidCallback? onTap}) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: _rowTint, borderRadius: BorderRadius.circular(12), border: Border.all(color: _border)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _muted)),
              const SizedBox(height: 6),
              Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: accent, fontFeatures: _tabular)),
              const SizedBox(height: 4),
              Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, color: _muted)),
            ],
          ),
        ),
      );

  Widget _subTabBtn(String label, bool active, VoidCallback onTap) => OutlinedButton(
        style: OutlinedButton.styleFrom(
          backgroundColor: active ? _plumSoft : _surface,
          foregroundColor: active ? _plum : _ink,
          side: BorderSide(color: active ? _plum : _border),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
        ),
        onPressed: onTap,
        child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
      );

  Widget _twoCol(Widget left, Widget right) => LayoutBuilder(builder: (context, c) {
        if (c.maxWidth < 560) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [left, const SizedBox(height: 10), right]);
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: left), const SizedBox(width: 14), Expanded(child: right)]);
      });

  Widget _labeledField(String label, Widget field) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [Text(label, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: _muted)), const SizedBox(height: 5), field],
      );

  InputDecoration _inputDeco({String? hint, bool dense = false}) => InputDecoration(
        hintText: hint,
        isDense: dense,
        filled: true,
        fillColor: _surface,
        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: dense ? 8 : 11),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(9), borderSide: const BorderSide(color: _inputBorder)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(9), borderSide: const BorderSide(color: _inputBorder)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(9), borderSide: const BorderSide(color: _plum, width: 1.4)),
      );

  Widget _tableHeader(List<(String, int)> cols) => Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: _border, width: 1.2))),
        child: Row(children: [for (final (lbl, flex) in cols) Expanded(flex: flex, child: Text(lbl, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5)))]),
      );

  Widget _pager(int page, int totalPages, int totalItems, ValueChanged<int> onPage) => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text('$totalItems ${t('rekodi', 'records')} · ${t('Ukurasa', 'Page')} ${page + 1} / $totalPages', style: const TextStyle(fontSize: 12, color: _muted)),
          Row(children: [
            OutlinedButton(style: _smallBtn(), onPressed: page > 0 ? () => onPage(page - 1) : null, child: Text(t('Nyuma', 'Previous'))),
            const SizedBox(width: 6),
            OutlinedButton(style: _smallBtn(), onPressed: page + 1 < totalPages ? () => onPage(page + 1) : null, child: Text(t('Mbele', 'Next'))),
          ]),
        ],
      );

  Widget _pill(String label, Color bg, Color fg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
        child: Text(label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: fg)),
      );

  Widget _detailRow(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 130, child: Text(k, style: const TextStyle(fontSize: 12, color: _muted))),
          Expanded(child: Text(v, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: _ink))),
        ]),
      );

  Widget _infoBanner(String text) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: _plumSoft, borderRadius: BorderRadius.circular(10), border: Border.all(color: _plum.withOpacity(0.25))),
        child: Text(text, style: const TextStyle(fontSize: 12.5, color: _ink, fontWeight: FontWeight.w600)),
      );

  Widget _buildOfflineCacheBanner() => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: _amberSoft, borderRadius: BorderRadius.circular(10), border: Border.all(color: _amber.withOpacity(0.35))),
        child: Row(children: [
          const Icon(Icons.cloud_off_rounded, color: _amber, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              t('Data iliyohifadhiwa (Nje ya mtandao) · Kusoma pekee', 'Offline cached snapshot · Read-only until reconnected'),
              style: const TextStyle(color: _amber, fontWeight: FontWeight.w700, fontSize: 12.5),
            ),
          ),
          TextButton(onPressed: _load, child: Text(t('Jaribu tena', 'Retry'))),
        ]),
      );

  Widget _buildErrorBanner(String msg) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: _dangerSoft, borderRadius: BorderRadius.circular(10), border: Border.all(color: _danger.withOpacity(0.3))),
        child: Row(children: [
          const Icon(Icons.error_outline, color: _danger, size: 18),
          const SizedBox(width: 8),
          Expanded(child: Text(msg, style: const TextStyle(color: _danger, fontWeight: FontWeight.w600))),
          TextButton(onPressed: _load, child: Text(t('Jaribu tena', 'Retry'))),
        ]),
      );

  Widget _emptyHint(String msg) => Padding(padding: const EdgeInsets.symmetric(vertical: 14), child: Text(msg, style: const TextStyle(color: _muted, fontSize: 13)));

  ButtonStyle _primaryBtn() => ElevatedButton.styleFrom(backgroundColor: _plum, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)), textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13));

  ButtonStyle _outlineBtn({bool danger = false}) => OutlinedButton.styleFrom(backgroundColor: _surface, foregroundColor: danger ? _danger : _ink, side: BorderSide(color: danger ? _danger.withOpacity(0.4) : _border), padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)), textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5));

  ButtonStyle _smallBtn() => OutlinedButton.styleFrom(backgroundColor: _surface, foregroundColor: _ink, side: const BorderSide(color: _border), padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), minimumSize: Size.zero, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)), textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12));
}
