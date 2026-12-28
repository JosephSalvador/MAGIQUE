import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_hardware/services/bar_bill.dart';
import 'package:magique_hardware/services/workstation_hardware_store.dart';
import 'manager_reports.dart';

/// Unified operational Manager Workspace (`MAGIQUE · Meneja`).
/// Consolidates Overview BI, Approval Inbox (Waiter + Cashier + Storekeeper),
/// Operations (Bills, Cashier/Accounts, Expenses), Stock Oversight, 7 Reports,
/// Staff & Shifts (including separate Staff Debt Ledger), and Settings.
/// Owners / Managing Directors load with `readOnly: true` (server-enforced).
class ManagerWorkspace extends StatefulWidget {
  final BarWorkspaceSnapshot snapshot;
  final bool isSwahili;
  final bool readOnly;
  final VoidCallback onRefresh;
  final void Function(String message, {bool isError}) onNotify;
  final VoidCallback? onPrinterSettings;
  final VoidCallback? onLock;
  final VoidCallback? onSignOut;
  final VoidCallback? onLanguage;
  final VoidCallback? onQuickRegisterStaff;
  final Future<Map<String, dynamic>> Function(
      String action, Map<String, dynamic> body)? request;

  const ManagerWorkspace({
    super.key,
    required this.snapshot,
    required this.isSwahili,
    this.readOnly = false,
    required this.onRefresh,
    required this.onNotify,
    this.onPrinterSettings,
    this.onLock,
    this.onSignOut,
    this.onLanguage,
    this.onQuickRegisterStaff,
    this.request,
  });

  @override
  State<ManagerWorkspace> createState() => _ManagerWorkspaceState();
}

class _ManagerWorkspaceState extends State<ManagerWorkspace> {
  // Design tokens matching CashierWorkspace & StorekeeperWorkspace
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
  int _tab = 0; // 0 Overview, 1 Approvals, 2 Operations, 3 Stock, 4 Reports, 5 Staff
  bool _showSettings = false;
  int _opsSub = 0; // 0 Bills, 1 Cashier & accounts, 2 Expenses
  int _stockSub = 0; // 0 Balances & low, 1 Movements, 2 Pending store, 3 Valuation & expiry
  int _staffSub = 0; // 0 Automatic shifts, 1 Staff accounts, 2 Staff debts

  // Data state
  bool _loading = true;
  bool _busy = false;
  String? _error;
  Map<String, dynamic> _data = {};
  Timer? _poll;
  int _loadGen = 0;

  // Overview filters
  String _period = 'Today'; // Today | Yesterday | Week | Month
  String _overviewLoc = 'ALL';

  // Approvals inbox filters & review panel
  final _approvalSearchCtrl = TextEditingController();
  String _approvalSource = 'ALL'; // ALL | Waiter | Cashier | Storekeeper
  String _approvalStatus = 'Pending'; // Pending | Approved | Rejected | ALL
  String _approvalType = 'ALL';
  int _approvalPage = 0;
  Map<String, dynamic>? _selectedApproval;
  bool _chargeShortageToDebt = false;
  final _decisionCtrl = TextEditingController();
  final _pinCtrl = TextEditingController();

  // Operations — Bills filters & details
  final _billSearchCtrl = TextEditingController();
  String _billStatus = 'ALL';
  String _billWaiter = 'ALL';
  int _billPage = 0;
  Map<String, dynamic>? _selectedBill;

  // Stock oversight filters
  final _stockSearchCtrl = TextEditingController();
  String _stockLoc = 'ALL';
  bool _stockLowOnly = false;
  int _stockPage = 0;
  Map<String, dynamic>? _selectedProduct;

  // Reports & Audit
  String _reportKey = 'executive_summary';
  bool _reportDetailed = false;
  DateTime _reportFrom = DateTime(DateTime.now().year, DateTime.now().month, 1);
  DateTime _reportTo = DateTime.now();
  String? _reportWaiter;
  String _reportLoc = 'ALL';
  String _reportSource = 'ALL';
  int _reportPage = 0;

  // Staff & Debts
  final _staffSearchCtrl = TextEditingController();
  Map<String, dynamic>? _selectedDebt;

  String t(String sw, String en) => widget.isSwahili ? sw : en;
  String get _unit => widget.snapshot.businessUnitId ?? '';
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

  bool get _isReadOnly =>
      widget.readOnly || _data['actor']?['isReadOnly'] == true;
  String get _actorId => '${_data['actor']?['id'] ?? ''}';
  String get _actorName {
    final nm = '${_data['actor']?['fullName'] ?? ''}'.trim();
    return nm.isEmpty ? (widget.isSwahili ? 'Meneja' : 'Manager') : nm;
  }

  String get _venueName => '${_data['venueName'] ?? 'Magique Lounge'}';
  Map<String, dynamic> get _overview => mapOf(_data['overview']);
  List<Map<String, dynamic>> get _locations => rows(_data['locations']);
  List<Map<String, dynamic>> get _approvals => rows(_data['approvals']);
  List<Map<String, dynamic>> get _bills => rows(_data['bills']);
  Map<String, dynamic> get _cashier => mapOf(_data['cashierSummary']);
  Map<String, dynamic> get _store => mapOf(_data['storeSummary']);
  List<Map<String, dynamic>> get _staffRoster => rows(_data['staffRoster']);
  List<Map<String, dynamic>> get _staffDebts => rows(_data['staffDebts']);

  int get _pendingCount =>
      _approvals.where((a) => a['status'] == 'Pending').length;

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
    _poll = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!_busy) _load(silent: true);
    });
  }

  @override
  void didUpdateWidget(covariant ManagerWorkspace oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.snapshot.businessUnitId != widget.snapshot.businessUnitId) {
      _data = {};
      _selectedApproval = null;
      _selectedBill = null;
      _selectedProduct = null;
      _selectedDebt = null;
      _tab = 0;
      _showSettings = false;
      _load();
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    for (final c in [
      _approvalSearchCtrl,
      _decisionCtrl,
      _pinCtrl,
      _billSearchCtrl,
      _stockSearchCtrl,
      _staffSearchCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    final gen = ++_loadGen;
    if (_unit.isEmpty) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = t('Chagua eneo la biashara.', 'Select a business venue.');
        });
      }
      return;
    }
    if (!silent && mounted) setState(() => _loading = true);
    try {
      final res = await _call('manager/workspace', {});
      if (!mounted || gen != _loadGen) return;
      if (res['error'] != null) {
        setState(() {
          _loading = false;
          _error = '${res['error']}';
        });
        return;
      }
      setState(() {
        _data = res;
        _loading = false;
        _error = null;
        if (_selectedDebt != null) {
          _selectedDebt = _staffDebts
              .where((d) => d['id'] == _selectedDebt!['id'])
              .firstOrNull;
        }
      });
    } catch (e) {
      if (!mounted || gen != _loadGen) return;
      setState(() {
        _loading = false;
        _error = '$e';
      });
    }
  }

  Future<Map<String, dynamic>?> _exec(
    Map<String, dynamic> command, {
    String? okMessage,
  }) async {
    if (_busy || _isReadOnly) return null;
    setState(() => _busy = true);
    try {
      final body = {'requestId': _uuid(), ...command};
      final res = await _call('manager/command', body);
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
          const SizedBox(height: 10),
          _buildStatusStrip(),
          const SizedBox(height: 12),
          if (_isReadOnly)
            _infoBanner(
              t('Hali ya kusoma pekee (Owner / Managing Director) — huwezi kupitisha au kubadilisha rekodi.',
                  'Read-only oversight mode (Owner / Managing Director) — operational approvals and edits are disabled.'),
              amber: true,
            ),
          if (_error != null) _buildErrorBanner(_error!),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(48),
              child: Center(child: CircularProgressIndicator()),
            )
          else
            _buildBody(),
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
                t('MAGIQUE · Meneja', 'MAGIQUE · Manager'),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: _ink,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '$_venueName · $_actorName · ${_fmtDate(DateTime.now())}',
                style: const TextStyle(fontSize: 13, color: _muted),
              ),
            ],
          ),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              backgroundColor: _showSettings ? _plumSoft : _surface,
              foregroundColor: _showSettings ? _plum : _ink,
              side: BorderSide(color: _showSettings ? _plum : _border),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => setState(() => _showSettings = !_showSettings),
            icon: Icon(
              _showSettings ? Icons.arrow_back_rounded : Icons.person_outline_rounded,
              size: 17,
            ),
            label: Text(
              _showSettings
                  ? t('Rudi kazini', 'Back to workspace')
                  : '$_actorName · ${t('Akaunti', 'Account')}',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopNav() {
    final labels = [
      t('Muhtasari', 'Overview'),
      _pendingCount > 0
          ? '${t('Idhini', 'Approvals')} ($_pendingCount)'
          : t('Idhini', 'Approvals'),
      t('Uendeshaji', 'Operations'),
      t('Usimamizi wa stoo', 'Stock oversight'),
      t('Ripoti & Ukaguzi', 'Reports & Audit'),
      t('Wafanyakazi & Zamu', 'Staff & Shifts'),
    ];
    return LayoutBuilder(builder: (context, constraints) {
      if (constraints.maxWidth < 820) {
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (var i = 0; i < labels.length; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: _navPill(i, labels[i]),
                ),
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
    final active = !_showSettings && _tab == idx;
    return InkWell(
      onTap: () => setState(() {
        _showSettings = false;
        _tab = idx;
      }),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 44,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: active ? _plum : _surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: active ? _plum : _border),
        ),
        child: Text(
          label,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: active ? Colors.white : _ink,
          ),
        ),
      ),
    );
  }

  Widget _buildStatusStrip() {
    final snap = _fmtTime(_data['snapshotAt']);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _border),
      ),
      child: Row(
        children: [
          Icon(Icons.cloud_done_outlined, size: 15, color: _error == null ? _teal : _amber),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              snap.isEmpty
                  ? t('Inasubiri taarifa za server...', 'Waiting for live data...')
                  : t('Mtandaoni · Imesasishwa: $snap', 'Online · Last sync: $snap'),
              style: const TextStyle(fontSize: 12, color: _muted, fontWeight: FontWeight.w600),
            ),
          ),
          OutlinedButton.icon(
            style: _smallBtn(),
            onPressed: _busy ? null : () => _load(),
            icon: const Icon(Icons.refresh_rounded, size: 15),
            label: Text(t('Onyesha upya', 'Refresh')),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_showSettings) return _buildSettingsScreen();
    switch (_tab) {
      case 0:
        return _buildOverviewTab();
      case 1:
        return _buildApprovalsTab();
      case 2:
        return _buildOperationsTab();
      case 3:
        return _buildStockTab();
      case 4:
        return _buildReportsTab();
      case 5:
      default:
        return _buildStaffTab();
    }
  }

  // ==================== SETTINGS ====================

  Widget _buildSettingsScreen() {
    return _sectionShell(
      title: t('Mipangilio ya Meneja', 'Manager Settings'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _twoCol(
            _labeledField(
              t('Lugha', 'Language'),
              DropdownButtonFormField<bool>(
                value: widget.isSwahili,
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
                label: Text(
                  t('Mipangilio ya printa (A4 / 80 mm)', 'Workstation printer setup (A4 / 80 mm)'),
                  style: const TextStyle(color: _ink, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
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
                      widget.onNotify(
                        t('Chagua printa ya ripoti kwanza.', 'Configure the reports printer first.'),
                        isError: true,
                      );
                      return;
                    }
                    await BarBill.testPrinter(target);
                    widget.onNotify(t('Jaribio la printa limetumwa.', 'Test print submitted.'));
                  } catch (e) {
                    widget.onNotify('$e', isError: true);
                  }
                },
                child: Text(t('Jaribu printa', 'Test print')),
              ),
              if (widget.onLock != null)
                OutlinedButton(
                  style: _outlineBtn(),
                  onPressed: widget.onLock,
                  child: Text(t('Funga skrini', 'Lock screen')),
                ),
              if (widget.onSignOut != null)
                OutlinedButton(
                  style: _outlineBtn(danger: true),
                  onPressed: widget.onSignOut,
                  child: Text(t('Toka', 'Sign out')),
                ),
            ],
          ),
        ],
      ),
    );
  }

  // ==================== TAB 0: OVERVIEW BI ====================

  Widget _buildOverviewTab() {
    final salesValue = _period == 'Today'
        ? numVal(_overview['todaySales'])
        : numVal(_overview['totalSales']);
    final fundsValue = _period == 'Today'
        ? numVal(_overview['todayFunds'])
        : numVal(_overview['fundsReceived']);
    final pendingCount = intVal(_overview['pendingApprovalsCount']);
    final lowStockCount = intVal(_overview['lowStockCount']);
    final openBillsCount = intVal(_overview['openBillsCount']);
    final staffDebtTotal = numVal(_overview['staffDebtTotal']);

    final salesByDay = rows(_overview['salesByDay']);
    final byCat = rows(_overview['salesByCategory']);
    final topProds = rows(_overview['topProducts']);
    final payMix = rows(_overview['paymentMix']);
    final staffPerf = rows(_overview['staffPerformance']);

    final pendingPreview = _approvals.where((a) => a['status'] == 'Pending').take(5).toList();
    final lowProducts = rows(_store['products'])
        .where((p) => intVal(p['mainStoreUnits']) <= intVal(p['minReorderPoint']))
        .take(5)
        .toList();

    return _sectionShell(
      title: t('Muhtasari wa Biashara', 'Business Overview'),
      trailing: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final (k, lbl) in [
            ('Today', t('Leo', 'Today')),
            ('Week', t('Wiki hii', 'This week')),
            ('Month', t('Mwezi huu', 'This month')),
          ])
            ChoiceChip(
              selected: _period == k,
              selectedColor: _plumSoft,
              label: Text(lbl, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              onSelected: (_) => setState(() => _period = k),
            ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 4 KPI Cards
          LayoutBuilder(builder: (context, c) {
            final cols = c.maxWidth >= 920 ? 4 : (c.maxWidth >= 520 ? 2 : 1);
            final cards = [
              _kpiCard(
                _period == 'Today' ? t('Mauzo ya leo', 'Today sales') : t('Jumla ya mauzo', 'Total sales'),
                'TSh ${money(salesValue)}',
                '${t('Bili wazi', 'Open bills')}: $openBillsCount',
                _plum,
                onTap: () => setState(() {
                  _tab = 2;
                  _opsSub = 0;
                }),
              ),
              _kpiCard(
                _period == 'Today'
                    ? t('Fedha zilizopokelewa leo', 'Funds received today')
                    : t('Fedha zilizopokelewa', 'Funds received'),
                'TSh ${money(fundsValue)}',
                t('Bili zilizosainiwa hazijumuishwi hapa', 'Signed bills excluded until paid'),
                _teal,
                onTap: () => setState(() {
                  _tab = 2;
                  _opsSub = 1;
                }),
              ),
              _kpiCard(
                t('Zinasubiri idhini', 'Pending approvals'),
                '$pendingCount',
                t('Waiter · Cashier · Storekeeper', 'Waiter · Cashier · Storekeeper'),
                pendingCount > 0 ? _amber : _teal,
                onTap: () => setState(() => _tab = 1),
              ),
              _kpiCard(
                t('Tahadhari & Stoo', 'Low stock & Debts'),
                '$lowStockCount',
                '${t('Madeni ya wafanyakazi', 'Staff debts')}: TSh ${money(staffDebtTotal)}',
                lowStockCount > 0 ? _danger : _teal,
                onTap: () => setState(() {
                  _tab = 3;
                  _stockSub = 0;
                  _stockLowOnly = true;
                }),
              ),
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
          // Location filter bar for overview context
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 240,
                child: DropdownButtonFormField<String>(
                  value: _overviewLoc,
                  isExpanded: true,
                  decoration: _inputDeco(dense: true),
                  items: [
                    DropdownMenuItem(value: 'ALL', child: Text(t('Maeneo yote', 'All locations'))),
                    for (final l in _locations)
                      DropdownMenuItem(value: '${l['id']}', child: Text('${l['name']}')),
                  ],
                  onChanged: (v) => setState(() => _overviewLoc = v ?? 'ALL'),
                ),
              ),
              Text(
                '${t('Thamani ya stoo', 'Stock valuation')}: TSh ${money(_overview['stockValuation'])}',
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _muted, fontFeatures: _tabular),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // 5 BI Charts
          _twoCol(
            _barChartCard(
              t('1. Mwenendo wa mauzo kwa siku', '1. Daily sales trend'),
              [for (final s in salesByDay.take(10)) ('${s['date']}', numVal(s['total']))],
              _plum,
            ),
            _barChartCard(
              t('2. Mauzo kwa kundi', '2. Sales by category'),
              [for (final x in byCat) ('${x['category']}', numVal(x['total']))],
              _teal,
            ),
          ),
          const SizedBox(height: 12),
          _twoCol(
            _barChartCard(
              t('3. Bidhaa zinazouzwa zaidi', '3. Top selling products'),
              [for (final x in topProds) ('${x['name']}', numVal(x['total']))],
              _blue,
            ),
            _barChartCard(
              t('4. Njia za malipo', '4. Payment method mix'),
              [for (final x in payMix) ('${x['method']}', numVal(x['total']))],
              _amber,
            ),
          ),
          const SizedBox(height: 12),
          _barChartCard(
            t('5. Utendaji wa wahudumu', '5. Staff sales performance'),
            [for (final x in staffPerf) ('${x['name']}', numVal(x['sales']))],
            _plum,
          ),
          const SizedBox(height: 16),
          // Previews
          _twoCol(
            _cardPanel(
              title: t('Idhini zinazosubiri (${pendingPreview.length})', 'Pending approvals (${pendingPreview.length})'),
              trailing: TextButton(
                onPressed: () => setState(() => _tab = 1),
                child: Text(t('Fungua zote', 'Open inbox')),
              ),
              child: pendingPreview.isEmpty
                  ? _emptyHint(t('Hakuna ombi linalosubiri.', 'No pending requests.'))
                  : Column(
                      children: [
                        for (final a in pendingPreview)
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text('${a['reference']} · ${a['type']}',
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                            subtitle: Text('${a['requestedByName']} · ${a['source']}',
                                style: const TextStyle(fontSize: 12, color: _muted)),
                            trailing: OutlinedButton(
                              style: _smallBtn(),
                              onPressed: () => setState(() {
                                _tab = 1;
                                _selectedApproval = a;
                                _chargeShortageToDebt = false;
                              }),
                              child: Text(t('Kagua', 'Review')),
                            ),
                          ),
                      ],
                    ),
            ),
            _cardPanel(
              title: t('Bidhaa zinazokaribia kuisha (${lowProducts.length})', 'Low stock alerts (${lowProducts.length})'),
              trailing: TextButton(
                onPressed: () => setState(() {
                  _tab = 3;
                  _stockSub = 0;
                  _stockLowOnly = true;
                }),
                child: Text(t('Fungua stoo', 'Open stock')),
              ),
              child: lowProducts.isEmpty
                  ? _emptyHint(t('Bidhaa zote ziko juu ya kiwango cha chini.', 'All stock levels are healthy.'))
                  : Column(
                      children: [
                        for (final p in lowProducts)
                          Container(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: _divider))),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text('${p['name']}',
                                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                                ),
                                Text(
                                  '${p['mainStoreUnits']} / ${p['minReorderPoint']} ${p['baseUnit']}',
                                  style: const TextStyle(fontSize: 12.5, color: _danger, fontWeight: FontWeight.w700, fontFeatures: _tabular),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _barChartCard(String title, List<(String, double)> entries, Color color) {
    final maxVal = entries.isEmpty ? 1.0 : entries.map((e) => e.$2).reduce(max).clamp(1.0, double.infinity);
    return _cardPanel(
      title: title,
      child: entries.isEmpty
          ? _emptyHint(t('Hakuna data kwenye kipindi hiki.', 'No data in this period.'))
          : Column(
              children: [
                for (final (label, value) in entries)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(label, overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: _ink)),
                            ),
                            const SizedBox(width: 8),
                            Text('TSh ${money(value)}',
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _muted, fontFeatures: _tabular)),
                          ],
                        ),
                        const SizedBox(height: 3),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: (value / maxVal).clamp(0.0, 1.0),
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

  // ==================== TAB 1: UNIFIED APPROVAL INBOX ====================

  Widget _buildApprovalsTab() {
    final q = _approvalSearchCtrl.text.trim().toLowerCase();
    final types = _approvals.map((a) => '${a['type']}').toSet().toList()..sort();
    final filtered = _approvals.where((a) {
      if (_approvalSource != 'ALL' && a['source'] != _approvalSource) return false;
      if (_approvalStatus != 'ALL' && a['status'] != _approvalStatus) return false;
      if (_approvalType != 'ALL' && a['type'] != _approvalType) return false;
      if (q.isNotEmpty) {
        final hay = '${a['reference']} ${a['requestedByName']} ${a['summary']} ${a['type']}'.toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();
    final totalPages = max(1, (filtered.length / _pageSize).ceil());
    final page = _approvalPage.clamp(0, totalPages - 1);
    final pageItems = filtered.skip(page * _pageSize).take(_pageSize).toList();

    final main = _sectionShell(
      title: t('Idhini zote (Waiter · Cashier · Storekeeper)', 'Approval inbox - all sources'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _twoCol(
            _labeledField(
              t('Tafuta rejea / jina', 'Search reference / name'),
              TextField(
                controller: _approvalSearchCtrl,
                decoration: _inputDeco(),
                onChanged: (_) => setState(() => _approvalPage = 0),
              ),
            ),
            _labeledField(
              t('Chanzo', 'Source'),
              DropdownButtonFormField<String>(
                value: _approvalSource,
                decoration: _inputDeco(),
                items: [
                  DropdownMenuItem(value: 'ALL', child: Text(t('Vyanzo vyote', 'All sources'))),
                  const DropdownMenuItem(value: 'Waiter', child: Text('Waiter')),
                  const DropdownMenuItem(value: 'Cashier', child: Text('Cashier')),
                  const DropdownMenuItem(value: 'Storekeeper', child: Text('Storekeeper')),
                ],
                onChanged: (v) => setState(() {
                  _approvalSource = v ?? 'ALL';
                  _approvalPage = 0;
                }),
              ),
            ),
          ),
          const SizedBox(height: 10),
          _twoCol(
            _labeledField(
              t('Hali', 'Status'),
              DropdownButtonFormField<String>(
                value: _approvalStatus,
                decoration: _inputDeco(),
                items: [
                  DropdownMenuItem(value: 'Pending', child: Text(t('Inasubiri', 'Pending'))),
                  DropdownMenuItem(value: 'Approved', child: Text(t('Imeidhinishwa', 'Approved'))),
                  DropdownMenuItem(value: 'Rejected', child: Text(t('Imekataliwa', 'Rejected'))),
                  DropdownMenuItem(value: 'ALL', child: Text(t('Zote', 'All'))),
                ],
                onChanged: (v) => setState(() {
                  _approvalStatus = v ?? 'Pending';
                  _approvalPage = 0;
                }),
              ),
            ),
            _labeledField(
              t('Aina ya ombi', 'Request type'),
              DropdownButtonFormField<String>(
                value: _approvalType == 'ALL' || types.contains(_approvalType) ? _approvalType : 'ALL',
                decoration: _inputDeco(),
                items: [
                  DropdownMenuItem(value: 'ALL', child: Text(t('Aina zote', 'All types'))),
                  for (final tp in types) DropdownMenuItem(value: tp, child: Text(tp)),
                ],
                onChanged: (v) => setState(() {
                  _approvalType = v ?? 'ALL';
                  _approvalPage = 0;
                }),
              ),
            ),
          ),
          const SizedBox(height: 14),
          _tableHeader([
            (t('Rejea / Aina', 'Reference / Type'), 34),
            (t('Aliyetuma', 'Submitted by'), 24),
            (t('Kiasi / Hali', 'Amount / Status'), 24),
            ('', 18),
          ]),
          if (pageItems.isEmpty)
            _emptyHint(t('Hakuna maombi kwenye vichujio hivi.', 'No requests match these filters.'))
          else
            for (final a in pageItems)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
                decoration: BoxDecoration(
                  color: _selectedApproval?['id'] == a['id'] ? _plumSoft : null,
                  border: const Border(bottom: BorderSide(color: _divider)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      flex: 34,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${a['reference']}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                          Text('${a['type']}', style: const TextStyle(fontSize: 12, color: _muted)),
                        ],
                      ),
                    ),
                    Expanded(
                      flex: 24,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${a['requestedByName']}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                          Text('${a['source']}', style: const TextStyle(fontSize: 11.5, color: _muted)),
                        ],
                      ),
                    ),
                    Expanded(
                      flex: 24,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(numVal(a['amount']) != 0 ? 'TSh ${money(a['amount'])}' : '—',
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, fontFeatures: _tabular)),
                          _statusPill('${a['status']}'),
                        ],
                      ),
                    ),
                    Expanded(
                      flex: 18,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: OutlinedButton(
                          style: _smallBtn(),
                          onPressed: () => setState(() {
                            _selectedApproval = a;
                            _chargeShortageToDebt = false;
                            _decisionCtrl.clear();
                            _pinCtrl.clear();
                          }),
                          child: Text(t('Kagua', 'Review')),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          const SizedBox(height: 12),
          _pager(page, totalPages, filtered.length, (next) => setState(() => _approvalPage = next)),
        ],
      ),
    );

    if (_selectedApproval == null) return main;
    return _splitWithPanel(main, _buildApprovalReviewPanel(_selectedApproval!));
  }

  Widget _buildApprovalReviewPanel(Map<String, dynamic> a) {
    final isOwn = a['requestedBy'] == _actorId;
    final isPending = a['status'] == 'Pending';
    final canDecide = isPending && !isOwn && !_isReadOnly;
    final canChargeDebt = a['canChargeStaffDebt'] == true;

    return _panelContainer(
      title: t('Kagua ombi', 'Review request'),
      onClose: () => setState(() => _selectedApproval = null),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('${a['reference']}', style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
              _statusPill('${a['status']}'),
            ],
          ),
          const SizedBox(height: 8),
          _detailRow(t('Chanzo', 'Source'), '${a['source']}'),
          _detailRow(t('Aina', 'Type'), '${a['type']}'),
          _detailRow(t('Aliyetuma', 'Submitted by'), '${a['requestedByName']}'),
          _detailRow(t('Muda', 'Time'), _fmtTime(a['createdAt'])),
          if (numVal(a['amount']) != 0)
            _detailRow(t('Kiasi', 'Amount'), 'TSh ${money(a['amount'])}'),
          _detailRow(t('Muhtasari', 'Summary'), '${a['summary']}'),
          _detailRow(t('Sababu', 'Reason'), '${a['reason']}'),
          if (!isPending && '${a['decision'] ?? ''}'.isNotEmpty) ...[
            const Divider(height: 18),
            _detailRow(t('Uamuzi', 'Decision'), '${a['decision']} (${a['decidedByName'] ?? ''})'),
          ],
          if (isPending) ...[
            const Divider(height: 18),
            if (isOwn)
              _infoBanner(
                t('Huwezi kuidhinisha ombi ulilotuma mwenyewe.', 'You cannot approve your own request.'),
                amber: true,
              )
            else if (_isReadOnly)
              _infoBanner(t('Hali ya kusoma pekee.', 'Read-only mode.'), amber: true)
            else ...[
              if (canChargeDebt)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _amberSoft,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: _amber.withOpacity(0.3)),
                  ),
                  child: InkWell(
                    onTap: () => setState(() => _chargeShortageToDebt = !_chargeShortageToDebt),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Checkbox(
                          value: _chargeShortageToDebt,
                          activeColor: _plum,
                          onChanged: (v) => setState(() => _chargeShortageToDebt = v ?? false),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              t('Rekodi upungufu huu kama deni la mfanyakazi (daftari tofauti na akaunti za wateja)',
                                  'Charge shortage to Staff Debt Ledger (separate from customer accounts)'),
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _ink),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              _labeledField(
                t('Sababu ya uamuzi', 'Decision reason'),
                TextField(
                  controller: _decisionCtrl,
                  maxLines: 2,
                  decoration: _inputDeco(hint: t('Weka maelezo ya uamuzi...', 'Enter decision reason...')),
                ),
              ),
              const SizedBox(height: 10),
              _labeledField(
                t('PIN ya meneja', 'Manager PIN'),
                TextField(
                  controller: _pinCtrl,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  decoration: _inputDeco(hint: '••••'),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _teal,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                      ),
                      onPressed: (!canDecide || _busy) ? null : () => _submitDecision(a, true),
                      icon: const Icon(Icons.check_rounded, size: 17),
                      label: Text(t('Idhinisha', 'Approve')),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: _outlineBtn(danger: true),
                      onPressed: (!canDecide || _busy) ? null : () => _submitDecision(a, false),
                      icon: const Icon(Icons.close_rounded, size: 17),
                      label: Text(t('Kataa', 'Reject')),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }

  Future<void> _submitDecision(Map<String, dynamic> a, bool approve) async {
    final decision = _decisionCtrl.text.trim();
    final pin = _pinCtrl.text.trim();
    if (decision.isEmpty || pin.isEmpty) {
      widget.onNotify(
        t('Weka sababu ya uamuzi na PIN ya meneja.', 'Enter decision reason and manager PIN.'),
        isError: true,
      );
      return;
    }
    final res = await _exec(
      {
        'operation': 'DecideUnified',
        'source': a['source'],
        'resourceId': a['id'],
        'approve': approve,
        'decision': decision,
        'pin': pin,
        if (approve && _chargeShortageToDebt) 'chargeToStaffDebt': true,
      },
      okMessage: approve
          ? t('Ombi limeidhinishwa.', 'Request approved.')
          : t('Ombi limekataliwa.', 'Request rejected.'),
    );
    if (res != null && mounted) {
      setState(() {
        _selectedApproval = null;
        _chargeShortageToDebt = false;
        _decisionCtrl.clear();
        _pinCtrl.clear();
      });
    }
  }

  // ==================== TAB 2: OPERATIONS ====================

  Widget _buildOperationsTab() {
    final main = _sectionShell(
      title: t('Uendeshaji wa kila siku', 'Operations'),
      subTabs: [
        _subTabBtn(t('Bili na oda', 'Bills & orders'), _opsSub == 0, () => setState(() => _opsSub = 0)),
        _subTabBtn(t('Keshia & Akaunti', 'Cashier & accounts'), _opsSub == 1, () => setState(() => _opsSub = 1)),
        _subTabBtn(t('Usimamizi wa matumizi', 'Expenses oversight'), _opsSub == 2, () => setState(() => _opsSub = 2)),
      ],
      child: switch (_opsSub) {
        1 => _buildCashierOversight(),
        2 => _buildExpensesOversight(),
        _ => _buildBillsOversight(),
      },
    );
    if (_opsSub == 0 && _selectedBill != null) {
      return _splitWithPanel(main, _buildBillDetailsPanel(_selectedBill!));
    }
    return main;
  }

  Widget _buildBillsOversight() {
    final q = _billSearchCtrl.text.trim().toLowerCase();
    final waiters = _bills.map((b) => '${b['waiterName']}').toSet().toList()..sort();
    final filtered = _bills.where((b) {
      if (_billStatus != 'ALL' && b['paymentStatus'] != _billStatus && b['status'] != _billStatus) return false;
      if (_billWaiter != 'ALL' && b['waiterName'] != _billWaiter) return false;
      if (q.isNotEmpty) {
        final hay = '${b['number']} ${b['waiterName']} ${b['table']}'.toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();
    final totalPages = max(1, (filtered.length / _pageSize).ceil());
    final page = _billPage.clamp(0, totalPages - 1);
    final pageItems = filtered.skip(page * _pageSize).take(_pageSize).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _twoCol(
          _labeledField(
            t('Tafuta bili / meza / mhudumu', 'Search bill / table / waiter'),
            TextField(
              controller: _billSearchCtrl,
              decoration: _inputDeco(),
              onChanged: (_) => setState(() => _billPage = 0),
            ),
          ),
          _twoCol(
            _labeledField(
              t('Mhudumu', 'Waiter'),
              DropdownButtonFormField<String>(
                value: _billWaiter == 'ALL' || waiters.contains(_billWaiter) ? _billWaiter : 'ALL',
                decoration: _inputDeco(),
                items: [
                  DropdownMenuItem(value: 'ALL', child: Text(t('Wote', 'All waiters'))),
                  for (final w in waiters) DropdownMenuItem(value: w, child: Text(w)),
                ],
                onChanged: (v) => setState(() {
                  _billWaiter = v ?? 'ALL';
                  _billPage = 0;
                }),
              ),
            ),
            _labeledField(
              t('Hali', 'Status'),
              DropdownButtonFormField<String>(
                value: _billStatus,
                decoration: _inputDeco(),
                items: [
                  DropdownMenuItem(value: 'ALL', child: Text(t('Zote', 'All'))),
                  DropdownMenuItem(value: 'Unpaid', child: Text(t('Haijalipwa', 'Unpaid'))),
                  DropdownMenuItem(value: 'PartiallyPaid', child: Text(t('Nusu', 'Partial'))),
                  DropdownMenuItem(value: 'Paid', child: Text(t('Imelipwa', 'Paid'))),
                ],
                onChanged: (v) => setState(() {
                  _billStatus = v ?? 'ALL';
                  _billPage = 0;
                }),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        _tableHeader([
          (t('Bili / Meza', 'Bill / Table'), 24),
          (t('Mhudumu', 'Waiter'), 22),
          (t('Jumla', 'Net total'), 18),
          (t('Hali', 'Status'), 18),
          ('', 18),
        ]),
        if (pageItems.isEmpty)
          _emptyHint(t('Hakuna bili zilizopatikana.', 'No bills found.'))
        else
          for (final b in pageItems)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
              decoration: BoxDecoration(
                color: _selectedBill?['id'] == b['id'] ? _plumSoft : null,
                border: const Border(bottom: BorderSide(color: _divider)),
              ),
              child: Row(
                children: [
                  Expanded(
                    flex: 24,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${b['number']}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                        Text('${b['table']}', style: const TextStyle(fontSize: 11.5, color: _muted)),
                      ],
                    ),
                  ),
                  Expanded(flex: 22, child: Text('${b['waiterName']}', style: const TextStyle(fontSize: 13))),
                  Expanded(
                    flex: 18,
                    child: Text('TSh ${money(b['netTotal'])}',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, fontFeatures: _tabular)),
                  ),
                  Expanded(flex: 18, child: _statusPill('${b['paymentStatus']}')),
                  Expanded(
                    flex: 18,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: OutlinedButton(
                        style: _smallBtn(),
                        onPressed: () => setState(() => _selectedBill = b),
                        child: Text(t('Maelezo', 'Details')),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        const SizedBox(height: 12),
        _pager(page, totalPages, filtered.length, (next) => setState(() => _billPage = next)),
      ],
    );
  }

  Widget _buildBillDetailsPanel(Map<String, dynamic> b) {
    final items = rows(b['items']);
    return _panelContainer(
      title: '${t('Bili', 'Bill')} ${b['number']}',
      onClose: () => setState(() => _selectedBill = null),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _detailRow(t('Mhudumu', 'Waiter'), '${b['waiterName']}'),
          _detailRow(t('Meza', 'Table'), '${b['table']}'),
          _detailRow(t('Jumla halisi', 'Net total'), 'TSh ${money(b['netTotal'])}'),
          _detailRow(t('Imelipwa', 'Paid'), 'TSh ${money(b['paid'])}'),
          _detailRow(t('Iliyobaki', 'Remaining'), 'TSh ${money(b['remaining'])}'),
          const Divider(height: 16),
          for (final i in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                '${i['quantity']}× ${i['itemName']} — TSh ${money(i['lineTotalTzs'])}${i['isVoided'] == true ? ' (VOID)' : ''}',
                style: TextStyle(
                  fontSize: 12.5,
                  color: i['isVoided'] == true ? _muted : _ink,
                  decoration: i['isVoided'] == true ? TextDecoration.lineThrough : null,
                ),
              ),
            ),
          if (b['status'] != 'Voided') ...[
            const Divider(height: 16),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                style: _smallBtn(),
                icon: const Icon(Icons.print_outlined, size: 16),
                onPressed: () => _reprintBill(b),
                label: Text(t('Chapisha tena bili', 'Reprint bill')),
              ),
            ),
          ],
          if (!_isReadOnly && b['status'] != 'Voided') ...[
            const Divider(height: 18),
            Text(t('Hatua za Meneja (zinahitaji PIN)', 'Manager actions (PIN required)'),
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: _plum)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                OutlinedButton(
                  style: _smallBtn(),
                  onPressed: () => _openBillActionDialog(b, 'VoidItem'),
                  child: Text(t('Futa kipengee', 'Void item')),
                ),
                OutlinedButton(
                  style: _smallBtn(),
                  onPressed: () => _openBillActionDialog(b, 'Discount'),
                  child: Text(t('Punguzo', 'Discount')),
                ),
                OutlinedButton(
                  style: _smallBtn(),
                  onPressed: () => _openBillActionDialog(b, 'MoveTable'),
                  child: Text(t('Hamisha meza', 'Move table')),
                ),
                OutlinedButton(
                  style: _smallBtn(),
                  onPressed: () => _openBillActionDialog(b, 'ChangeWaiter'),
                  child: Text(t('Badili mhudumu', 'Change waiter')),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _reprintBill(Map<String, dynamic> b) async {
    final activeItems = rows(b['items']).where((i) => i['isVoided'] != true).toList();
    final payload = <String, dynamic>{
      'number': '${b['number'] ?? ''}',
      'table': '${b['table'] ?? ''}',
      'waiter': '${b['waiterName'] ?? ''}',
      'venue': '${_data['venueName'] ?? 'MAGIQUE'}',
      'time': '${b['createdAt'] ?? ''}',
      'total': numVal(b['total'] ?? b['netTotal']),
      'discount': numVal(b['discount']),
      'paid': b['paymentStatus'] == 'Paid',
      'paidAmount': numVal(b['paid']),
      'balance': numVal(b['remaining']),
      'receipt': b['paymentStatus'] == 'Paid',
      'isReprint': true,
      'items': [
        for (final i in activeItems)
          {
            'qty': intVal(i['quantity']),
            'name': '${i['itemName'] ?? ''}',
            'amount': numVal(i['lineTotalTzs']),
            'price': numVal(i['unitPriceTzs']),
          },
      ],
    };
    try {
      await BarBill.printCustomerBill(payload, copy: 1);
      if (mounted) widget.onNotify(t('Bili imetumwa kwenye printa.', 'Bill sent to printer.'));
    } catch (e) {
      if (mounted) widget.onNotify('$e', isError: true);
    }
  }

  Future<void> _openBillActionDialog(Map<String, dynamic> b, String actionType) async {
    final items = rows(b['items']).where((i) => i['isVoided'] != true).toList();
    String? selectedItemId = items.isNotEmpty ? '${items.first['id']}' : null;
    String? selectedWaiterId = _staffRoster.isNotEmpty ? '${_staffRoster.first['id']}' : null;
    final valCtrl = TextEditingController();
    final reasonCtrl = TextEditingController();
    final pinCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text('$actionType · ${b['number']}'),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (actionType == 'VoidItem' && items.isNotEmpty)
                  DropdownButtonFormField<String>(
                    value: selectedItemId,
                    decoration: _inputDeco(),
                    items: [
                      for (final i in items)
                        DropdownMenuItem(value: '${i['id']}', child: Text('${i['quantity']}× ${i['itemName']}')),
                    ],
                    onChanged: (v) => setDlg(() => selectedItemId = v),
                  ),
                if (actionType == 'Discount')
                  TextField(
                    controller: valCtrl,
                    keyboardType: TextInputType.number,
                    decoration: _inputDeco(hint: t('Kiasi cha punguzo (TSh)', 'Discount amount (TSh)')),
                  ),
                if (actionType == 'MoveTable')
                  TextField(
                    controller: valCtrl,
                    decoration: _inputDeco(hint: t('Meza mpya (mfano: VIP-2)', 'New table label (e.g. VIP-2)')),
                  ),
                if (actionType == 'ChangeWaiter')
                  DropdownButtonFormField<String>(
                    value: selectedWaiterId,
                    decoration: _inputDeco(),
                    items: [
                      for (final s in _staffRoster)
                        DropdownMenuItem(value: '${s['id']}', child: Text('${s['fullName']}')),
                    ],
                    onChanged: (v) => setDlg(() => selectedWaiterId = v),
                  ),
                const SizedBox(height: 10),
                TextField(
                  controller: reasonCtrl,
                  decoration: _inputDeco(hint: t('Sababu (lazima)', 'Reason (required)')),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: pinCtrl,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  decoration: _inputDeco(hint: t('PIN ya meneja', 'Manager PIN')),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('Ghairi', 'Cancel'))),
            ElevatedButton(
              style: _primaryBtn(),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(t('Tekeleza', 'Apply')),
            ),
          ],
        ),
      ),
    );
    if (ok == true) {
      await _exec(
        {
          'operation': 'ExecuteBillAction',
          'actionType': actionType,
          'orderId': b['id'],
          if (actionType == 'VoidItem' && selectedItemId != null) 'orderItemId': selectedItemId,
          if (actionType == 'Discount') 'amount': double.tryParse(valCtrl.text.trim()) ?? 0,
          if (actionType == 'MoveTable') 'newTableLabel': valCtrl.text.trim(),
          if (actionType == 'ChangeWaiter' && selectedWaiterId != null) 'staffId': selectedWaiterId,
          'reason': reasonCtrl.text.trim(),
          'pin': pinCtrl.text.trim(),
        },
        okMessage: t('Hatua imetekelezwa na kurekodiwa.', 'Bill action completed and audited.'),
      );
      if (mounted) setState(() => _selectedBill = null);
    }
    valCtrl.dispose();
    reasonCtrl.dispose();
    pinCtrl.dispose();
  }

  Widget _buildCashierOversight() {
    final accounts = rows(_cashier['accounts']);
    final receipts = rows(_cashier['receipts']).take(15).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _infoBanner(t(
          'Muonekano wa kusoma wa akaunti za wateja (signed bills) na risiti za keshia.',
          'Read-only oversight of customer signed-bill accounts and recent cashier receipts.',
        )),
        const SizedBox(height: 12),
        _twoCol(
          _cardPanel(
            title: t('Akaunti za madeni ya wateja (${accounts.length})', 'Customer signed accounts (${accounts.length})'),
            child: accounts.isEmpty
                ? _emptyHint(t('Hakuna akaunti za mkopo.', 'No customer accounts yet.'))
                : Column(
                    children: [
                      for (final a in accounts)
                        _detailRow('${a['name']}', 'TSh ${money(a['total'])}'),
                    ],
                  ),
          ),
          _cardPanel(
            title: t('Risiti za hivi karibuni (${receipts.length})', 'Recent cashier receipts (${receipts.length})'),
            child: receipts.isEmpty
                ? _emptyHint(t('Hakuna risiti bado.', 'No receipts yet.'))
                : Column(
                    children: [
                      for (final r in receipts)
                        _detailRow(
                          '${r['kind']} · ${r['method']}',
                          'TSh ${money(r['amount'])}',
                        ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildExpensesOversight() {
    final expReqs = rows(_cashier['requests']).where((r) => r['type'] == 'Expense').toList();
    final pending = expReqs.where((r) => r['status'] == 'Pending').toList();
    final approvedUnpaid = expReqs.where((r) => r['status'] == 'Approved').toList();
    final paid = expReqs.where((r) => r['status'] == 'Paid').toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _infoBanner(t(
          'Matumizi yaliyoidhinishwa hayajapunguza fedha mpaka keshia athibitishe malipo halisi.',
          'Approved expenses do not reduce funds until the cashier confirms actual payout.',
        )),
        const SizedBox(height: 12),
        _twoCol(
          _kpiCard(t('Inasubiri idhini', 'Pending approval'), '${pending.length}',
              'TSh ${money(pending.fold<double>(0, (s, x) => s + numVal(x['amount'])))}', _amber),
          _kpiCard(t('Imeidhinishwa, haijalipwa', 'Approved (unpaid)'), '${approvedUnpaid.length}',
              'TSh ${money(approvedUnpaid.fold<double>(0, (s, x) => s + numVal(x['amount'])))}', _blue),
        ),
        const SizedBox(height: 12),
        _cardPanel(
          title: t('Historia ya matumizi (${expReqs.length})', 'Expense register (${expReqs.length}) · Paid: ${paid.length}'),
          child: expReqs.isEmpty
              ? _emptyHint(t('Hakuna maombi ya matumizi.', 'No expense records.'))
              : Column(
                  children: [
                    for (final e in expReqs.take(20))
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: _divider))),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('${e['reason']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                                  Text('${e['requestedByName']} · TSh ${money(e['amount'])}',
                                      style: const TextStyle(fontSize: 12, color: _muted, fontFeatures: _tabular)),
                                ],
                              ),
                            ),
                            _statusPill('${e['status']}'),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  // ==================== TAB 3: STOCK OVERSIGHT ====================

  Widget _buildStockTab() {
    final main = _sectionShell(
      title: t('Usimamizi wa Stoo', 'Stock oversight'),
      subTabs: [
        _subTabBtn(t('Salio & Low stock', 'Balances & low stock'), _stockSub == 0, () => setState(() => _stockSub = 0)),
        _subTabBtn(t('Mienendo', 'Movements & audit'), _stockSub == 1, () => setState(() => _stockSub = 1)),
        _subTabBtn(t('Zinasubiri idhini', 'Pending store items'), _stockSub == 2, () => setState(() => _stockSub = 2)),
        _subTabBtn(t('Thamani & Expiry', 'Valuation & expiry'), _stockSub == 3, () => setState(() => _stockSub = 3)),
      ],
      child: switch (_stockSub) {
        1 => _buildStockMovements(),
        2 => _buildPendingStoreItems(),
        3 => _buildValuationAndExpiry(),
        _ => _buildStockBalances(),
      },
    );
    if (_stockSub == 0 && _selectedProduct != null) {
      return _splitWithPanel(main, _buildProductHistoryPanel(_selectedProduct!));
    }
    return main;
  }

  Widget _buildStockBalances() {
    final q = _stockSearchCtrl.text.trim().toLowerCase();
    final filtered = rows(_store['products']).where((p) {
      if (_stockLowOnly && intVal(p['mainStoreUnits']) > intVal(p['minReorderPoint'])) return false;
      if (q.isNotEmpty) {
        final hay = '${p['code']} ${p['name']} ${p['category']}'.toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();
    final totalPages = max(1, (filtered.length / _pageSize).ceil());
    final page = _stockPage.clamp(0, totalPages - 1);
    final pageItems = filtered.skip(page * _pageSize).take(_pageSize).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _twoCol(
          _labeledField(
            t('Tafuta bidhaa', 'Search product'),
            TextField(
              controller: _stockSearchCtrl,
              decoration: _inputDeco(),
              onChanged: (_) => setState(() => _stockPage = 0),
            ),
          ),
          _labeledField(
            t('Eneo', 'Location'),
            DropdownButtonFormField<String>(
              value: _stockLoc,
              decoration: _inputDeco(),
              items: [
                DropdownMenuItem(value: 'ALL', child: Text(t('Maeneo yote', 'All locations'))),
                for (final l in _locations)
                  DropdownMenuItem(value: '${l['id']}', child: Text('${l['name']}')),
              ],
              onChanged: (v) => setState(() {
                _stockLoc = v ?? 'ALL';
                _stockPage = 0;
              }),
            ),
          ),
        ),
        InkWell(
          onTap: () => setState(() {
            _stockLowOnly = !_stockLowOnly;
            _stockPage = 0;
          }),
          child: Row(
            children: [
              Checkbox(
                value: _stockLowOnly,
                activeColor: _plum,
                onChanged: (v) => setState(() {
                  _stockLowOnly = v ?? false;
                  _stockPage = 0;
                }),
              ),
              Text(t('Onyesha zinazokaribia kuisha pekee', 'Low stock only'),
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
            ],
          ),
        ),
        _tableHeader([
          (t('Bidhaa', 'Product'), 34),
          (t('Stoo kuu', 'Main store'), 18),
          (t('Bar/Jikoni', 'Outlets'), 18),
          (t('Thamani', 'Valuation'), 16),
          ('', 14),
        ]),
        for (final p in pageItems)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: _divider))),
            child: Row(
              children: [
                Expanded(
                  flex: 34,
                  child: Text('${p['code']} · ${p['name']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                ),
                Expanded(
                  flex: 18,
                  child: Text(
                    '${p['mainStoreUnits']} ${p['baseUnit']}',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: intVal(p['mainStoreUnits']) <= intVal(p['minReorderPoint']) ? _danger : _ink,
                    ),
                  ),
                ),
                Expanded(flex: 18, child: Text('${p['frontBarUnits']}', style: const TextStyle(fontSize: 13))),
                Expanded(
                  flex: 16,
                  child: Text('TSh ${money(intVal(p['totalUnits']) * numVal(p['costPriceTzs']))}',
                      style: const TextStyle(fontSize: 12.5, fontFeatures: _tabular)),
                ),
                Expanded(
                  flex: 14,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: OutlinedButton(
                      style: _smallBtn(),
                      onPressed: () => setState(() => _selectedProduct = p),
                      child: Text(t('Historia', 'History')),
                    ),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 10),
        _pager(page, totalPages, filtered.length, (next) => setState(() => _stockPage = next)),
      ],
    );
  }

  Widget _buildProductHistoryPanel(Map<String, dynamic> p) {
    final pid = '${p['id']}';
    final movs = rows(_store['movements']).where((m) => m['barProductId'] == pid).take(15).toList();
    return _panelContainer(
      title: '${p['name']}',
      onClose: () => setState(() => _selectedProduct = null),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _detailRow(t('Msimbo', 'Code'), '${p['code']}'),
          _detailRow(t('Stoo kuu', 'Main store'), '${p['mainStoreUnits']} ${p['baseUnit']}'),
          _detailRow(t('Bar/Jikoni', 'Outlets'), '${p['frontBarUnits']} ${p['baseUnit']}'),
          _detailRow(t('Bei kununulia', 'Unit cost'), 'TSh ${money(p['costPriceTzs'])}'),
          const Divider(height: 16),
          Text(t('Mienendo (${movs.length})', 'Recent movements (${movs.length})'),
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
          const SizedBox(height: 6),
          if (movs.isEmpty) _emptyHint(t('Hakuna mienendo bado.', 'No movements recorded.'))
          else
            for (final m in movs)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(
                  '${m['movementType']} · Stoo: ${m['deltaMainStoreUnits']} · Outlet: ${m['deltaFrontBarUnits']}',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
        ],
      ),
    );
  }

  Widget _buildStockMovements() {
    final movs = rows(_store['movements']).take(40).toList();
    if (movs.isEmpty) return _emptyHint(t('Hakuna mienendo ya stoo bado.', 'No stock movements yet.'));
    return Column(
      children: [
        _tableHeader([
          (t('Muda', 'Time'), 20),
          (t('Bidhaa', 'Product'), 28),
          (t('Aina', 'Type'), 22),
          (t('Stoo', 'Main'), 15),
          (t('Outlet', 'Outlet'), 15),
        ]),
        for (final m in movs)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: _divider))),
            child: Row(
              children: [
                Expanded(flex: 20, child: Text(_fmtTime(m['createdAt']), style: const TextStyle(fontSize: 11.5, color: _muted))),
                Expanded(flex: 28, child: Text('${m['productName']}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5))),
                Expanded(flex: 22, child: Text('${m['movementType']}', style: const TextStyle(fontSize: 12))),
                Expanded(flex: 15, child: Text('${m['deltaMainStoreUnits']}', style: const TextStyle(fontWeight: FontWeight.w700, fontFeatures: _tabular))),
                Expanded(flex: 15, child: Text('${m['deltaFrontBarUnits']}', style: const TextStyle(fontWeight: FontWeight.w700, fontFeatures: _tabular))),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildPendingStoreItems() {
    final pendingStore = _approvals
        .where((a) => a['source'] == 'Storekeeper' && a['status'] == 'Pending')
        .toList();
    if (pendingStore.isEmpty) {
      return _emptyHint(t('Hakuna maombi ya stoo yanayosubiri idhini.', 'No pending storekeeper submissions.'));
    }
    return Column(
      children: [
        for (final a in pendingStore)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('${a['reference']} · ${a['type']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
            subtitle: Text('${a['summary']} · ${a['requestedByName']}', style: const TextStyle(fontSize: 12, color: _muted)),
            trailing: ElevatedButton(
              style: _primaryBtn(),
              onPressed: () => setState(() {
                _tab = 1;
                _approvalSource = 'Storekeeper';
                _selectedApproval = a;
              }),
              child: Text(t('Kagua', 'Review')),
            ),
          ),
      ],
    );
  }

  Widget _buildValuationAndExpiry() {
    final expiry = rows(_store['expiryBatches']);
    final prices = rows(_store['priceChanges']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _kpiCard(
          t('Jumla ya thamani ya stoo', 'Total stock valuation'),
          'TSh ${money(_overview['stockValuation'])}',
          t('Kwa bei za kununulia zilizorekodiwa', 'At recorded purchase cost'),
          _plum,
        ),
        const SizedBox(height: 12),
        _twoCol(
          _cardPanel(
            title: t('Muda wa matumizi (Expiry)', 'Expiry batches (${expiry.length})'),
            child: expiry.isEmpty
                ? _emptyHint(t('Hakuna batches zenye expiry.', 'No expiry batches recorded.'))
                : Column(
                    children: [
                      for (final e in expiry.take(12))
                        _detailRow('${e['productName']}', '${e['expiryDate']} (${e['baseUnits']} ${e['baseUnit']})'),
                    ],
                  ),
          ),
          _cardPanel(
            title: t('Mabadiliko ya bei za kununulia', 'Purchase price changes (${prices.length})'),
            child: prices.isEmpty
                ? _emptyHint(t('Hakuna mabadiliko ya bei bado.', 'No price changes yet.'))
                : Column(
                    children: [
                      for (final p in prices.take(12))
                        _detailRow('${p['productName']}', 'TSh ${money(p['previousCostTzs'])} → ${money(p['newCostTzs'])}'),
                    ],
                  ),
          ),
        ),
      ],
    );
  }

  // ==================== TAB 4: 7 MANAGER REPORTS ====================

  Widget _buildReportsTab() {
    final dataset = ManagerReports.build(
      data: _data,
      reportKey: _reportKey,
      detailed: _reportDetailed,
      from: _reportFrom,
      to: _reportTo,
      sw: widget.isSwahili,
      waiterId: ManagerReports.usesWaiterFilter(_reportKey) ? _reportWaiter : null,
      locationId: ManagerReports.usesLocationFilter(_reportKey) ? _reportLoc : null,
      sourceFilter: ManagerReports.usesSourceFilter(_reportKey) ? _reportSource : null,
    );
    final totalRows = dataset.rows.length;
    final totalPages = max(1, (totalRows / _pageSize).ceil());
    final page = _reportPage.clamp(0, totalPages - 1);
    final pageRows = dataset.rows.skip(page * _pageSize).take(_pageSize).toList();

    return _sectionShell(
      title: t('Ripoti & Ukaguzi (aina 7)', 'Reports & Audit'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _twoCol(
            _labeledField(
              t('Ripoti · aina 7', 'Report · 7 types'),
              DropdownButtonFormField<String>(
                value: _reportKey,
                decoration: _inputDeco(),
                items: [
                  for (final k in ManagerReports.keys)
                    DropdownMenuItem(value: k, child: Text(ManagerReports.label(k, widget.isSwahili))),
                ],
                onChanged: (v) => setState(() {
                  _reportKey = v ?? 'executive_summary';
                  _reportPage = 0;
                }),
              ),
            ),
            _labeledField(
              t('Muonekano', 'View'),
              DropdownButtonFormField<bool>(
                value: _reportDetailed,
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
          const SizedBox(height: 10),
          _twoCol(
            _labeledField(t('Kuanzia tarehe', 'From date'), _dateBtn(_reportFrom, (d) => setState(() => _reportFrom = d))),
            _labeledField(t('Hadi tarehe', 'To date'), _dateBtn(_reportTo, (d) => setState(() => _reportTo = d))),
          ),
          if (ManagerReports.usesWaiterFilter(_reportKey) ||
              ManagerReports.usesLocationFilter(_reportKey) ||
              ManagerReports.usesSourceFilter(_reportKey)) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              runSpacing: 10,
              children: [
                if (ManagerReports.usesWaiterFilter(_reportKey))
                  SizedBox(
                    width: 260,
                    child: _labeledField(
                      t('Mfanyakazi', 'Staff / Waiter'),
                      DropdownButtonFormField<String>(
                        value: _reportWaiter ?? 'ALL',
                        decoration: _inputDeco(),
                        items: [
                          DropdownMenuItem(value: 'ALL', child: Text(t('Wote', 'All staff'))),
                          for (final s in _staffRoster)
                            DropdownMenuItem(value: '${s['id']}', child: Text('${s['fullName']}')),
                        ],
                        onChanged: (v) => setState(() {
                          _reportWaiter = v == 'ALL' ? null : v;
                          _reportPage = 0;
                        }),
                      ),
                    ),
                  ),
                if (ManagerReports.usesLocationFilter(_reportKey))
                  SizedBox(
                    width: 260,
                    child: _labeledField(
                      t('Eneo', 'Location'),
                      DropdownButtonFormField<String>(
                        value: _reportLoc,
                        decoration: _inputDeco(),
                        items: [
                          DropdownMenuItem(value: 'ALL', child: Text(t('Maeneo yote', 'All locations'))),
                          for (final l in _locations)
                            DropdownMenuItem(value: '${l['id']}', child: Text('${l['name']}')),
                        ],
                        onChanged: (v) => setState(() {
                          _reportLoc = v ?? 'ALL';
                          _reportPage = 0;
                        }),
                      ),
                    ),
                  ),
                if (ManagerReports.usesSourceFilter(_reportKey))
                  SizedBox(
                    width: 260,
                    child: _labeledField(
                      t('Chanzo', 'Source'),
                      DropdownButtonFormField<String>(
                        value: _reportSource,
                        decoration: _inputDeco(),
                        items: [
                          DropdownMenuItem(value: 'ALL', child: Text(t('Vyote', 'All sources'))),
                          const DropdownMenuItem(value: 'Manager', child: Text('Manager')),
                          const DropdownMenuItem(value: 'Cashier', child: Text('Cashier')),
                          const DropdownMenuItem(value: 'Storekeeper', child: Text('Storekeeper')),
                          const DropdownMenuItem(value: 'Waiter', child: Text('Waiter')),
                        ],
                        onChanged: (v) => setState(() {
                          _reportSource = v ?? 'ALL';
                          _reportPage = 0;
                        }),
                      ),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ElevatedButton(
                style: _primaryBtn(),
                onPressed: () => _load(silent: true),
                child: Text(t('Onyesha ripoti', 'Show report')),
              ),
              for (final (fmt, lbl) in [
                ('pdf', 'PDF'),
                ('xlsx', 'Excel'),
                ('print', 'Print 80 mm'),
                ('printA4', 'Print A4'),
              ])
                OutlinedButton(
                  style: _outlineBtn(),
                  onPressed: () async {
                    try {
                      await BarBill.report(dataset.title, dataset.headers, dataset.rows, fmt,
                          paperWidthMm: fmt == 'print' ? 80 : null);
                    } catch (e) {
                      widget.onNotify('$e', isError: true);
                    }
                  },
                  child: Text(lbl),
                ),
            ],
          ),
          const SizedBox(height: 14),
          _infoBanner('${dataset.title} · ${dataset.subtitle}\n${dataset.note}'),
          const SizedBox(height: 10),
          _tableHeader([for (final h in dataset.headers) (h, 1)]),
          if (pageRows.isEmpty)
            _emptyHint(t('Hakuna taarifa kwenye kipindi hiki.', 'No records found.'))
          else
            for (var r = 0; r < pageRows.length; r++)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
                decoration: BoxDecoration(
                  color: dataset.highlightLastRow && page == totalPages - 1 && r == pageRows.length - 1
                      ? _plumSoft
                      : null,
                  border: const Border(bottom: BorderSide(color: _divider)),
                ),
                child: Row(
                  children: [
                    for (final cell in pageRows[r])
                      Expanded(
                        child: Text(cell, style: const TextStyle(fontSize: 12.5, fontFeatures: _tabular)),
                      ),
                  ],
                ),
              ),
          const SizedBox(height: 10),
          _pager(page, totalPages, totalRows, (next) => setState(() => _reportPage = next)),
        ],
      ),
    );
  }

  // ==================== TAB 5: STAFF, AUTOMATIC SHIFTS & SEPARATE STAFF DEBTS ====================

  Widget _buildStaffTab() {
    final main = _sectionShell(
      title: t('Wafanyakazi & Zamu', 'Staff & Shifts'),
      subTabs: [
        _subTabBtn(t('Zamu za kiotomatiki', 'Automatic shifts'), _staffSub == 0, () => setState(() => _staffSub = 0)),
        _subTabBtn(t('Akaunti za wafanyakazi', 'Staff accounts'), _staffSub == 1, () => setState(() => _staffSub = 1)),
        _subTabBtn(t('Madeni ya wafanyakazi', 'Staff debts'), _staffSub == 2, () => setState(() => _staffSub = 2)),
      ],
      child: switch (_staffSub) {
        1 => _buildStaffAccounts(),
        2 => _buildStaffDebts(),
        _ => _buildAutomaticShifts(),
      },
    );
    if (_staffSub == 2 && _selectedDebt != null) {
      return _splitWithPanel(main, _buildStaffDebtPanel(_selectedDebt!));
    }
    return main;
  }

  Widget _buildAutomaticShifts() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _infoBanner(t(
          'Zamu huanza kiotomatiki mfanyakazi anapopokea oda ya kwanza. Kuongeza muda kunahitaji PIN ya meneja.',
          'Shifts start automatically on first accepted order. Extending a shift requires Manager PIN and reason.',
        )),
        const SizedBox(height: 12),
        _tableHeader([
          (t('Mfanyakazi', 'Staff'), 28),
          (t('Zamu', 'Shift'), 16),
          (t('Bili wazi', 'Open bills'), 14),
          (t('Mauzo leo', 'Today sales'), 20),
          ('', 22),
        ]),
        for (final s in _staffRoster)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: _divider))),
            child: Row(
              children: [
                Expanded(
                  flex: 28,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${s['fullName']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                      Text('${s['role']}', style: const TextStyle(fontSize: 11.5, color: _muted)),
                    ],
                  ),
                ),
                Expanded(flex: 16, child: _statusPill('${s['shiftStatus']}')),
                Expanded(flex: 14, child: Text('${s['openBills']}', style: const TextStyle(fontWeight: FontWeight.w700, fontFeatures: _tabular))),
                Expanded(flex: 20, child: Text('TSh ${money(s['todaySales'])}', style: const TextStyle(fontSize: 12.5, fontFeatures: _tabular))),
                Expanded(
                  flex: 22,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: _isReadOnly
                        ? const SizedBox.shrink()
                        : OutlinedButton(
                            style: _smallBtn(),
                            onPressed: () => _openExtendShiftDialog(s),
                            child: Text(t('Ongeza muda', 'Extend shift')),
                          ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _openExtendShiftDialog(Map<String, dynamic> staff) async {
    int mins = 60;
    final reasonCtrl = TextEditingController();
    final pinCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text('${t('Ongeza muda wa zamu', 'Extend shift')} · ${staff['fullName']}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                value: mins,
                decoration: _inputDeco(),
                items: const [
                  DropdownMenuItem(value: 30, child: Text('+30 min')),
                  DropdownMenuItem(value: 60, child: Text('+1 hour')),
                  DropdownMenuItem(value: 120, child: Text('+2 hours')),
                  DropdownMenuItem(value: 240, child: Text('+4 hours')),
                ],
                onChanged: (v) => setDlg(() => mins = v ?? 60),
              ),
              const SizedBox(height: 10),
              TextField(controller: reasonCtrl, decoration: _inputDeco(hint: t('Sababu', 'Reason'))),
              const SizedBox(height: 10),
              TextField(controller: pinCtrl, obscureText: true, keyboardType: TextInputType.number,
                  decoration: _inputDeco(hint: t('PIN ya meneja', 'Manager PIN'))),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('Ghairi', 'Cancel'))),
            ElevatedButton(style: _primaryBtn(), onPressed: () => Navigator.pop(ctx, true), child: Text(t('Hifadhi', 'Extend'))),
          ],
        ),
      ),
    );
    if (ok == true) {
      await _exec(
        {
          'operation': 'ExtendShift',
          'staffId': staff['id'],
          'durationMinutes': mins,
          'reason': reasonCtrl.text.trim(),
          'pin': pinCtrl.text.trim(),
        },
        okMessage: t('Muda wa zamu umeongezwa.', 'Shift extended and audited.'),
      );
    }
    reasonCtrl.dispose();
    pinCtrl.dispose();
  }

  Widget _buildStaffAccounts() {
    final q = _staffSearchCtrl.text.trim().toLowerCase();
    final filtered = _staffRoster.where((s) {
      if (q.isEmpty) return true;
      return '${s['fullName']} ${s['employeeCode']} ${s['role']}'.toLowerCase().contains(q);
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _infoBanner(t(
          'Kumbuka: Kufungua akaunti (Unlock) kunaondoa kufuli la login pekee — hakuondoi kizuizi cha zamu au deni la pesa.',
          'Note: Unlocking an account clears login lockout ONLY — it never clears cash/duty restrictions.',
        )),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _staffSearchCtrl,
                decoration: _inputDeco(hint: t('Tafuta mfanyakazi...', 'Search staff...')),
                onChanged: (_) => setState(() {}),
              ),
            ),
            if (!_isReadOnly && widget.onQuickRegisterStaff != null) ...[
              const SizedBox(width: 10),
              ElevatedButton.icon(
                style: _primaryBtn(),
                onPressed: widget.onQuickRegisterStaff,
                icon: const Icon(Icons.person_add_alt_1_rounded, size: 17),
                label: Text(t('+ Sajili mfanyakazi', '+ Register staff')),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        for (final s in filtered)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: _divider))),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${s['fullName']} (${s['employeeCode']})',
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                      Text(
                        '${s['role']} · ${s['accountStatus']}'
                        '${s['isLocked'] == true ? ' · LOCKED' : ''}'
                        '${s['isBarDutyBlocked'] == true ? ' · DUTY BLOCKED' : ''}',
                        style: const TextStyle(fontSize: 12, color: _muted),
                      ),
                    ],
                  ),
                ),
                if (!_isReadOnly)
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (s['isLocked'] == true)
                        OutlinedButton(
                          style: _smallBtn(),
                          onPressed: () => _confirmStaffAction(s, 'Unlock'),
                          child: Text(t('Fungua', 'Unlock')),
                        ),
                      OutlinedButton(
                        style: _smallBtn(),
                        onPressed: () => _confirmStaffAction(s, 'ResetPin'),
                        child: Text(t('Weka upya PIN', 'Reset PIN')),
                      ),
                      OutlinedButton(
                        style: _smallBtn(),
                        onPressed: () => _confirmStaffAction(
                          s,
                          s['accountStatus'] == 'Active' ? 'Deactivate' : 'Activate',
                        ),
                        child: Text(s['accountStatus'] == 'Active'
                            ? t('Zima', 'Deactivate')
                            : t('Washa', 'Activate')),
                      ),
                    ],
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _confirmStaffAction(Map<String, dynamic> s, String action) async {
    final pinCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('$action · ${s['fullName']}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (action == 'Unlock')
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  t('Unlock inaondoa kufuli la login tu — haiondoi vizuizi vya pesa au zamu.',
                      'Unlock clears login lockout only — it does not clear cash/duty restrictions.'),
                  style: const TextStyle(fontSize: 12.5, color: _amber, fontWeight: FontWeight.w600),
                ),
              ),
            TextField(
              controller: pinCtrl,
              obscureText: true,
              keyboardType: TextInputType.number,
              decoration: _inputDeco(hint: t('PIN ya meneja', 'Manager PIN')),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('Ghairi', 'Cancel'))),
          ElevatedButton(style: _primaryBtn(), onPressed: () => Navigator.pop(ctx, true), child: Text(t('Thibitisha', 'Confirm'))),
        ],
      ),
    );
    if (ok == true) {
      await _exec(
        {
          'operation': 'StaffAccountAction',
          'staffId': s['id'],
          'staffAction': action,
          'pin': pinCtrl.text.trim(),
        },
        okMessage: t('Akaunti imesasishwa.', 'Staff account updated.'),
      );
    }
    pinCtrl.dispose();
  }

  Widget _buildStaffDebts() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _infoBanner(t(
          'Daftari hili la madeni ya wafanyakazi liko TOFAUTI kabisa na akaunti za wateja (signed bills).',
          'This Staff Debt Ledger is completely SEPARATE from customer signed-bill debtor accounts.',
        )),
        const SizedBox(height: 12),
        if (!_isReadOnly)
          Align(
            alignment: Alignment.centerLeft,
            child: ElevatedButton.icon(
              style: _primaryBtn(),
              onPressed: _openNewStaffDebtDialog,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(t('+ Rekodi deni la mfanyakazi', '+ Record staff debt')),
            ),
          ),
        const SizedBox(height: 12),
        _tableHeader([
          (t('Namba / Mfanyakazi', 'Number / Staff'), 32),
          (t('Chanzo', 'Source'), 20),
          (t('Iliyobaki', 'Remaining'), 20),
          (t('Hali', 'Status'), 14),
          ('', 14),
        ]),
        if (_staffDebts.isEmpty)
          _emptyHint(t('Hakuna madeni ya wafanyakazi.', 'No staff debt records yet.'))
        else
          for (final d in _staffDebts)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
              decoration: BoxDecoration(
                color: _selectedDebt?['id'] == d['id'] ? _plumSoft : null,
                border: const Border(bottom: BorderSide(color: _divider)),
              ),
              child: Row(
                children: [
                  Expanded(
                    flex: 32,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${d['number']}', style: const TextStyle(fontSize: 11.5, color: _muted, fontFeatures: _tabular)),
                        Text('${d['staffName']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                      ],
                    ),
                  ),
                  Expanded(flex: 20, child: Text('${d['sourceType']}', style: const TextStyle(fontSize: 12.5))),
                  Expanded(
                    flex: 20,
                    child: Text('TSh ${money(d['remainingAmountTzs'])}',
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, fontFeatures: _tabular)),
                  ),
                  Expanded(flex: 14, child: _statusPill('${d['status']}')),
                  Expanded(
                    flex: 14,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: OutlinedButton(
                        style: _smallBtn(),
                        onPressed: () => setState(() => _selectedDebt = d),
                        child: Text(t('Maelezo', 'Details')),
                      ),
                    ),
                  ),
                ],
              ),
            ),
      ],
    );
  }

  Widget _buildStaffDebtPanel(Map<String, dynamic> d) {
    final entries = rows(d['entries']);
    final remaining = numVal(d['remainingAmountTzs']);
    return _panelContainer(
      title: '${d['number']} · ${d['staffName']}',
      onClose: () => setState(() => _selectedDebt = null),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _detailRow(t('Chanzo', 'Source'), '${d['sourceType']}'),
          _detailRow(t('Kiasi cha awali', 'Original'), 'TSh ${money(d['originalAmountTzs'])}'),
          _detailRow(t('Imelipwa', 'Paid'), 'TSh ${money(d['paidAmountTzs'])}'),
          _detailRow(t('Imefutwa', 'Written off'), 'TSh ${money(d['writtenOffAmountTzs'])}'),
          _detailRow(t('Iliyobaki', 'Remaining'), 'TSh ${money(remaining)}'),
          if (!_isReadOnly && remaining > 0) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    style: _primaryBtn(),
                    onPressed: () => _openDebtMutationDialog(d, isWriteOff: false),
                    child: Text(t('Rekodi malipo', 'Record payment')),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  style: _outlineBtn(danger: true),
                  onPressed: () => _openDebtMutationDialog(d, isWriteOff: true),
                  child: Text(t('Futa deni', 'Write off')),
                ),
              ],
            ),
          ],
          const Divider(height: 18),
          Text(t('Historia ya deni (${entries.length})', 'Entries (${entries.length})'),
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
          for (final e in entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                '${e['kind']} · TSh ${money(e['amountTzs'])} · ${e['reason']}',
                style: const TextStyle(fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _openNewStaffDebtDialog() async {
    String? staffId = _staffRoster.isNotEmpty ? '${_staffRoster.first['id']}' : null;
    String source = 'CashierShortage';
    final amtCtrl = TextEditingController();
    final reasonCtrl = TextEditingController();
    final pinCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(t('Rekodi deni la mfanyakazi', 'Record staff debt')),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: staffId,
                  decoration: _inputDeco(),
                  items: [
                    for (final s in _staffRoster)
                      DropdownMenuItem(value: '${s['id']}', child: Text('${s['fullName']}')),
                  ],
                  onChanged: (v) => setDlg(() => staffId = v),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: source,
                  decoration: _inputDeco(),
                  items: const [
                    DropdownMenuItem(value: 'CashierShortage', child: Text('Cashier shortage')),
                    DropdownMenuItem(value: 'StockShortage', child: Text('Stock shortage')),
                    DropdownMenuItem(value: 'Damage', child: Text('Breakage / Damage')),
                    DropdownMenuItem(value: 'Other', child: Text('Other')),
                  ],
                  onChanged: (v) => setDlg(() => source = v ?? 'Other'),
                ),
                const SizedBox(height: 10),
                TextField(controller: amtCtrl, keyboardType: TextInputType.number,
                    decoration: _inputDeco(hint: t('Kiasi (TSh)', 'Amount (TSh)'))),
                const SizedBox(height: 10),
                TextField(controller: reasonCtrl, decoration: _inputDeco(hint: t('Sababu', 'Reason'))),
                const SizedBox(height: 10),
                TextField(controller: pinCtrl, obscureText: true, keyboardType: TextInputType.number,
                    decoration: _inputDeco(hint: t('PIN ya meneja', 'Manager PIN'))),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('Ghairi', 'Cancel'))),
            ElevatedButton(style: _primaryBtn(), onPressed: () => Navigator.pop(ctx, true), child: Text(t('Hifadhi', 'Save'))),
          ],
        ),
      ),
    );
    if (ok == true && staffId != null) {
      await _exec(
        {
          'operation': 'RecordStaffDebtCharge',
          'staffId': staffId,
          'source': source,
          'amount': double.tryParse(amtCtrl.text.trim()) ?? 0,
          'reason': reasonCtrl.text.trim(),
          'pin': pinCtrl.text.trim(),
        },
        okMessage: t('Deni la mfanyakazi limerekodiwa.', 'Staff debt recorded.'),
      );
    }
    amtCtrl.dispose();
    reasonCtrl.dispose();
    pinCtrl.dispose();
  }

  Future<void> _openDebtMutationDialog(Map<String, dynamic> d, {required bool isWriteOff}) async {
    final amtCtrl = TextEditingController(text: numVal(d['remainingAmountTzs']).toStringAsFixed(0));
    final reasonCtrl = TextEditingController();
    final pinCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isWriteOff
            ? t('Futa deni · ${d['number']}', 'Write off debt · ${d['number']}')
            : t('Rekodi malipo · ${d['number']}', 'Record payment · ${d['number']}')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: amtCtrl, keyboardType: TextInputType.number,
                decoration: _inputDeco(hint: t('Kiasi (TSh)', 'Amount (TSh)'))),
            const SizedBox(height: 10),
            TextField(controller: reasonCtrl, decoration: _inputDeco(hint: t('Sababu / Maelezo', 'Reason'))),
            const SizedBox(height: 10),
            TextField(controller: pinCtrl, obscureText: true, keyboardType: TextInputType.number,
                decoration: _inputDeco(hint: t('PIN ya meneja', 'Manager PIN'))),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('Ghairi', 'Cancel'))),
          ElevatedButton(style: _primaryBtn(), onPressed: () => Navigator.pop(ctx, true), child: Text(t('Thibitisha', 'Confirm'))),
        ],
      ),
    );
    if (ok == true) {
      await _exec(
        {
          'operation': isWriteOff ? 'WriteOffStaffDebt' : 'RecordStaffDebtPayment',
          'resourceId': d['id'],
          'amount': double.tryParse(amtCtrl.text.trim()) ?? 0,
          'method': 'Cash',
          'reason': reasonCtrl.text.trim(),
          'pin': pinCtrl.text.trim(),
        },
        okMessage: isWriteOff
            ? t('Deni limefutwa na kurekodiwa.', 'Staff debt written off.')
            : t('Malipo ya deni yamekamilika.', 'Staff debt payment recorded.'),
      );
    }
    amtCtrl.dispose();
    reasonCtrl.dispose();
    pinCtrl.dispose();
  }

  // ==================== SHARED HELPERS ====================

  Widget _splitWithPanel(Widget main, Widget panel) {
    return LayoutBuilder(builder: (context, c) {
      if (c.maxWidth >= 1080) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 7, child: main),
            const SizedBox(width: 14),
            SizedBox(width: 370, child: panel),
          ],
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [panel, const SizedBox(height: 14), main],
      );
    });
  }

  Widget _panelContainer({required String title, required VoidCallback onClose, required Widget child}) {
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
                Expanded(child: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: _ink))),
                IconButton(icon: const Icon(Icons.close_rounded, size: 19), onPressed: onClose),
              ],
            ),
            const Divider(height: 14),
            child,
          ],
        ),
      ),
    );
  }

  Widget _sectionShell({required String title, Widget? trailing, List<Widget>? subTabs, required Widget child}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 10,
          runSpacing: 8,
          children: [
            Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: _ink)),
            trailing ?? _pill(t('Eneo la Meneja', 'Manager workspace'), _plumSoft, _plum),
          ],
        ),
        if (subTabs != null && subTabs.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: subTabs),
        ],
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: _surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _border),
          ),
          child: Material(color: Colors.transparent, child: child),
        ),
      ],
    );
  }

  Widget _cardPanel({required String title, Widget? trailing, required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _border),
      ),
      child: Material(
        color: Colors.transparent,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: _ink))),
                if (trailing != null) trailing,
              ],
            ),
            const SizedBox(height: 8),
            child,
          ],
        ),
      ),
    );
  }

  Widget _kpiCard(String label, String value, String sub, Color accent, {VoidCallback? onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _rowTint,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _muted)),
            const SizedBox(height: 6),
            Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: accent, fontFeatures: _tabular)),
            const SizedBox(height: 4),
            Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, color: _muted)),
          ],
        ),
      ),
    );
  }

  Widget _subTabBtn(String label, bool active, VoidCallback onTap) => OutlinedButton(
        style: OutlinedButton.styleFrom(
          backgroundColor: active ? _plumSoft : _surface,
          foregroundColor: active ? _plum : _ink,
          side: BorderSide(color: active ? _plum : _border),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
        ),
        onPressed: onTap,
        child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
      );

  Widget _twoCol(Widget left, Widget right) => LayoutBuilder(builder: (context, c) {
        if (c.maxWidth < 560) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [left, const SizedBox(height: 10), right],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [Expanded(child: left), const SizedBox(width: 14), Expanded(child: right)],
        );
      });

  Widget _labeledField(String label, Widget field) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: _muted)),
          const SizedBox(height: 5),
          field,
        ],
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

  Widget _dateBtn(DateTime current, ValueChanged<DateTime> onPicked) => OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          alignment: Alignment.centerLeft,
          minimumSize: const Size.fromHeight(46),
          side: const BorderSide(color: _inputBorder),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
        ),
        onPressed: () async {
          final picked = await showDatePicker(
            context: context,
            initialDate: current,
            firstDate: DateTime(2023),
            lastDate: DateTime(2035),
          );
          if (picked != null) onPicked(picked);
        },
        icon: const Icon(Icons.calendar_today_outlined, size: 16, color: _muted),
        label: Text(_fmtDate(current), style: const TextStyle(color: _ink, fontFeatures: _tabular)),
      );

  Widget _tableHeader(List<(String, int)> cols) => Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: _border, width: 1.2))),
        child: Row(
          children: [
            for (final (lbl, flex) in cols)
              Expanded(flex: flex, child: Text(lbl, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: _ink))),
          ],
        ),
      );

  Widget _pager(int page, int totalPages, int totalItems, ValueChanged<int> onPage) => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text('$totalItems ${t('rekodi', 'records')} · ${t('Ukurasa', 'Page')} ${page + 1} / $totalPages',
              style: const TextStyle(fontSize: 12, color: _muted, fontFeatures: _tabular)),
          Row(
            children: [
              OutlinedButton(style: _smallBtn(), onPressed: page > 0 ? () => onPage(page - 1) : null, child: Text(t('Nyuma', 'Previous'))),
              const SizedBox(width: 6),
              OutlinedButton(style: _smallBtn(), onPressed: page + 1 < totalPages ? () => onPage(page + 1) : null, child: Text(t('Mbele', 'Next'))),
            ],
          ),
        ],
      );

  Widget _statusPill(String status) {
    final (bg, fg) = switch (status) {
      'Approved' || 'Paid' || 'Active' || 'Settled' => (_tealSoft, _teal),
      'Rejected' || 'Locked' || 'Unpaid' || 'Voided' => (_dangerSoft, _danger),
      'WrittenOff' || 'Idle' => (_rowTint, _muted),
      _ => (_amberSoft, _amber),
    };
    return _pill(status, bg, fg);
  }

  Widget _pill(String label, Color bg, Color fg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
        child: Text(label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: fg)),
      );

  Widget _detailRow(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 125, child: Text(k, style: const TextStyle(fontSize: 12, color: _muted))),
            Expanded(child: Text(v, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: _ink))),
          ],
        ),
      );

  Widget _infoBanner(String text, {bool amber = false}) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: amber ? _amberSoft : _plumSoft,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: (amber ? _amber : _plum).withOpacity(0.25)),
        ),
        child: Text(text, style: const TextStyle(fontSize: 12.5, color: _ink, fontWeight: FontWeight.w600)),
      );

  Widget _buildErrorBanner(String msg) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: _dangerSoft,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _danger.withOpacity(0.3)),
        ),
        child: Row(
          children: [
            const Icon(Icons.error_outline, color: _danger, size: 18),
            const SizedBox(width: 8),
            Expanded(child: Text(msg, style: const TextStyle(color: _danger, fontWeight: FontWeight.w600))),
            TextButton(onPressed: _load, child: Text(t('Jaribu tena', 'Retry'))),
          ],
        ),
      );

  Widget _emptyHint(String msg) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Text(msg, style: const TextStyle(color: _muted, fontSize: 13)),
      );

  ButtonStyle _primaryBtn() => ElevatedButton.styleFrom(
        backgroundColor: _plum,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
      );

  ButtonStyle _outlineBtn({bool danger = false}) => OutlinedButton.styleFrom(
        backgroundColor: _surface,
        foregroundColor: danger ? _danger : _ink,
        side: BorderSide(color: danger ? _danger.withOpacity(0.4) : _border),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
      );

  ButtonStyle _smallBtn() => OutlinedButton.styleFrom(
        backgroundColor: _surface,
        foregroundColor: _ink,
        side: const BorderSide(color: _border),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        minimumSize: Size.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
      );
}
