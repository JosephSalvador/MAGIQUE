import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_core/core/services/bar_offline_till.dart';
import 'package:magique_hardware/services/bar_bill.dart';
import 'package:magique_hardware/services/workstation_hardware_store.dart';
import 'storekeeper_reports.dart';
import 'storekeeper_catalog_sheets.dart';

/// Storekeeper workspace matching the accepted Magique Storekeeper screens.
/// Covers Overview, Stock Balances + Stock Count, Receive Stock (with Drafts,
/// Packaging Conversion & Suppliers), One-Way Transfer, Damage/Wastage +
/// Approval Status, 12 Reports (PDF/Excel/80mm/A4), Settings, and Manager
/// Store Approvals mode (`managerApprovalsOnly: true`).
class StorekeeperWorkspace extends StatefulWidget {
  final BarWorkspaceSnapshot snapshot;
  final bool isSwahili;
  final VoidCallback onRefresh;
  final void Function(String message, {bool isError}) onNotify;
  final VoidCallback? onPrinterSettings;
  final VoidCallback? onLock;
  final VoidCallback? onSignOut;
  final VoidCallback? onLanguage;
  final bool managerApprovalsOnly;
  final Future<Map<String, dynamic>> Function(
      String action, Map<String, dynamic> body)? request;

  const StorekeeperWorkspace({
    super.key,
    required this.snapshot,
    required this.isSwahili,
    required this.onRefresh,
    required this.onNotify,
    this.onPrinterSettings,
    this.onLock,
    this.onSignOut,
    this.onLanguage,
    this.managerApprovalsOnly = false,
    this.request,
  });

  @override
  State<StorekeeperWorkspace> createState() => _StorekeeperWorkspaceState();
}

class _PackOption {
  final String label;
  final int factor;
  const _PackOption(this.label, this.factor);
}

class _StorekeeperWorkspaceState extends State<StorekeeperWorkspace> {
  // Design tokens matching the Magique Storekeeper & Cashier design system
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
  static const Color _danger = Color(0xFFDC2626);
  static const Color _dangerSoft = Color(0xFFFEF2F2);
  static const Color _rowTint = Color(0xFFF8FAFC);

  static const _tabular = [FontFeature.tabularFigures()];
  static const String _mainStoreId = 'MAIN_STORE';
  static const String _generalSupplierId = '00000000-0000-0000-0000-000000000001';
  static const int _pageSize = 15;

  // Navigation
  int _tab = 0; // 0 Overview, 1 Stock, 2 Receive, 3 Transfer, 4 Adjustments, 5 Reports
  bool _showSettings = false;
  int _stockSub = 0; // 0 Balances, 1 Stock count, 2 Bidhaa & Categories, 3 Maombi ya kufuta
  bool _catalogShowCategories = false;
  int _receiveSub = 0; // 0 New, 1 Drafts, 2 History, 3 Suppliers
  int _transferSub = 0; // 0 New, 1 Drafts, 2 History
  int _adjustSub = 0; // 0 Damage/Wastage, 1 Approval status
  String _approvalFilter = 'All';

  // Catalog filters & pagination
  final _catalogSearchCtrl = TextEditingController();
  String _catalogCategory = 'ALL';
  int _catalogPage = 0;
  bool _showInlineSupplier = false;
  final _rcvNotesCtrl = TextEditingController();

  // Data state
  bool _loading = true;
  bool _busy = false;
  String? _error;
  Map<String, dynamic> _data = {};
  Timer? _poll;
  int _loadGen = 0;

  // Right-side Details / History drawer state
  Map<String, dynamic>? _inspector; // {'kind': 'product'|'receiving'|'transfer'|'stockCount'|'damage'|'approval', 'item': ...}

  // Stock Balances filters & pagination
  final _stockSearchCtrl = TextEditingController();
  String _stockGroup = 'ALL';
  String _stockLoc = _mainStoreId;
  bool _stockLowOnly = false;
  int _stockPage = 0;

  // Stock Count state
  String _countLoc = _mainStoreId;
  final _countSearchCtrl = TextEditingController();
  final _countReasonCtrl = TextEditingController();
  final Map<String, TextEditingController> _countQtyCtrls = {};
  final Set<String> _countedProductIds = {};
  int _countPage = 0;

  // Receive Stock state
  String? _rcvDraftId;
  String _rcvDocCode = '';
  String _rcvSupplierId = _generalSupplierId;
  String _rcvLocId = _mainStoreId;
  DateTime _rcvDate = DateTime.now();
  final _rcvRefCtrl = TextEditingController();
  final _rcvSearchCtrl = TextEditingController();
  String _rcvGroup = 'ALL';
  int _rcvPage = 0;
  String? _rcvSelectedProductId;
  int _rcvPackFactor = 1;
  String _rcvPackLabel = 'Bottle';
  final _rcvQtyCtrl = TextEditingController(text: '1');
  final _rcvCostCtrl = TextEditingController();
  final _rcvExpiryCtrl = TextEditingController();
  final List<Map<String, dynamic>> _rcvLines = [];

  // Quick supplier registration
  final _newSupplierCtrl = TextEditingController();

  // Transfer state
  String? _trfDraftId;
  String _trfDocCode = '';
  String? _trfDestLocId;
  DateTime _trfDate = DateTime.now();
  final _trfRefCtrl = TextEditingController();
  final _trfReceiverCtrl = TextEditingController();
  final _trfSearchCtrl = TextEditingController();
  String _trfGroup = 'ALL';
  int _trfPage = 0;
  String? _trfSelectedProductId;
  int _trfPackFactor = 1;
  String _trfPackLabel = 'Bottle';
  final _trfQtyCtrl = TextEditingController(text: '1');
  final List<Map<String, dynamic>> _trfLines = [];

  // Damage / Wastage state
  String _dmgLocId = _mainStoreId;
  String? _dmgProductId;
  String _dmgCategory = 'Breakage';
  final _dmgSearchCtrl = TextEditingController();
  final _dmgQtyCtrl = TextEditingController();
  final _dmgReasonCtrl = TextEditingController();

  // Reports state
  String _reportKey = 'balances';
  bool _reportDetailed = false;
  String _reportLocId = 'ALL';
  DateTime _reportFrom = DateTime(DateTime.now().year, DateTime.now().month, 1);
  DateTime _reportTo = DateTime.now();
  int _reportPage = 0;

  // Manager approval decision
  final _decisionCtrl = TextEditingController();
  final _pinCtrl = TextEditingController();

  String t(String sw, String en) => widget.isSwahili ? sw : en;
  String get _unit => widget.snapshot.businessUnitId ?? '';
  String money(Object? v) =>
      BarBill.money(v is num ? v : num.tryParse('$v') ?? 0);
  double numVal(Object? v) =>
      v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
  int intVal(Object? v) =>
      v is int ? v : (v is num ? v.round() : int.tryParse('$v') ?? 0);
  List<Map<String, dynamic>> rows(Object? v) => v is List
      ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
      : [];

  List<Map<String, dynamic>> get _locations => rows(_data['locations']);
  List<Map<String, dynamic>> get _stations => rows(_data['stations']);
  List<Map<String, dynamic>> get _categories => rows(_data['categories']);
  List<Map<String, dynamic>> get _deletionRequests => rows(_data['deletionRequests']);
  List<Map<String, dynamic>> get _products => rows(_data['products']);
  List<Map<String, dynamic>> get _suppliers => rows(_data['suppliers']);
  List<Map<String, dynamic>> get _drafts => rows(_data['drafts']);
  List<Map<String, dynamic>> get _receivings => rows(_data['receivings']);
  List<Map<String, dynamic>> get _transfers => rows(_data['transfers']);
  List<Map<String, dynamic>> get _stockCounts => rows(_data['stockCounts']);
  List<Map<String, dynamic>> get _damages => rows(_data['damages']);
  List<Map<String, dynamic>> get _approvals => rows(_data['approvals']);
  List<Map<String, dynamic>> get _movements => rows(_data['movements']);
  List<Map<String, dynamic>> get _priceChanges => rows(_data['priceChanges']);

  List<Map<String, dynamic>> get _outletLocations =>
      _locations.where((l) => l['id'] != _mainStoreId).toList();

  String get _actorId => '${_data['actor']?['id'] ?? ''}';
  String get _actorName {
    final name = '${_data['actor']?['fullName'] ?? ''}'.trim();
    return name.isEmpty ? (widget.isSwahili ? 'Mtunza Stoo' : 'Storekeeper') : name;
  }

  Map<String, dynamic>? get _localSync => _data['localSync'] is Map
      ? Map<String, dynamic>.from(_data['localSync'] as Map)
      : null;
  int get _pendingSyncCount => intVal(_localSync?['pendingCount']);
  List<Map<String, dynamic>> get _syncConflicts => rows(_localSync?['conflicts']);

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

  String _newDraftCode() => 'DR-${Random().nextInt(8999999) + 1000000}';
  String _fmtDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  void initState() {
    super.initState();
    _rcvDocCode = _newDraftCode();
    _trfDocCode = _newDraftCode();
    _load();
    _poll = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!_busy) _load(silent: true);
    });
  }

  @override
  void didUpdateWidget(covariant StorekeeperWorkspace oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.snapshot.businessUnitId != widget.snapshot.businessUnitId) {
      _data = {};
      _inspector = null;
      _tab = 0;
      _showSettings = false;
      _load();
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    for (final c in [
      _stockSearchCtrl,
      _catalogSearchCtrl,
      _rcvNotesCtrl,
      _countSearchCtrl,
      _countReasonCtrl,
      _rcvRefCtrl,
      _rcvSearchCtrl,
      _rcvQtyCtrl,
      _rcvCostCtrl,
      _rcvExpiryCtrl,
      _newSupplierCtrl,
      _trfRefCtrl,
      _trfReceiverCtrl,
      _trfSearchCtrl,
      _trfQtyCtrl,
      _dmgSearchCtrl,
      _dmgQtyCtrl,
      _dmgReasonCtrl,
      _decisionCtrl,
      _pinCtrl,
      ..._countQtyCtrls.values,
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
      final res = await _call('storekeeper/workspace', {});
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
        if (_trfDestLocId == null && _outletLocations.isNotEmpty) {
          _trfDestLocId = '${_outletLocations.first['id']}';
        }
        if (_rcvSelectedProductId == null && _products.isNotEmpty) {
          _selectReceiveProduct(_products.first);
        }
        if (_trfSelectedProductId == null && _products.isNotEmpty) {
          _selectTransferProduct(_products.first);
        }
        if (_dmgProductId == null && _products.isNotEmpty) {
          _dmgProductId = '${_products.first['id']}';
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
    if (_busy) return null;
    setState(() => _busy = true);
    try {
      final body = {'requestId': _uuid(), ...command};
      final res = await _call('storekeeper/command', body);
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

  Future<void> _syncNow() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (!kIsWeb && widget.request == null) {
        final count = await BarOfflineTill.instance.sync();
        if (mounted) {
          widget.onNotify(count > 0
              ? t('Rekodi $count zimesawazishwa na server.',
                  'Synced $count local records to server.')
              : t('Taarifa zote zimesawazishwa.', 'All records are synced.'));
        }
      }
    } catch (_) {
      if (mounted) {
        widget.onNotify(t(
            'Mtandao haujarudi bado — kazi zako ziko salama kwenye kifaa.',
            'Still offline — your work remains safely saved on this device.'));
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        await _load(silent: true);
      }
    }
  }

  List<_PackOption> _packOptions(Map<String, dynamic> product) {
    final base = '${product['baseUnit'] ?? 'Unit'}';
    final crate = intVal(product['unitsPerCrate']);
    final list = <_PackOption>[_PackOption(base, 1)];
    final seen = <int>{1};
    void addOpt(String label, int factor) {
      if (factor > 1 && seen.add(factor)) list.add(_PackOption(label, factor));
    }

    if (crate > 1) {
      final lower = base.toLowerCase();
      final prefix = (lower == 'bottle' || lower == 'can') ? 'Crate' : 'Pack';
      addOpt('$prefix $crate', crate);
    }
    final lower = base.toLowerCase();
    if (lower == 'bottle' || lower == 'can') {
      addOpt('Pack 6', 6);
      addOpt('Carton 12', 12);
      addOpt('Crate 24', 24);
    } else if (lower == 'kg') {
      addOpt('Gunia / Sack 25 kg', 25);
      addOpt('Gunia / Sack 50 kg', 50);
    } else if (lower == 'litre') {
      addOpt('Dumu 5 litre', 5);
      addOpt('Dumu 20 litre', 20);
    } else if (lower == 'piece') {
      addOpt('Tray 30', 30);
      addOpt('Box 12', 12);
    }
    return list;
  }

  void _selectReceiveProduct(Map<String, dynamic> p) {
    final opts = _packOptions(p);
    final preferred = opts.length > 1 ? opts[1] : opts.first;
    _rcvSelectedProductId = '${p['id']}';
    _rcvPackFactor = preferred.factor;
    _rcvPackLabel = preferred.label;
    _rcvQtyCtrl.text = '1';
    final baseCost = numVal(p['costPriceTzs']);
    _rcvCostCtrl.text = baseCost > 0 ? (baseCost * preferred.factor).toStringAsFixed(0) : '';
  }

  void _selectTransferProduct(Map<String, dynamic> p) {
    final opts = _packOptions(p);
    final preferred = opts.length > 1 ? opts[1] : opts.first;
    _trfSelectedProductId = '${p['id']}';
    _trfPackFactor = preferred.factor;
    _trfPackLabel = preferred.label;
    _trfQtyCtrl.text = '1';
  }

  Map<String, dynamic>? _productById(String? id) =>
      id == null ? null : _products.where((p) => p['id'] == id).firstOrNull;

  int _qtyAt(Map<String, dynamic> p, String locId) =>
      StorekeeperReports.productQtyForLocation(p, locId);

  List<Map<String, dynamic>> _filterProducts(String query, String group,
      {String? locationId, bool lowOnly = false}) {
    final q = query.trim().toLowerCase();
    return _products.where((p) {
      if (group != 'ALL' && '${p['group']}' != group && '${p['category']}' != group) {
        return false;
      }
      if (q.isNotEmpty) {
        final name = '${p['name'] ?? ''}'.toLowerCase();
        final code = '${p['code'] ?? ''}'.toLowerCase();
        if (!name.contains(q) && !code.contains(q)) return false;
      }
      if (lowOnly && locationId != null) {
        if (_qtyAt(p, locationId) > intVal(p['minReorderPoint'])) return false;
      }
      return true;
    }).toList();
  }

  // ==================== BUILD ROOT ====================

  @override
  Widget build(BuildContext context) {
    if (widget.managerApprovalsOnly) {
      return _buildManagerApprovalsView();
    }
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
          if (_error != null) _buildErrorBanner(_error!),
          if (_syncConflicts.isNotEmpty) _buildConflictBanner(),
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
                t('MAGIQUE / Mtunza Stoo', 'MAGIQUE / Storekeeper'),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: _ink,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                t('Vinywaji · Vyakula · Viungo · Stoo kuu',
                    'Drinks · Food · Ingredients · Main Store'),
                style: const TextStyle(fontSize: 13, color: _muted),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (_localSync != null)
                InkWell(
                  onTap: _busy ? null : _syncNow,
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: _pendingSyncCount > 0 ? _amberSoft : _tealSoft,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: _pendingSyncCount > 0
                            ? _amber.withOpacity(0.35)
                            : _teal.withOpacity(0.3),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _pendingSyncCount > 0 ? Icons.sync_rounded : Icons.cloud_done_outlined,
                          size: 15,
                          color: _pendingSyncCount > 0 ? _amber : _teal,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          _pendingSyncCount > 0
                              ? t('Offline · $_pendingSyncCount zinasubiri',
                                  'Offline · $_pendingSyncCount pending')
                              : t('Imesawazishwa', 'Synced'),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: _pendingSyncCount > 0 ? _amber : _teal,
                          ),
                        ),
                      ],
                    ),
                  ),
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
        ],
      ),
    );
  }

  Widget _buildTopNav() {
    final labels = [
      t('Muhtasari', 'Overview'),
      t('Stoo', 'Stock'),
      t('Pokea bidhaa', 'Receive Stock'),
      t('Hamisha', 'Transfer'),
      t('Marekebisho', 'Adjustments'),
      t('Ripoti', 'Reports'),
    ];
    final pendingCount = _approvals.where((a) => a['status'] == 'Pending').length;
    return LayoutBuilder(builder: (context, constraints) {
      final compact = constraints.maxWidth < 760;
      if (compact) {
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (var i = 0; i < labels.length; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: _navPill(i, labels[i], badge: i == 4 ? pendingCount : 0),
                ),
            ],
          ),
        );
      }
      return Row(
        children: [
          for (var i = 0; i < labels.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(child: _navPill(i, labels[i], badge: i == 4 ? pendingCount : 0)),
          ],
        ],
      );
    });
  }

  Widget _navPill(int idx, String label, {int badge = 0}) {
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
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: active ? _plum : _surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: active ? _plum : _border),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: active ? Colors.white : _ink,
                ),
              ),
            ),
            if (badge > 0) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: active ? Colors.white.withOpacity(0.22) : _amberSoft,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$badge',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: active ? Colors.white : _amber,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildWorkspaceBody() {
    final Widget mainContent;
    if (_showSettings) {
      mainContent = _buildSettingsScreen();
    } else {
      switch (_tab) {
        case 0:
          mainContent = _buildOverviewTab();
          break;
        case 1:
          mainContent = _buildStockTab();
          break;
        case 2:
          mainContent = _buildReceiveTab();
          break;
        case 3:
          mainContent = _buildTransferTab();
          break;
        case 4:
          mainContent = _buildAdjustmentsTab();
          break;
        case 5:
        default:
          mainContent = _buildReportsTab();
          break;
      }
    }

    if (_inspector == null || _showSettings) return mainContent;

    return LayoutBuilder(builder: (context, constraints) {
      if (constraints.maxWidth >= 1060) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 7, child: mainContent),
            const SizedBox(width: 14),
            SizedBox(width: 370, child: _buildInspectorPanel(_inspector!)),
          ],
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildInspectorPanel(_inspector!),
          const SizedBox(height: 14),
          mainContent,
        ],
      );
    });
  }

  // ==================== SETTINGS SCREEN (Account button) ====================

  Widget _buildSettingsScreen() {
    return _sectionShell(
      title: t('Mipangilio', 'Settings'),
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
              t('Printa ya stoo', 'Store printer'),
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
                    final route = cfg.printRoutes['reports'] ?? cfg.printRoutes['grn'];
                    final devs = await BarBill.printers();
                    final target = devs.where((d) => d.url == route).firstOrNull;
                    if (target == null) {
                      widget.onNotify(
                          t('Chagua printa kwanza kwenye Mipangilio ya printa.',
                              'Select a printer first in Printer Setup.'),
                          isError: true);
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
              OutlinedButton(
                style: _outlineBtn(),
                onPressed: _busy ? null : _syncNow,
                child: Text(t('Hali ya sync ($_pendingSyncCount)', 'Sync status ($_pendingSyncCount)')),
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

  // ==================== TAB 0: OVERVIEW ====================

  Widget _buildOverviewTab() {
    final lowItems = _products
        .where((p) => intVal(p['mainStoreUnits']) <= intVal(p['minReorderPoint']))
        .toList();
    final pendingApprovals = _approvals.where((a) => a['status'] == 'Pending').toList();
    final totalMainUnits =
        _products.fold<int>(0, (s, p) => s + intVal(p['mainStoreUnits']));
    final totalValuation = _products.fold<double>(
        0, (s, p) => s + intVal(p['totalUnits']) * numVal(p['costPriceTzs']));

    return _sectionShell(
      title: t('Muhtasari wa Stoo', 'Store Overview'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(builder: (context, c) {
            final cols = c.maxWidth >= 900 ? 4 : (c.maxWidth >= 520 ? 2 : 1);
            final cards = [
              _kpiCard(
                t('Bidhaa kwenye mfumo', 'Products in stock'),
                '${_products.length}',
                t('Stoo kuu: $totalMainUnits units · TSh ${money(totalValuation)}',
                    'Main store: $totalMainUnits units · TSh ${money(totalValuation)}'),
                _plum,
                onTap: () => setState(() {
                  _tab = 1;
                  _stockSub = 0;
                  _stockLowOnly = false;
                }),
              ),
              _kpiCard(
                t('Zinazokaribia kuisha', 'Low stock alerts'),
                '${lowItems.length}',
                t('Chini ya kiwango cha chini Stoo kuu', 'At or below Main Store reorder point'),
                lowItems.isEmpty ? _teal : _danger,
                onTap: () => setState(() {
                  _tab = 1;
                  _stockSub = 0;
                  _stockLowOnly = true;
                  _stockLoc = _mainStoreId;
                }),
              ),
              _kpiCard(
                t('Rasimu zilizohifadhiwa', 'Saved drafts'),
                '${_drafts.length}',
                t('Mapokezi: ${_drafts.where((d) => d['kind'] == 'Receiving').length} · Uhamisho: ${_drafts.where((d) => d['kind'] == 'Transfer').length}',
                    'Receivings: ${_drafts.where((d) => d['kind'] == 'Receiving').length} · Transfers: ${_drafts.where((d) => d['kind'] == 'Transfer').length}'),
                _plum,
                onTap: () => setState(() {
                  _tab = 2;
                  _receiveSub = 1;
                }),
              ),
              _kpiCard(
                t('Zinasubiri meneja', 'Pending manager approval'),
                '${pendingApprovals.length}',
                t('Mapokezi, hesabu ya stoo na uharibifu', 'Receivings, stock counts & wastage'),
                pendingApprovals.isEmpty ? _teal : _amber,
                onTap: () => setState(() {
                  _tab = 4;
                  _adjustSub = 1;
                }),
              ),
            ];
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final card in cards)
                  SizedBox(
                    width: (c.maxWidth - (cols - 1) * 12) / cols,
                    child: card,
                  ),
              ],
            );
          }),
          const SizedBox(height: 16),
          // Quick actions
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              ElevatedButton.icon(
                style: _primaryBtn(),
                onPressed: () {
                  _resetReceiveForm();
                  setState(() {
                    _tab = 2;
                    _receiveSub = 0;
                  });
                },
                icon: const Icon(Icons.add_box_outlined, size: 18),
                label: Text(t('+ Pokea bidhaa', '+ New receiving')),
              ),
              OutlinedButton.icon(
                style: _outlineBtn(),
                onPressed: () => _openCreateProduct(),
                icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                label: Text(t('+ Bidhaa mpya', '+ New product')),
              ),
              OutlinedButton.icon(
                style: _outlineBtn(),
                onPressed: () {
                  _resetTransferForm();
                  setState(() {
                    _tab = 3;
                    _transferSub = 0;
                  });
                },
                icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                label: Text(t('+ Hamisha kwenda Bar/Jikoni', '+ New transfer')),
              ),
              OutlinedButton.icon(
                style: _outlineBtn(),
                onPressed: () => setState(() {
                  _tab = 1;
                  _stockSub = 1;
                }),
                icon: const Icon(Icons.fact_check_outlined, size: 18),
                label: Text(t('Hesabu ya bidhaa', 'Stock count')),
              ),
              OutlinedButton.icon(
                style: _outlineBtn(),
                onPressed: () => setState(() {
                  _tab = 4;
                  _adjustSub = 0;
                }),
                icon: const Icon(Icons.report_problem_outlined, size: 18),
                label: Text(t('Rekodi uharibifu', 'Record damage / wastage')),
              ),
            ],
          ),
          const SizedBox(height: 18),
          // Drafts & Pending approvals side by side
          _twoCol(
            _cardPanel(
              title: t('Rasimu za kuendelea nazo (${_drafts.length})',
                  'Saved drafts (${_drafts.length})'),
              child: _drafts.isEmpty
                  ? _emptyHint(t('Hakuna rasimu kwa sasa.', 'No saved drafts right now.'))
                  : Column(
                      children: [
                        for (final d in _drafts.take(6))
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              '${d['code']} · ${d['kind'] == 'Transfer' ? t('Uhamisho', 'Transfer') : t('Mapokezi', 'Receiving')}',
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                            ),
                            subtitle: Text(
                              d['kind'] == 'Transfer'
                                  ? '${d['fromLocationName']} → ${d['toLocationName']} · ${rows(d['lines']).length} ${t('bidhaa', 'items')}'
                                  : '${d['supplierName']} · ${rows(d['lines']).length} ${t('bidhaa', 'items')}',
                              style: const TextStyle(fontSize: 12, color: _muted),
                            ),
                            trailing: OutlinedButton(
                              style: _smallBtn(),
                              onPressed: () => _resumeDraft(d),
                              child: Text(t('Endelea', 'Resume')),
                            ),
                          ),
                      ],
                    ),
            ),
            _cardPanel(
              title: t('Submissions zinazosubiri meneja (${pendingApprovals.length})',
                  'Pending manager approvals (${pendingApprovals.length})'),
              child: pendingApprovals.isEmpty
                  ? _emptyHint(t('Hakuna ombi linalosubiri meneja.', 'No submissions awaiting manager approval.'))
                  : Column(
                      children: [
                        for (final a in pendingApprovals.take(6))
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              '${a['documentNumber']} · ${_approvalTypeLabel('${a['type']}')}',
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                            ),
                            subtitle: Text(
                              '${a['summary']}',
                              style: const TextStyle(fontSize: 12, color: _muted),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _statusPill('${a['status']}'),
                                const SizedBox(width: 6),
                                OutlinedButton(
                                  style: _smallBtn(),
                                  onPressed: () => _openApprovalInspector(a),
                                  child: Text(t('Maelezo', 'Details')),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 16),
          // Low stock list
          _cardPanel(
            title: t('Bidhaa zinazokaribia kuisha (${lowItems.length})',
                'Low stock items (${lowItems.length})'),
            child: lowItems.isEmpty
                ? _emptyHint(t('Bidhaa zote ziko juu ya kiwango cha chini.', 'All products are above minimum stock levels.'))
                : Column(
                    children: [
                      for (final p in lowItems.take(8))
                        Container(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          decoration: const BoxDecoration(
                            border: Border(bottom: BorderSide(color: _divider)),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('${p['name']}',
                                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                                    Text(
                                      '${p['code']} · ${t('Stoo kuu', 'Main store')}: ${p['mainStoreUnits']} ${p['baseUnit']} (${t('Kiwango cha chini', 'Min')}: ${p['minReorderPoint']})',
                                      style: const TextStyle(fontSize: 12, color: _danger),
                                    ),
                                  ],
                                ),
                              ),
                              OutlinedButton(
                                style: _smallBtn(),
                                onPressed: () {
                                  _resetReceiveForm();
                                  _selectReceiveProduct(p);
                                  setState(() {
                                    _tab = 2;
                                    _receiveSub = 0;
                                  });
                                },
                                child: Text(t('Pokea', 'Receive')),
                              ),
                              const SizedBox(width: 6),
                              OutlinedButton(
                                style: _smallBtn(),
                                onPressed: () => setState(() => _inspector = {'kind': 'product', 'item': p}),
                                child: Text(t('Historia', 'History')),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  // ==================== TAB 1: STOCK (Balances, Count, Catalog, Deletions) ====================

  Widget _buildStockTab() {
    final pendingDelCount = _deletionRequests.where((d) => d['status'] == 'Pending').length;
    final title = switch (_stockSub) {
      1 => t('Hesabu ya bidhaa', 'Stock count'),
      2 => _catalogShowCategories
          ? t('Makundi (Categories)', 'Categories')
          : t('Bidhaa & Makundi', 'Products & Categories'),
      3 => t('Maombi ya kufuta', 'Deletion requests'),
      _ => t('Salio la bidhaa', 'Stock balances'),
    };
    return _sectionShell(
      title: title,
      subTabs: [
        _subTabBtn(t('Salio la bidhaa', 'Stock balances'), _stockSub == 0,
            () => setState(() => _stockSub = 0)),
        _subTabBtn(t('Hesabu ya bidhaa', 'Stock count'), _stockSub == 1,
            () => setState(() => _stockSub = 1)),
        _subTabBtn(t('Bidhaa & Makundi', 'Products & Categories'), _stockSub == 2,
            () => setState(() {
                  _stockSub = 2;
                  _catalogShowCategories = false;
                })),
        _subTabBtn(
            pendingDelCount > 0
                ? '${t('Maombi ya kufuta', 'Deletion requests')} ($pendingDelCount)'
                : t('Maombi ya kufuta', 'Deletion requests'),
            _stockSub == 3,
            () => setState(() => _stockSub = 3)),
      ],
      child: switch (_stockSub) {
        1 => _buildStockCount(),
        2 => _catalogShowCategories ? _buildCategoriesManager() : _buildProductsCatalog(),
        3 => _buildDeletionRequestsList(),
        _ => _buildStockBalances(),
      },
    );
  }

  Future<void> _openCreateProduct({bool selectForReceiving = false}) async {
    final cmd = await StorekeeperCatalogSheets.showProductForm(
      context,
      sw: widget.isSwahili,
      categories: _categories,
      stations: _stations,
      onQuickCreateCategory: (name) async {
        final res = await _exec({'operation': 'CreateCategory', 'categoryName': name});
        final cat = res?['category'];
        return cat is Map ? '${cat['name']}' : null;
      },
    );
    if (cmd == null) return;
    final res = await _exec(
      cmd,
      okMessage: t('Bidhaa imesajiliwa bila manager approval.', 'Product registered without manager approval.'),
    );
    final created = res?['product'];
    if (created is Map && mounted) {
      final prod = _productById('${created['id']}') ?? Map<String, dynamic>.from(created);
      setState(() {
        if (selectForReceiving) {
          _selectReceiveProduct(prod);
        } else {
          _inspector = {'kind': 'product', 'item': prod};
        }
      });
    }
  }

  Future<void> _openEditProduct(Map<String, dynamic> product) async {
    final cmd = await StorekeeperCatalogSheets.showProductForm(
      context,
      sw: widget.isSwahili,
      categories: _categories,
      stations: _stations,
      existing: product,
      onQuickCreateCategory: (name) async {
        final res = await _exec({'operation': 'CreateCategory', 'categoryName': name});
        final cat = res?['category'];
        return cat is Map ? '${cat['name']}' : null;
      },
      onRequestDelete: () => _openDeleteProduct(product),
    );
    if (cmd == null) return;
    final res = await _exec(
      cmd,
      okMessage: t('Mabadiliko ya bidhaa yamehifadhiwa.', 'Product changes saved.'),
    );
    if (res != null && mounted) {
      final updated = _productById('${product['id']}');
      if (updated != null) setState(() => _inspector = {'kind': 'product', 'item': updated});
    }
  }

  Future<void> _openDeleteProduct(Map<String, dynamic> product) async {
    final cmd = await StorekeeperCatalogSheets.showDeleteProductRequest(
      context,
      sw: widget.isSwahili,
      product: product,
    );
    if (cmd == null) return;
    final res = await _exec(
      cmd,
      okMessage: t('Ombi la kufuta bidhaa limetumwa kwa meneja (Pending manager approval).',
          'Product deletion request submitted for manager approval.'),
    );
    final del = res?['deletionRequest'];
    if (del is Map && mounted) {
      setState(() {
        _tab = 1;
        _stockSub = 3;
        _inspector = {'kind': 'deletion', 'item': Map<String, dynamic>.from(del)};
      });
    }
  }

  Future<void> _openCreateOrEditCategory({Map<String, dynamic>? existing}) async {
    final cmd = await StorekeeperCatalogSheets.showCategoryForm(
      context,
      sw: widget.isSwahili,
      stations: _stations,
      existing: existing,
    );
    if (cmd == null) return;
    await _exec(
      cmd,
      okMessage: t('Category imehifadhiwa bila manager approval.',
          'Category saved without manager approval.'),
    );
  }

  Future<void> _openDeleteCategory(Map<String, dynamic> category) async {
    final cmd = await StorekeeperCatalogSheets.showDeleteCategoryRequest(
      context,
      sw: widget.isSwahili,
      category: category,
      allCategories: _categories,
    );
    if (cmd == null) return;
    final res = await _exec(
      cmd,
      okMessage: t('Ombi la kufuta category limetumwa kwa meneja (Pending manager approval).',
          'Category deletion request submitted for manager approval.'),
    );
    final del = res?['deletionRequest'];
    if (del is Map && mounted) {
      setState(() {
        _inspector = {'kind': 'deletion', 'item': Map<String, dynamic>.from(del)};
      });
    }
  }

  Widget _buildProductsCatalog() {
    final q = _catalogSearchCtrl.text.trim().toLowerCase();
    final filtered = _products.where((p) {
      if (_catalogCategory != 'ALL' &&
          '${p['category']}'.toLowerCase() != _catalogCategory.toLowerCase()) {
        return false;
      }
      if (q.isNotEmpty) {
        final name = '${p['name'] ?? ''}'.toLowerCase();
        final code = '${p['code'] ?? ''}'.toLowerCase();
        if (!name.contains(q) && !code.contains(q)) return false;
      }
      return true;
    }).toList();
    final totalPages = max(1, (filtered.length / _pageSize).ceil());
    final page = _catalogPage.clamp(0, totalPages - 1);
    final pageItems = filtered.skip(page * _pageSize).take(_pageSize).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ElevatedButton(
                  style: _primaryBtn(),
                  onPressed: () => _openCreateProduct(),
                  child: Text(t('+ Bidhaa mpya', '+ New product')),
                ),
                OutlinedButton(
                  style: _outlineBtn(),
                  onPressed: () => setState(() => _catalogShowCategories = true),
                  child: Text('${t('Makundi (Categories)', 'Categories')} (${_categories.length})'),
                ),
                OutlinedButton(
                  style: _outlineBtn(),
                  onPressed: () => setState(() => _stockSub = 3),
                  child: Text(t('Maombi ya kufuta', 'Deletion requests')),
                ),
              ],
            ),
            _pill(t('Mtunza stoo · Sajili / Hariri', 'Storekeeper · Register / Edit'), _plumSoft, _plum),
          ],
        ),
        const SizedBox(height: 14),
        _twoCol(
          _labeledField(
            t('Tafuta bidhaa / msimbo', 'Search product / code'),
            TextField(
              controller: _catalogSearchCtrl,
              decoration: _inputDeco(hint: t('Tafuta jina au P0001...', 'Search name or P0001...')),
              onChanged: (_) => setState(() => _catalogPage = 0),
            ),
          ),
          _labeledField(
            t('Kundi (Category)', 'Category'),
            DropdownButtonFormField<String>(
              value: _catalogCategory == 'ALL' ||
                      _categories.any((c) => '${c['name']}' == _catalogCategory)
                  ? _catalogCategory
                  : 'ALL',
              decoration: _inputDeco(),
              items: [
                DropdownMenuItem(value: 'ALL', child: Text(t('Makundi yote', 'All categories'))),
                for (final c in _categories)
                  DropdownMenuItem(value: '${c['name']}', child: Text('${c['name']}')),
              ],
              onChanged: (v) => setState(() {
                _catalogCategory = v ?? 'ALL';
                _catalogPage = 0;
              }),
            ),
          ),
        ),
        const SizedBox(height: 14),
        _tableHeader([
          (t('Msimbo / Bidhaa', 'Code / Product'), 32),
          (t('Kundi', 'Category'), 18),
          (t('Bei ya kuuza · TSh', 'Sell price · TSh'), 20),
          (t('Hali', 'Status'), 16),
          ('', 14),
        ]),
        if (pageItems.isEmpty)
          _emptyHint(t('Hakuna bidhaa zilizopatikana.', 'No products found.'))
        else
          for (final p in pageItems)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: _divider))),
              child: Row(
                children: [
                  Expanded(
                    flex: 32,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${p['code']}', style: const TextStyle(fontSize: 11.5, color: _muted, fontFeatures: _tabular)),
                        Text('${p['name']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                      ],
                    ),
                  ),
                  Expanded(flex: 18, child: Text('${p['category']}', style: const TextStyle(fontSize: 13))),
                  Expanded(
                    flex: 20,
                    child: Text(
                      p['isIngredient'] == true
                          ? t('Ingredient (haiuzwi)', 'Ingredient')
                          : (numVal(p['priceTzs']) > 0
                              ? 'TSh ${money(p['priceTzs'])}'
                              : t('Haijawekwa', 'Not set')),
                      style: const TextStyle(fontSize: 13, fontFeatures: _tabular),
                    ),
                  ),
                  Expanded(
                    flex: 16,
                    child: _statusPill('${p['status'] ?? 'Active'}'),
                  ),
                  Expanded(
                    flex: 14,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: OutlinedButton(
                        style: _smallBtn(),
                        onPressed: () => setState(() => _inspector = {'kind': 'product', 'item': p}),
                        child: Text(t('Angalia / Hariri', 'View / Edit')),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        const SizedBox(height: 12),
        _pager(page, totalPages, filtered.length, (next) => setState(() => _catalogPage = next)),
      ],
    );
  }

  Widget _buildCategoriesManager() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            OutlinedButton.icon(
              style: _outlineBtn(),
              onPressed: () => setState(() => _catalogShowCategories = false),
              icon: const Icon(Icons.arrow_back_rounded, size: 16),
              label: Text(t('Rudi kwenye Bidhaa', 'Back to Products')),
            ),
            ElevatedButton(
              style: _primaryBtn(),
              onPressed: () => _openCreateOrEditCategory(),
              child: Text(t('+ Category mpya', '+ New category')),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _tableHeader([
          (t('Category', 'Category'), 28),
          (t('Bidhaa', 'Products'), 16),
          (t('Hali', 'Status'), 24),
          ('', 32),
        ]),
        for (final c in _categories)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: _divider))),
            child: Row(
              children: [
                Expanded(
                  flex: 28,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${c['name']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                      if ('${c['defaultStationName'] ?? ''}'.isNotEmpty)
                        Text('Print: ${c['defaultStationName']}',
                            style: const TextStyle(fontSize: 11.5, color: _muted)),
                    ],
                  ),
                ),
                Expanded(
                  flex: 16,
                  child: Text('${intVal(c['productCount'])}',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontFeatures: _tabular)),
                ),
                Expanded(
                  flex: 24,
                  child: _statusPill('${c['status'] ?? 'Active'}'),
                ),
                Expanded(
                  flex: 32,
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      OutlinedButton(
                        style: _smallBtn(),
                        onPressed: () => _openCreateOrEditCategory(existing: c),
                        child: Text(t('Hariri', 'Edit')),
                      ),
                      OutlinedButton(
                        style: _smallBtn(),
                        onPressed: '${c['status']}' == 'Pending deletion approval'
                            ? null
                            : () => _openDeleteCategory(c),
                        child: Text(t('Omba kufuta', 'Request delete')),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        _infoBanner(t(
          'Usajili na uhariri wa category unahifadhiwa bila manager approval. Kufuta category kunahitaji Manager approval.',
          'Creating and editing categories saves immediately without manager approval. Deleting a category requires manager approval.',
        )),
      ],
    );
  }

  Widget _buildDeletionRequestsList() {
    if (_deletionRequests.isEmpty) {
      return _emptyHint(t('Hakuna maombi ya kufuta bidhaa au category kwa sasa.',
          'No product or category deletion requests right now.'));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _tableHeader([
          (t('Rejea / Bidhaa', 'Reference / Item'), 34),
          (t('Aina', 'Type'), 22),
          (t('Hali', 'Status'), 28),
          ('', 16),
        ]),
        for (final d in _deletionRequests)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: _divider))),
            child: Row(
              children: [
                Expanded(
                  flex: 34,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${d['number']}', style: const TextStyle(fontSize: 11.5, color: _muted, fontFeatures: _tabular)),
                      Text('${d['targetName']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                    ],
                  ),
                ),
                Expanded(
                  flex: 22,
                  child: Text(
                    d['targetType'] == 'Category'
                        ? t('Futa category', 'Delete category')
                        : t('Futa bidhaa', 'Delete product'),
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
                Expanded(flex: 28, child: _statusPill('${d['status']}')),
                Expanded(
                  flex: 16,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: OutlinedButton(
                      style: _smallBtn(),
                      onPressed: () => setState(() => _inspector = {'kind': 'deletion', 'item': d}),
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

  Widget _buildStockBalances() {
    final filtered = _filterProducts(_stockSearchCtrl.text, _stockGroup,
        locationId: _stockLoc, lowOnly: _stockLowOnly);
    final totalPages = max(1, (filtered.length / _pageSize).ceil());
    final page = _stockPage.clamp(0, totalPages - 1);
    final pageItems = filtered.skip(page * _pageSize).take(_pageSize).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _twoCol(
          _labeledField(
            t('Tafuta jina / msimbo wa bidhaa', 'Search product name / code'),
            TextField(
              controller: _stockSearchCtrl,
              decoration: _inputDeco(hint: t('Mfano: Safari au P0001', 'e.g. Safari or P0001')),
              onChanged: (_) => setState(() => _stockPage = 0),
            ),
          ),
          _labeledField(
            t('Kundi', 'Category'),
            DropdownButtonFormField<String>(
              value: _stockGroup,
              decoration: _inputDeco(),
              items: [
                DropdownMenuItem(value: 'ALL', child: Text(t('Makundi yote', 'All categories'))),
                DropdownMenuItem(value: 'Vinywaji', child: Text(t('Vinywaji', 'Drinks'))),
                DropdownMenuItem(value: 'Vyakula', child: Text(t('Vyakula', 'Food'))),
                DropdownMenuItem(value: 'Ingredients', child: Text(t('Viungo / Ingredients', 'Ingredients'))),
              ],
              onChanged: (v) => setState(() {
                _stockGroup = v ?? 'ALL';
                _stockPage = 0;
              }),
            ),
          ),
        ),
        const SizedBox(height: 12),
        _twoCol(
          _labeledField(
            t('Eneo', 'Location'),
            DropdownButtonFormField<String>(
              value: _locationDropdownValue(_stockLoc, includeAll: true),
              decoration: _inputDeco(),
              items: _locationDropdownItems(includeAll: true),
              onChanged: (v) => setState(() {
                _stockLoc = v ?? _mainStoreId;
                _stockPage = 0;
              }),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 24),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => setState(() {
                _stockLowOnly = !_stockLowOnly;
                _stockPage = 0;
              }),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Checkbox(
                    activeColor: _plum,
                    value: _stockLowOnly,
                    onChanged: (v) => setState(() {
                      _stockLowOnly = v ?? false;
                      _stockPage = 0;
                    }),
                  ),
                  Flexible(
                    child: Text(
                      t('Onyesha zinazokaribia kuisha pekee', 'Show low stock only'),
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        _tableHeader([
          (t('Msimbo', 'Code'), 14),
          (t('Bidhaa', 'Product'), 28),
          (t('Kundi', 'Group'), 16),
          (t('Kiasi', 'Quantity'), 12),
          (t('Kizio', 'Unit'), 14),
          ('', 16),
        ]),
        if (pageItems.isEmpty)
          _emptyHint(t('Hakuna bidhaa zilizopatikana.', 'No matching products found.'))
        else
          for (final p in pageItems)
            Builder(builder: (context) {
              final qty = _qtyAt(p, _stockLoc);
              final isLow = qty <= intVal(p['minReorderPoint']);
              final selected = _inspector?['kind'] == 'product' && _inspector?['item']?['id'] == p['id'];
              return Container(
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
                decoration: BoxDecoration(
                  color: selected ? _plumSoft : null,
                  border: const Border(bottom: BorderSide(color: _divider)),
                ),
                child: Row(
                  children: [
                    Expanded(flex: 14, child: Text('${p['code']}', style: const TextStyle(fontSize: 13, fontFeatures: _tabular))),
                    Expanded(
                      flex: 28,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${p['name']}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                          Text('TSh ${money(p['costPriceTzs'])} / ${p['baseUnit']}',
                              style: const TextStyle(fontSize: 11.5, color: _muted, fontFeatures: _tabular)),
                        ],
                      ),
                    ),
                    Expanded(flex: 16, child: Text('${p['group']}', style: const TextStyle(fontSize: 13))),
                    Expanded(
                      flex: 12,
                      child: Text(
                        '$qty',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                          fontFeatures: _tabular,
                          color: isLow ? _danger : _ink,
                        ),
                      ),
                    ),
                    Expanded(flex: 14, child: Text('${p['baseUnit']}', style: const TextStyle(fontSize: 13))),
                    Expanded(
                      flex: 16,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: OutlinedButton(
                          style: _smallBtn(),
                          onPressed: () => setState(() => _inspector = {'kind': 'product', 'item': p}),
                          child: Text(t('Historia', 'History')),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
        const SizedBox(height: 12),
        _pager(page, totalPages, filtered.length, (next) => setState(() => _stockPage = next)),
      ],
    );
  }

  Widget _buildStockCount() {
    final filtered = _filterProducts(_countSearchCtrl.text, 'ALL');
    final totalPages = max(1, (filtered.length / _pageSize).ceil());
    final page = _countPage.clamp(0, totalPages - 1);
    final pageItems = filtered.skip(page * _pageSize).take(_pageSize).toList();

    final countedSummary = <Map<String, dynamic>>[];
    int totalShortage = 0;
    int totalExcess = 0;
    for (final pid in _countedProductIds) {
      final p = _productById(pid);
      if (p == null) continue;
      final sys = _qtyAt(p, _countLoc);
      final counted = int.tryParse(_countQtyCtrls[pid]?.text.trim() ?? '');
      if (counted == null) continue;
      final diff = counted - sys;
      if (diff < 0) totalShortage += diff.abs();
      if (diff > 0) totalExcess += diff;
      countedSummary.add({'product': p, 'sys': sys, 'counted': counted, 'diff': diff});
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _infoBanner(t(
          'Ingiza kiasi ulichohesabu. Mfumo utakokotoa upungufu (shortage) au ziada (excess) moja kwa moja. Stock itarekebishwa baada ya meneja kuidhinisha.',
          'Enter counted quantities. The system automatically computes shortages or excesses. Stock balances update only after manager approval.',
        )),
        const SizedBox(height: 12),
        _twoCol(
          _labeledField(
            t('Eneo la kuhesabu', 'Location to count'),
            DropdownButtonFormField<String>(
              value: _locationDropdownValue(_countLoc, includeAll: false),
              decoration: _inputDeco(),
              items: _locationDropdownItems(includeAll: false),
              onChanged: (v) => setState(() {
                _countLoc = v ?? _mainStoreId;
              }),
            ),
          ),
          _labeledField(
            t('Tafuta bidhaa', 'Search products'),
            TextField(
              controller: _countSearchCtrl,
              decoration: _inputDeco(hint: t('Tafuta jina au msimbo', 'Search name or code')),
              onChanged: (_) => setState(() => _countPage = 0),
            ),
          ),
        ),
        const SizedBox(height: 14),
        _tableHeader([
          (t('Msimbo', 'Code'), 14),
          (t('Bidhaa', 'Product'), 30),
          (t('Mfumo', 'System'), 14),
          (t('Uliyohesabu', 'Counted'), 20),
          (t('Tofauti', 'Difference'), 22),
        ]),
        for (final p in pageItems)
          Builder(builder: (context) {
            final pid = '${p['id']}';
            final sys = _qtyAt(p, _countLoc);
            final ctrl = _countQtyCtrls.putIfAbsent(pid, () => TextEditingController());
            final parsed = int.tryParse(ctrl.text.trim());
            final diff = parsed == null ? null : parsed - sys;
            return Container(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: _divider)),
              ),
              child: Row(
                children: [
                  Expanded(flex: 14, child: Text('${p['code']}', style: const TextStyle(fontSize: 12.5, fontFeatures: _tabular))),
                  Expanded(
                    flex: 30,
                    child: Text('${p['name']} (${p['baseUnit']})', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  ),
                  Expanded(flex: 14, child: Text('$sys', style: const TextStyle(fontWeight: FontWeight.w700, fontFeatures: _tabular))),
                  Expanded(
                    flex: 20,
                    child: SizedBox(
                      height: 38,
                      child: TextField(
                        controller: ctrl,
                        keyboardType: TextInputType.number,
                        decoration: _inputDeco(hint: '$sys', dense: true),
                        onChanged: (val) {
                          setState(() {
                            if (val.trim().isEmpty) {
                              _countedProductIds.remove(pid);
                            } else {
                              _countedProductIds.add(pid);
                            }
                          });
                        },
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 22,
                    child: diff == null
                        ? Text('—', style: const TextStyle(color: _muted))
                        : Text(
                            diff == 0
                                ? t('Sawa (0)', 'Match (0)')
                                : diff < 0
                                    ? '${t('Upungufu', 'Shortage')} $diff'
                                    : '${t('Ziada', 'Excess')} +$diff',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 12.5,
                              fontFeatures: _tabular,
                              color: diff == 0 ? _teal : (diff < 0 ? _danger : _amber),
                            ),
                          ),
                  ),
                ],
              ),
            );
          }),
        const SizedBox(height: 10),
        _pager(page, totalPages, filtered.length, (next) => setState(() => _countPage = next)),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _plumSoft,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Wrap(
            spacing: 18,
            runSpacing: 6,
            children: [
              Text(
                '${t('Bidhaa zilizohesabiwa', 'Counted items')}: ${countedSummary.length}',
                style: const TextStyle(fontWeight: FontWeight.w700, color: _ink),
              ),
              Text(
                '${t('Upungufu', 'Shortage')}: -$totalShortage',
                style: TextStyle(fontWeight: FontWeight.w800, color: totalShortage > 0 ? _danger : _ink),
              ),
              Text(
                '${t('Ziada', 'Excess')}: +$totalExcess',
                style: TextStyle(fontWeight: FontWeight.w800, color: totalExcess > 0 ? _amber : _ink),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _labeledField(
          t('Maelezo ya hesabu ya stoo (lazima kukiwa na tofauti)',
              'Stock count explanation (required if there is any difference)'),
          TextField(
            controller: _countReasonCtrl,
            decoration: _inputDeco(hint: t('Andika sababu ya upungufu au ziada...', 'Explain any shortage or excess...')),
          ),
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: ElevatedButton(
            style: _primaryBtn(),
            onPressed: _busy || countedSummary.isEmpty ? null : () => _submitStockCount(countedSummary),
            child: Text(t('Tuma kwa meneja', 'Submit for manager approval')),
          ),
        ),
      ],
    );
  }

  Future<void> _submitStockCount(List<Map<String, dynamic>> summary) async {
    final hasDiff = summary.any((x) => x['diff'] != 0);
    final reason = _countReasonCtrl.text.trim();
    if (hasDiff && reason.length < 2) {
      widget.onNotify(
          t('Weka maelezo ya tofauti kabla ya kutuma kwa meneja.',
              'Enter an explanation for the difference before submitting.'),
          isError: true);
      return;
    }
    final res = await _exec(
      {
        'operation': 'SubmitStockCount',
        'locationId': _countLoc,
        'date': _fmtDate(DateTime.now()),
        'reason': reason,
        'countLines': [
          for (final item in summary)
            {'productId': item['product']['id'], 'countedQty': item['counted']},
        ],
      },
      okMessage: t('Hesabu ya bidhaa imetumwa kwa meneja (Pending approval).',
          'Stock count submitted for manager approval.'),
    );
    if (res != null && mounted) {
      setState(() {
        for (final c in _countQtyCtrls.values) {
          c.clear();
        }
        _countedProductIds.clear();
        _countReasonCtrl.clear();
      });
    }
  }

  // ==================== TAB 2: POKEA BIDHAA (Receive Stock) ====================

  Widget _buildReceiveTab() {
    final rcvDrafts = _drafts.where((d) => d['kind'] == 'Receiving').toList();
    return _sectionShell(
      title: t('Pokea bidhaa', 'Receive Stock'),
      subTabs: [
        _subTabBtn(t('+ Mapokezi mapya', '+ New receiving'), _receiveSub == 0, () {
          setState(() => _receiveSub = 0);
        }),
        _subTabBtn('${t('Rasimu', 'Drafts')} (${rcvDrafts.length})', _receiveSub == 1,
            () => setState(() => _receiveSub = 1)),
        _subTabBtn(t('Historia', 'History'), _receiveSub == 2,
            () => setState(() => _receiveSub = 2)),
        _subTabBtn(t('Wasambazaji', 'Manage suppliers'), _receiveSub == 3,
            () => setState(() => _receiveSub = 3)),
        _subTabBtn(t('+ Bidhaa mpya', '+ New product'), false,
            () => _openCreateProduct(selectForReceiving: true)),
      ],
      child: switch (_receiveSub) {
        1 => _buildDraftList(rcvDrafts, kind: 'Receiving'),
        2 => _buildReceivingHistory(),
        3 => _buildSuppliersManager(),
        _ => _buildReceiveForm(),
      },
    );
  }

  void _resetReceiveForm() {
    _rcvDraftId = null;
    _rcvDocCode = _newDraftCode();
    _rcvSupplierId = _generalSupplierId;
    _rcvLocId = _mainStoreId;
    _rcvDate = DateTime.now();
    _rcvRefCtrl.clear();
    _rcvNotesCtrl.clear();
    _rcvExpiryCtrl.clear();
    _rcvLines.clear();
  }

  Widget _buildReceiveForm() {
    final selectedProduct = _productById(_rcvSelectedProductId) ??
        (_products.isNotEmpty ? _products.first : null);
    final filtered = _filterProducts(_rcvSearchCtrl.text, _rcvGroup);
    final totalPages = max(1, (filtered.length / _pageSize).ceil());
    final page = _rcvPage.clamp(0, totalPages - 1);
    final pageItems = filtered.skip(page * _pageSize).take(_pageSize).toList();

    final qty = int.tryParse(_rcvQtyCtrl.text.trim()) ?? 0;
    final unitBuy = double.tryParse(_rcvCostCtrl.text.trim()) ?? 0;
    final baseUnits = qty * _rcvPackFactor;
    final lineTotal = qty * unitBuy;
    final costPerBase = baseUnits > 0 ? lineTotal / baseUnits : 0.0;
    final grandTotal = _rcvLines.fold<double>(0, (s, l) => s + numVal(l['totalCostTzs']));
    final grandUnits = _rcvLines.fold<int>(0, (s, l) => s + intVal(l['baseUnits']));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '${t('Pokea bidhaa', 'Receive stock')} · $_rcvDocCode',
              style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: _ink),
            ),
            _pill(t('Rasimu', 'Draft'), _plumSoft, _plum),
          ],
        ),
        const SizedBox(height: 12),
        _twoCol(
          _labeledField(
            t('Msambazaji', 'Supplier'),
            DropdownButtonFormField<String>(
              value: _suppliers.any((s) => s['id'] == _rcvSupplierId)
                  ? _rcvSupplierId
                  : _generalSupplierId,
              decoration: _inputDeco(),
              items: [
                for (final s in _suppliers)
                  DropdownMenuItem(value: '${s['id']}', child: Text('${s['name']}')),
              ],
              onChanged: (v) => setState(() => _rcvSupplierId = v ?? _generalSupplierId),
            ),
          ),
          _labeledField(
            t('Eneo la kupokea', 'Receiving location'),
            DropdownButtonFormField<String>(
              value: _locationDropdownValue(_rcvLocId, includeAll: false),
              decoration: _inputDeco(),
              items: _locationDropdownItems(includeAll: false),
              onChanged: (v) => setState(() => _rcvLocId = v ?? _mainStoreId),
            ),
          ),
        ),
        const SizedBox(height: 12),
        _twoCol(
          _labeledField(
            t('Tarehe', 'Date'),
            _dateButton(_rcvDate, (d) => setState(() => _rcvDate = d)),
          ),
          _labeledField(
            t('Rejea / Ankara — hiari', 'Reference / invoice — optional'),
            TextField(controller: _rcvRefCtrl, decoration: _inputDeco()),
          ),
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton(
            style: _outlineBtn(),
            onPressed: () => setState(() => _showInlineSupplier = !_showInlineSupplier),
            child: Text(t('+ Sajili msambazaji kwa jina', '+ Register supplier by name')),
          ),
        ),
        if (_showInlineSupplier) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _plumSoft,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _plum.withOpacity(0.25)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _newSupplierCtrl,
                    decoration: _inputDeco(hint: t('Jina la supplier pekee', 'Supplier name only')),
                  ),
                ),
                const SizedBox(width: 10),
                ElevatedButton(
                  style: _primaryBtn(),
                  onPressed: _busy
                      ? null
                      : () async {
                          final name = _newSupplierCtrl.text.trim();
                          if (name.isEmpty) return;
                          final res = await _exec(
                            {'operation': 'CreateSupplier', 'supplierName': name},
                            okMessage: t('Msambazaji amesajiliwa na kuchaguliwa.', 'Supplier registered and selected.'),
                          );
                          final sup = res?['supplier'];
                          if (sup is Map && mounted) {
                            setState(() {
                              _rcvSupplierId = '${sup['id']}';
                              _newSupplierCtrl.clear();
                              _showInlineSupplier = false;
                            });
                          }
                        },
                  child: Text(t('Sajili & chagua', 'Save & select')),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        // Split layout: Chagua bidhaa (left) + Line item converter (right)
        LayoutBuilder(builder: (context, c) {
          final left = _buildProductPickerCard(
            searchCtrl: _rcvSearchCtrl,
            group: _rcvGroup,
            onGroup: (g) => setState(() {
              _rcvGroup = g;
              _rcvPage = 0;
            }),
            onSearch: () => setState(() => _rcvPage = 0),
            items: pageItems,
            totalCount: filtered.length,
            page: page,
            totalPages: totalPages,
            onPage: (p) => setState(() => _rcvPage = p),
            selectedId: selectedProduct?['id']?.toString(),
            onChoose: (p) => setState(() => _selectReceiveProduct(p)),
          );
          final right = _cardPanel(
            title: t('Bidhaa iliyochaguliwa', 'Line item'),
            child: selectedProduct == null
                ? _emptyHint(t('Chagua bidhaa upande wa kushoto.', 'Choose a product on the left.'))
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('${selectedProduct['name']}',
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: _ink)),
                      const SizedBox(height: 2),
                      Text(
                        '${selectedProduct['code']} · ${t('Kilichopo Stoo kuu', 'Available main store')}: ${selectedProduct['mainStoreUnits']} ${selectedProduct['baseUnit']}',
                        style: const TextStyle(fontSize: 12.5, color: _muted),
                      ),
                      const SizedBox(height: 12),
                      _labeledField(
                        t('Kizio cha kuingiza', 'Entry unit'),
                        DropdownButtonFormField<int>(
                          value: _packOptions(selectedProduct).any((o) => o.factor == _rcvPackFactor)
                              ? _rcvPackFactor
                              : 1,
                          decoration: _inputDeco(),
                          items: [
                            for (final opt in _packOptions(selectedProduct))
                              DropdownMenuItem(value: opt.factor, child: Text(opt.label)),
                          ],
                          onChanged: (v) {
                            if (v == null) return;
                            final opt = _packOptions(selectedProduct)
                                .firstWhere((o) => o.factor == v);
                            setState(() {
                              _rcvPackFactor = opt.factor;
                              _rcvPackLabel = opt.label;
                              final baseCost = numVal(selectedProduct['costPriceTzs']);
                              if (baseCost > 0) {
                                _rcvCostCtrl.text = (baseCost * opt.factor).toStringAsFixed(0);
                              }
                            });
                          },
                        ),
                      ),
                      const SizedBox(height: 10),
                      _labeledField(
                        t('Idadi', 'Quantity'),
                        TextField(
                          controller: _rcvQtyCtrl,
                          keyboardType: TextInputType.number,
                          decoration: _inputDeco(),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(height: 10),
                      _labeledField(
                        t('Bei ya kununulia kwa kizio hiki · TSh', 'Buying price for this unit · TSh'),
                        TextField(
                          controller: _rcvCostCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: _inputDeco(hint: '0'),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(height: 10),
                      _labeledField(
                        t('Tarehe ya kuisha muda — hiari (YYYY-MM-DD)', 'Expiry date — optional (YYYY-MM-DD)'),
                        TextField(
                          controller: _rcvExpiryCtrl,
                          decoration: _inputDeco(hint: '2027-06-30'),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: _plumSoft,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '$baseUnits ${selectedProduct['baseUnit']}',
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: _ink),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${t('Jumla ya kununulia', 'Total buying cost')}: TSh ${money(lineTotal)}',
                              style: const TextStyle(fontSize: 12.5, color: _ink, fontFeatures: _tabular),
                            ),
                            Text(
                              '${t('Gharama kwa', 'Cost per')} ${selectedProduct['baseUnit']}: TSh ${money(costPerBase)}',
                              style: const TextStyle(fontSize: 12.5, color: _muted, fontFeatures: _tabular),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        style: _primaryBtn(),
                        onPressed: () => _addReceiveLine(selectedProduct),
                        child: Text(t('Ongeza mstari', 'Add line')),
                      ),
                    ],
                  ),
          );
          if (c.maxWidth >= 820) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 6, child: left),
                const SizedBox(width: 14),
                Expanded(flex: 4, child: right),
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [left, const SizedBox(height: 14), right],
          );
        }),
        const SizedBox(height: 16),
        // Added lines review & submit
        _cardPanel(
          title: '${t('Bidhaa zilizoongezwa', 'Added lines')} (${_rcvLines.length})',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_rcvLines.isEmpty)
                _emptyHint(t('Ongeza angalau bidhaa moja kabla ya kuhifadhi au kutuma kwa meneja.',
                    'Add at least one item before saving draft or submitting to manager.'))
              else ...[
                for (var i = 0; i < _rcvLines.length; i++)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: _divider))),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${_rcvLines[i]['productName']}',
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                              Text(
                                '${_rcvLines[i]['quantity']} × ${_rcvLines[i]['entryUnitLabel']} = ${_rcvLines[i]['baseUnits']} ${_rcvLines[i]['baseUnit']} · TSh ${money(_rcvLines[i]['totalCostTzs'])}'
                                '${_rcvLines[i]['expiryDate'] != null ? ' · Exp: ${_rcvLines[i]['expiryDate']}' : ''}',
                                style: const TextStyle(fontSize: 12, color: _muted),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline, color: _danger, size: 19),
                          onPressed: () => setState(() => _rcvLines.removeAt(i)),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('${t('Jumla ya units', 'Total base units')}: $grandUnits',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text('${t('Jumla ya manunuzi', 'Grand total')}: TSh ${money(grandTotal)}',
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: _plum, fontFeatures: _tabular)),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              _labeledField(
                t('Maelezo — hiari', 'Notes — optional'),
                TextField(
                  controller: _rcvNotesCtrl,
                  decoration: _inputDeco(hint: t('Maelezo ya ziada ya mapokezi...', 'Optional receiving note...')),
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  OutlinedButton(
                    style: _outlineBtn(),
                    onPressed: _busy ? null : () => _saveReceiveDraft(startNew: false),
                    child: Text(t('Hifadhi rasimu', 'Save draft')),
                  ),
                  OutlinedButton(
                    style: _outlineBtn(),
                    onPressed: _busy ? null : () => _saveReceiveDraft(startNew: true),
                    child: Text(t('Hifadhi rasimu & Anza mpya', 'Save draft & Start new')),
                  ),
                  ElevatedButton(
                    style: _primaryBtn(),
                    onPressed: _busy || _rcvLines.isEmpty ? null : _submitReceiving,
                    child: Text(t('Tuma kwa meneja', 'Submit for manager approval')),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _infoBanner(t(
                'Bei hapa ni YA KUNUNULIA kwa unit uliyochagua. Draft au pending receiving haiongezi available stock.',
                'Prices here are BUYING prices for the chosen unit. Draft or pending receivings do not increase available stock.',
              )),
            ],
          ),
        ),
      ],
    );
  }

  void _addReceiveLine(Map<String, dynamic> p) {
    final qty = int.tryParse(_rcvQtyCtrl.text.trim()) ?? 0;
    final cost = double.tryParse(_rcvCostCtrl.text.trim()) ?? -1;
    if (qty <= 0) {
      widget.onNotify(t('Ingiza idadi sahihi.', 'Enter a valid quantity.'), isError: true);
      return;
    }
    if (cost < 0) {
      widget.onNotify(t('Ingiza bei ya kununulia.', 'Enter a valid purchase cost.'), isError: true);
      return;
    }
    final exp = _rcvExpiryCtrl.text.trim();
    if (exp.isNotEmpty && DateTime.tryParse(exp) == null) {
      widget.onNotify(t('Tarehe ya expiry iwe mfano 2027-06-30.', 'Use YYYY-MM-DD for expiry date.'),
          isError: true);
      return;
    }
    final baseUnits = qty * _rcvPackFactor;
    final totalCost = qty * cost;
    setState(() {
      _rcvLines.add({
        'productId': p['id'],
        'productCode': p['code'],
        'productName': p['name'],
        'baseUnit': p['baseUnit'],
        'entryUnitLabel': _rcvPackLabel,
        'packFactor': _rcvPackFactor,
        'quantity': qty,
        'baseUnits': baseUnits,
        'unitBuyCostTzs': cost,
        'totalCostTzs': totalCost,
        'costPerBaseUnitTzs': baseUnits > 0 ? totalCost / baseUnits : 0,
        'expiryDate': exp.isEmpty ? null : exp,
      });
      _rcvQtyCtrl.text = '1';
      _rcvExpiryCtrl.clear();
    });
  }

  Future<void> _saveReceiveDraft({bool startNew = false}) async {
    final supplier = _suppliers.where((s) => s['id'] == _rcvSupplierId).firstOrNull;
    final res = await _exec(
      {
        'operation': 'SaveDraft',
        'kind': 'Receiving',
        if (_rcvDraftId != null) 'draftId': _rcvDraftId,
        'supplierId': _rcvSupplierId,
        'supplierName': supplier?['name'],
        'locationId': _rcvLocId,
        'date': _fmtDate(_rcvDate),
        'reference': _rcvRefCtrl.text.trim(),
        'notes': _rcvNotesCtrl.text.trim(),
        'lines': _rcvLines,
      },
      okMessage: startNew
          ? t('Rasimu imehifadhiwa — receiving mpya imeanzishwa.',
              'Draft saved — started a new receiving.')
          : t('Rasimu imehifadhiwa. Unaweza kurudia draft baadaye.',
              'Draft saved. You can resume it anytime.'),
    );
    if (res != null && mounted) {
      setState(() {
        _resetReceiveForm();
        _receiveSub = startNew ? 0 : 1;
      });
    }
  }

  Future<void> _submitReceiving() async {
    final supplier = _suppliers.where((s) => s['id'] == _rcvSupplierId).firstOrNull;
    final res = await _exec(
      {
        'operation': 'SubmitReceiving',
        if (_rcvDraftId != null) 'draftId': _rcvDraftId,
        'supplierId': _rcvSupplierId,
        'supplierName': supplier?['name'],
        'locationId': _rcvLocId,
        'date': _fmtDate(_rcvDate),
        'reference': _rcvRefCtrl.text.trim(),
        'notes': _rcvNotesCtrl.text.trim(),
        'lines': _rcvLines,
      },
      okMessage: t('Mapokezi yametumwa kwa meneja (Pending manager approval).',
          'Receiving submitted for manager approval.'),
    );
    if (res != null && mounted) {
      setState(() {
        _resetReceiveForm();
        _receiveSub = 2;
      });
    }
  }

  Widget _buildReceivingHistory() {
    if (_receivings.isEmpty) {
      return _emptyHint(t('Hakuna historia ya mapokezi bado.', 'No receiving history yet.'));
    }
    return Column(
      children: [
        _tableHeader([
          (t('Namba', 'Number'), 18),
          (t('Msambazaji', 'Supplier'), 22),
          (t('Eneo', 'Location'), 16),
          (t('Jumla', 'Total'), 16),
          (t('Hali', 'Status'), 14),
          ('', 14),
        ]),
        for (final r in _receivings)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: _divider))),
            child: Row(
              children: [
                Expanded(
                  flex: 18,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${r['number']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                      Text('${r['date']}', style: const TextStyle(fontSize: 11.5, color: _muted)),
                    ],
                  ),
                ),
                Expanded(flex: 22, child: Text('${r['supplierName']}', style: const TextStyle(fontSize: 13))),
                Expanded(flex: 16, child: Text('${r['locationName']}', style: const TextStyle(fontSize: 13))),
                Expanded(
                  flex: 16,
                  child: Text('TSh ${money(r['totalCostTzs'])}',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, fontFeatures: _tabular)),
                ),
                Expanded(flex: 14, child: _statusPill('${r['status']}')),
                Expanded(
                  flex: 14,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: OutlinedButton(
                      style: _smallBtn(),
                      onPressed: () => setState(() => _inspector = {'kind': 'receiving', 'item': r}),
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

  Widget _buildSuppliersManager() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _newSupplierCtrl,
                decoration: _inputDeco(hint: t('Ingiza jina la msambazaji mpya...', 'Enter new supplier name...')),
              ),
            ),
            const SizedBox(width: 10),
            ElevatedButton(
              style: _primaryBtn(),
              onPressed: _busy
                  ? null
                  : () async {
                      final name = _newSupplierCtrl.text.trim();
                      if (name.isEmpty) return;
                      await _exec({'operation': 'CreateSupplier', 'supplierName': name},
                          okMessage: t('Msambazaji amesajiliwa.', 'Supplier added.'));
                      _newSupplierCtrl.clear();
                    },
              child: Text(t('+ Sajili msambazaji', '+ Add supplier')),
            ),
          ],
        ),
        const SizedBox(height: 14),
        for (final s in _suppliers)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: _divider))),
            child: Row(
              children: [
                Expanded(
                  child: Text('${s['name']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                ),
                Text(
                  '${_receivings.where((r) => r['supplierId'] == s['id']).length} ${t('mapokezi', 'receivings')}',
                  style: const TextStyle(fontSize: 12.5, color: _muted),
                ),
              ],
            ),
          ),
      ],
    );
  }

  // ==================== TAB 3: TRANSFER ====================

  Widget _buildTransferTab() {
    final trfDrafts = _drafts.where((d) => d['kind'] == 'Transfer').toList();
    return _sectionShell(
      title: t('Hamisha bidhaa', 'Transfer'),
      subTabs: [
        _subTabBtn(t('+ Uhamisho mpya', '+ New transfer'), _transferSub == 0,
            () => setState(() => _transferSub = 0)),
        _subTabBtn('${t('Rasimu', 'Drafts')} (${trfDrafts.length})', _transferSub == 1,
            () => setState(() => _transferSub = 1)),
        _subTabBtn(t('Historia', 'History'), _transferSub == 2,
            () => setState(() => _transferSub = 2)),
      ],
      child: switch (_transferSub) {
        1 => _buildDraftList(trfDrafts, kind: 'Transfer'),
        2 => _buildTransferHistory(),
        _ => _buildTransferForm(),
      },
    );
  }

  void _resetTransferForm() {
    _trfDraftId = null;
    _trfDocCode = _newDraftCode();
    _trfDate = DateTime.now();
    _trfRefCtrl.clear();
    _trfReceiverCtrl.clear();
    _trfLines.clear();
  }

  Widget _buildTransferForm() {
    final selectedProduct = _productById(_trfSelectedProductId) ??
        (_products.isNotEmpty ? _products.first : null);
    final filtered = _filterProducts(_trfSearchCtrl.text, _trfGroup);
    final totalPages = max(1, (filtered.length / _pageSize).ceil());
    final page = _trfPage.clamp(0, totalPages - 1);
    final pageItems = filtered.skip(page * _pageSize).take(_pageSize).toList();
    final qty = int.tryParse(_trfQtyCtrl.text.trim()) ?? 0;
    final baseUnits = qty * _trfPackFactor;
    final availableMain = selectedProduct == null ? 0 : intVal(selectedProduct['mainStoreUnits']);
    final grandUnits = _trfLines.fold<int>(0, (s, l) => s + intVal(l['baseUnits']));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '${t('Hamisha', 'Transfer')} · $_trfDocCode',
              style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: _ink),
            ),
            _pill(t('Rasimu', 'Draft'), _plumSoft, _plum),
          ],
        ),
        const SizedBox(height: 12),
        _twoCol(
          _labeledField(
            t('Kutoka', 'From'),
            TextField(
              readOnly: true,
              controller: TextEditingController(text: t('Stoo kuu', 'Main store')),
              decoration: _inputDeco(filled: true),
            ),
          ),
          _labeledField(
            t('Kwenda', 'Destination'),
            _outletLocations.isEmpty
                ? Text(t('Hakuna kituo cha Bar au Jikoni kilichosajiliwa.',
                    'No Bar or Kitchen stations configured.'), style: const TextStyle(color: _danger))
                : DropdownButtonFormField<String>(
                    value: _outletLocations.any((l) => l['id'] == _trfDestLocId)
                        ? _trfDestLocId
                        : '${_outletLocations.first['id']}',
                    decoration: _inputDeco(),
                    items: [
                      for (final l in _outletLocations)
                        DropdownMenuItem(value: '${l['id']}', child: Text('${l['name']}')),
                    ],
                    onChanged: (v) => setState(() => _trfDestLocId = v),
                  ),
          ),
        ),
        const SizedBox(height: 12),
        _twoCol(
          _labeledField(t('Tarehe', 'Date'), _dateButton(_trfDate, (d) => setState(() => _trfDate = d))),
          _labeledField(
            t('Rejea / Maelezo — hiari', 'Reference / note — optional'),
            TextField(controller: _trfRefCtrl, decoration: _inputDeco()),
          ),
        ),
        const SizedBox(height: 10),
        _labeledField(
          t('Aliyepokea (Bar/Jikoni) — hiari', 'Received by (Bar/Kitchen staff) — optional'),
          TextField(controller: _trfReceiverCtrl, decoration: _inputDeco(hint: t('Jina la mhudumu/mpishi', 'Staff name'))),
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: _pill(
            t('Mtunza stoo anaandaa na kurekodi · Uhamisho wa njia moja',
                'Storekeeper prepares and posts · One-way transfer'),
            _plumSoft,
            _plum,
          ),
        ),
        const SizedBox(height: 16),
        LayoutBuilder(builder: (context, c) {
          final left = _buildProductPickerCard(
            searchCtrl: _trfSearchCtrl,
            group: _trfGroup,
            onGroup: (g) => setState(() {
              _trfGroup = g;
              _trfPage = 0;
            }),
            onSearch: () => setState(() => _trfPage = 0),
            items: pageItems,
            totalCount: filtered.length,
            page: page,
            totalPages: totalPages,
            onPage: (p) => setState(() => _trfPage = p),
            selectedId: selectedProduct?['id']?.toString(),
            onChoose: (p) => setState(() => _selectTransferProduct(p)),
          );
          final right = _cardPanel(
            title: t('Bidhaa iliyochaguliwa', 'Line item'),
            child: selectedProduct == null
                ? _emptyHint(t('Chagua bidhaa upande wa kushoto.', 'Choose a product on the left.'))
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('${selectedProduct['name']}',
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: _ink)),
                      const SizedBox(height: 2),
                      Text(
                        '${selectedProduct['code']} · ${t('Kilichopo Stoo kuu', 'Available main store')}: $availableMain ${selectedProduct['baseUnit']}',
                        style: TextStyle(fontSize: 12.5, color: baseUnits > availableMain ? _danger : _muted),
                      ),
                      const SizedBox(height: 12),
                      _labeledField(
                        t('Kizio cha kuingiza', 'Entry unit'),
                        DropdownButtonFormField<int>(
                          value: _packOptions(selectedProduct).any((o) => o.factor == _trfPackFactor)
                              ? _trfPackFactor
                              : 1,
                          decoration: _inputDeco(),
                          items: [
                            for (final opt in _packOptions(selectedProduct))
                              DropdownMenuItem(value: opt.factor, child: Text(opt.label)),
                          ],
                          onChanged: (v) {
                            if (v == null) return;
                            final opt = _packOptions(selectedProduct).firstWhere((o) => o.factor == v);
                            setState(() {
                              _trfPackFactor = opt.factor;
                              _trfPackLabel = opt.label;
                            });
                          },
                        ),
                      ),
                      const SizedBox(height: 10),
                      _labeledField(
                        t('Idadi', 'Quantity'),
                        TextField(
                          controller: _trfQtyCtrl,
                          keyboardType: TextInputType.number,
                          decoration: _inputDeco(),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: baseUnits > availableMain ? _dangerSoft : _plumSoft,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          baseUnits > availableMain
                              ? t('$baseUnits ${selectedProduct['baseUnit']} — inazidi stock iliyopo ($availableMain)!',
                                  '$baseUnits ${selectedProduct['baseUnit']} — exceeds available stock ($availableMain)!')
                              : '$baseUnits ${selectedProduct['baseUnit']}',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                            color: baseUnits > availableMain ? _danger : _ink,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        style: _primaryBtn(),
                        onPressed: () => _addTransferLine(selectedProduct),
                        child: Text(t('Ongeza mstari', 'Add line')),
                      ),
                    ],
                  ),
          );
          if (c.maxWidth >= 820) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 6, child: left),
                const SizedBox(width: 14),
                Expanded(flex: 4, child: right),
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [left, const SizedBox(height: 14), right],
          );
        }),
        const SizedBox(height: 16),
        _cardPanel(
          title: '${t('Bidhaa za kuhamisha', 'Transfer lines')} (${_trfLines.length})',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_trfLines.isEmpty)
                _emptyHint(t('Ongeza bidhaa kabla ya kuhifadhi au kurekodi uhamisho.',
                    'Add items before saving draft or posting transfer.'))
              else ...[
                for (var i = 0; i < _trfLines.length; i++)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: _divider))),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${_trfLines[i]['productName']}',
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                              Text(
                                '${_trfLines[i]['quantity']} × ${_trfLines[i]['entryUnitLabel']} = ${_trfLines[i]['baseUnits']} ${_trfLines[i]['baseUnit']}',
                                style: const TextStyle(fontSize: 12, color: _muted),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline, color: _danger, size: 19),
                          onPressed: () => setState(() => _trfLines.removeAt(i)),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 10),
                Text('${t('Jumla ya units', 'Total base units')}: $grandUnits',
                    style: const TextStyle(fontWeight: FontWeight.w800)),
              ],
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  OutlinedButton(
                    style: _outlineBtn(),
                    onPressed: _busy ? null : _saveTransferDraft,
                    child: Text(t('Hifadhi rasimu', 'Save draft')),
                  ),
                  ElevatedButton(
                    style: _primaryBtn(),
                    onPressed: _busy || _trfLines.isEmpty || _trfDestLocId == null
                        ? null
                        : _postTransfer,
                    child: Text(t('Rekodi uhamisho', 'Post transfer')),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _addTransferLine(Map<String, dynamic> p) {
    final qty = int.tryParse(_trfQtyCtrl.text.trim()) ?? 0;
    if (qty <= 0) {
      widget.onNotify(t('Ingiza idadi sahihi.', 'Enter a valid quantity.'), isError: true);
      return;
    }
    final baseUnits = qty * _trfPackFactor;
    final alreadyAdded = _trfLines
        .where((l) => l['productId'] == p['id'])
        .fold<int>(0, (s, l) => s + intVal(l['baseUnits']));
    final available = intVal(p['mainStoreUnits']);
    if (alreadyAdded + baseUnits > available) {
      widget.onNotify(
          t('Stock ya ${p['name']} haitoshi Stoo kuu (Ipo: $available).',
              'Insufficient Main Store stock for ${p['name']} (Available: $available).'),
          isError: true);
      return;
    }
    setState(() {
      _trfLines.add({
        'productId': p['id'],
        'productCode': p['code'],
        'productName': p['name'],
        'baseUnit': p['baseUnit'],
        'entryUnitLabel': _trfPackLabel,
        'packFactor': _trfPackFactor,
        'quantity': qty,
        'baseUnits': baseUnits,
        'unitBuyCostTzs': numVal(p['costPriceTzs']) * _trfPackFactor,
        'totalCostTzs': baseUnits * numVal(p['costPriceTzs']),
      });
      _trfQtyCtrl.text = '1';
    });
  }

  Future<void> _saveTransferDraft() async {
    final res = await _exec(
      {
        'operation': 'SaveDraft',
        'kind': 'Transfer',
        if (_trfDraftId != null) 'draftId': _trfDraftId,
        'fromLocationId': _mainStoreId,
        'toLocationId': _trfDestLocId ?? _mainStoreId,
        'date': _fmtDate(_trfDate),
        'reference': _trfRefCtrl.text.trim(),
        'receivedByName': _trfReceiverCtrl.text.trim(),
        'lines': _trfLines,
      },
      okMessage: t('Rasimu ya uhamisho imehifadhiwa.', 'Transfer draft saved.'),
    );
    if (res != null && mounted) {
      setState(() {
        _resetTransferForm();
        _transferSub = 1;
      });
    }
  }

  Future<void> _postTransfer() async {
    final res = await _exec(
      {
        'operation': 'PostTransfer',
        if (_trfDraftId != null) 'draftId': _trfDraftId,
        'fromLocationId': _mainStoreId,
        'toLocationId': _trfDestLocId,
        'date': _fmtDate(_trfDate),
        'reference': _trfRefCtrl.text.trim(),
        'receivedByName': _trfReceiverCtrl.text.trim(),
        'lines': _trfLines,
      },
      okMessage: t('Uhamisho umerekodiwa kikamilifu (Posted).', 'Transfer posted successfully.'),
    );
    if (res != null && mounted) {
      setState(() {
        _resetTransferForm();
        _transferSub = 2;
      });
    }
  }

  Widget _buildTransferHistory() {
    if (_transfers.isEmpty) {
      return _emptyHint(t('Hakuna historia ya uhamisho bado.', 'No transfer history yet.'));
    }
    return Column(
      children: [
        _tableHeader([
          (t('Namba', 'Number'), 18),
          (t('Njia', 'Route'), 28),
          (t('Units', 'Units'), 14),
          (t('Thamani', 'Value'), 14),
          (t('Hali', 'Status'), 12),
          ('', 14),
        ]),
        for (final tr in _transfers)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: _divider))),
            child: Row(
              children: [
                Expanded(
                  flex: 18,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${tr['number']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                      Text('${tr['date']}', style: const TextStyle(fontSize: 11.5, color: _muted)),
                    ],
                  ),
                ),
                Expanded(flex: 28, child: Text('${tr['fromLocationName']} → ${tr['toLocationName']}', style: const TextStyle(fontSize: 13))),
                Expanded(flex: 14, child: Text('${tr['totalBaseUnits']}', style: const TextStyle(fontWeight: FontWeight.w700, fontFeatures: _tabular))),
                Expanded(flex: 14, child: Text('TSh ${money(tr['totalValueTzs'])}', style: const TextStyle(fontSize: 12.5, fontFeatures: _tabular))),
                Expanded(flex: 12, child: _statusPill('${tr['status']}')),
                Expanded(
                  flex: 14,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: OutlinedButton(
                      style: _smallBtn(),
                      onPressed: () => setState(() => _inspector = {'kind': 'transfer', 'item': tr}),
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

  Widget _buildDraftList(List<Map<String, dynamic>> drafts, {required String kind}) {
    if (drafts.isEmpty) {
      return _emptyHint(t('Hakuna rasimu zilizohifadhiwa.', 'No saved drafts.'));
    }
    return Column(
      children: [
        for (final d in drafts)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: _divider))),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${d['code']} · ${d['date']}',
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                      Text(
                        kind == 'Transfer'
                            ? '${d['fromLocationName']} → ${d['toLocationName']} · ${rows(d['lines']).length} ${t('bidhaa', 'lines')}'
                            : '${d['supplierName']} → ${d['toLocationName']} · ${rows(d['lines']).length} ${t('bidhaa', 'lines')}',
                        style: const TextStyle(fontSize: 12, color: _muted),
                      ),
                    ],
                  ),
                ),
                OutlinedButton(
                  style: _smallBtn(),
                  onPressed: () => _resumeDraft(d),
                  child: Text(t('Endelea', 'Resume')),
                ),
                const SizedBox(width: 6),
                IconButton(
                  icon: const Icon(Icons.delete_outline, color: _danger, size: 19),
                  onPressed: _busy
                      ? null
                      : () => _exec({'operation': 'DeleteDraft', 'draftId': d['id']},
                          okMessage: t('Rasimu imefutwa.', 'Draft deleted.')),
                ),
              ],
            ),
          ),
      ],
    );
  }

  void _resumeDraft(Map<String, dynamic> d) {
    final kind = '${d['kind']}';
    setState(() {
      _showSettings = false;
      if (kind == 'Transfer') {
        _trfDraftId = '${d['id']}';
        _trfDocCode = '${d['code']}';
        _trfDestLocId = '${d['toLocationId']}';
        _trfDate = DateTime.tryParse('${d['date']}') ?? DateTime.now();
        _trfRefCtrl.text = '${d['reference'] ?? ''}';
        _trfReceiverCtrl.text = '${d['receivedByName'] ?? ''}';
        _trfLines
          ..clear()
          ..addAll(rows(d['lines']));
        _tab = 3;
        _transferSub = 0;
      } else {
        _rcvDraftId = '${d['id']}';
        _rcvDocCode = '${d['code']}';
        _rcvSupplierId = '${d['supplierId'] ?? _generalSupplierId}';
        _rcvLocId = '${d['toLocationId'] ?? _mainStoreId}';
        _rcvDate = DateTime.tryParse('${d['date']}') ?? DateTime.now();
        _rcvRefCtrl.text = '${d['reference'] ?? ''}';
        _rcvNotesCtrl.text = '${d['notes'] ?? ''}';
        _rcvLines
          ..clear()
          ..addAll(rows(d['lines']));
        _tab = 2;
        _receiveSub = 0;
      }
    });
  }

  // ==================== TAB 4: ADJUSTMENTS (Damage/Wastage & Approval Status) ====================

  Widget _buildAdjustmentsTab() {
    return _sectionShell(
      title: _adjustSub == 0
          ? t('Uharibifu na upotevu', 'Damage / wastage')
          : t('Hali ya idhini za meneja', 'Approval status'),
      subTabs: [
        _subTabBtn(t('Uharibifu / upotevu', 'Damage / wastage'), _adjustSub == 0,
            () => setState(() => _adjustSub = 0)),
        _subTabBtn(t('Hali ya idhini', 'Approval status'), _adjustSub == 1,
            () => setState(() => _adjustSub = 1)),
      ],
      child: _adjustSub == 0 ? _buildDamageForm() : _buildApprovalStatusList(),
    );
  }

  Widget _buildDamageForm() {
    final matches = _filterProducts(_dmgSearchCtrl.text, 'ALL');
    final prod = _productById(_dmgProductId) ?? (matches.isNotEmpty ? matches.first : null);
    final sysQty = prod == null ? 0 : _qtyAt(prod, _dmgLocId);
    final dmgQty = int.tryParse(_dmgQtyCtrl.text.trim()) ?? 0;
    final estLoss = prod == null ? 0.0 : dmgQty * numVal(prod['costPriceTzs']);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _twoCol(
          _labeledField(
            t('Eneo', 'Location'),
            DropdownButtonFormField<String>(
              value: _locationDropdownValue(_dmgLocId, includeAll: false),
              decoration: _inputDeco(),
              items: _locationDropdownItems(includeAll: false),
              onChanged: (v) => setState(() => _dmgLocId = v ?? _mainStoreId),
            ),
          ),
          _labeledField(
            t('Aina ya uharibifu', 'Reason category'),
            DropdownButtonFormField<String>(
              value: _dmgCategory,
              decoration: _inputDeco(),
              items: [
                DropdownMenuItem(value: 'Breakage', child: Text(t('Imevunjika', 'Breakage'))),
                DropdownMenuItem(value: 'Spoiled', child: Text(t('Imeharibika', 'Spoiled'))),
                DropdownMenuItem(value: 'Expired', child: Text(t('Imeisha muda', 'Expired'))),
                DropdownMenuItem(value: 'Wastage', child: Text(t('Upotevu', 'Wastage'))),
                DropdownMenuItem(value: 'Other', child: Text(t('Nyingine', 'Other'))),
              ],
              onChanged: (v) => setState(() => _dmgCategory = v ?? 'Breakage'),
            ),
          ),
        ),
        const SizedBox(height: 12),
        _twoCol(
          _labeledField(
            t('Tafuta bidhaa', 'Search product'),
            TextField(
              controller: _dmgSearchCtrl,
              decoration: _inputDeco(hint: t('Tafuta jina au msimbo...', 'Search product name or code...')),
              onChanged: (_) => setState(() {}),
            ),
          ),
          _labeledField(
            t('Bidhaa iliyochaguliwa', 'Selected product'),
            DropdownButtonFormField<String>(
              value: matches.any((p) => p['id'] == prod?['id']) ? '${prod?['id']}' : null,
              decoration: _inputDeco(),
              items: [
                for (final p in matches.take(60))
                  DropdownMenuItem(
                    value: '${p['id']}',
                    child: Text('${p['code']} · ${p['name']} (${_qtyAt(p, _dmgLocId)} ${p['baseUnit']})',
                        overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) => setState(() => _dmgProductId = v),
            ),
          ),
        ),
        const SizedBox(height: 12),
        _twoCol(
          _labeledField(
            t('Kiasi kilichoharibika (kizio cha msingi)', 'Damaged quantity (base unit)'),
            TextField(
              controller: _dmgQtyCtrl,
              keyboardType: TextInputType.number,
              decoration: _inputDeco(hint: '0'),
              onChanged: (_) => setState(() {}),
            ),
          ),
          _labeledField(
            t('Sababu / maelezo', 'Reason / explanation'),
            TextField(
              controller: _dmgReasonCtrl,
              decoration: _inputDeco(hint: t('Mfano: Mayai 6 yamevunjika wakati wa kupanga', 'e.g. 6 eggs broken during handling')),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: dmgQty > sysQty ? _dangerSoft : _plumSoft,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                prod == null
                    ? t('Chagua bidhaa', 'Select a product')
                    : '${t('Mfumo', 'System')}: $sysQty ${prod['baseUnit']}',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: dmgQty > sysQty ? _danger : _ink,
                ),
              ),
              if (dmgQty > 0)
                Text(
                  '${t('Hasara inayokadiriwa', 'Estimated loss')}: TSh ${money(estLoss)}',
                  style: const TextStyle(fontWeight: FontWeight.w700, color: _muted, fontFeatures: _tabular),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Align(
          alignment: Alignment.centerLeft,
          child: ElevatedButton(
            style: _primaryBtn(),
            onPressed: _busy || prod == null ? null : () => _submitDamage(prod),
            child: Text(t('Tuma kwa meneja', 'Submit for manager approval')),
          ),
        ),
      ],
    );
  }

  Future<void> _submitDamage(Map<String, dynamic> prod) async {
    final qty = int.tryParse(_dmgQtyCtrl.text.trim()) ?? 0;
    final reason = _dmgReasonCtrl.text.trim();
    if (qty <= 0) {
      widget.onNotify(t('Ingiza kiasi kilichoharibika.', 'Enter damaged quantity.'), isError: true);
      return;
    }
    if (reason.length < 2) {
      widget.onNotify(t('Weka sababu ya uharibifu.', 'Enter a reason for the damage.'), isError: true);
      return;
    }
    final res = await _exec(
      {
        'operation': 'SubmitDamage',
        'locationId': _dmgLocId,
        'productId': prod['id'],
        'quantity': qty,
        'category': _dmgCategory,
        'reason': reason,
      },
      okMessage: t('Taarifa ya uharibifu imetumwa kwa meneja (Pending approval).',
          'Damage report submitted for manager approval.'),
    );
    if (res != null && mounted) {
      setState(() {
        _dmgQtyCtrl.clear();
        _dmgReasonCtrl.clear();
        _adjustSub = 1;
      });
    }
  }

  Widget _buildApprovalStatusList() {
    final list = _approvals
        .where((a) => _approvalFilter == 'All' || a['status'] == _approvalFilter)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final status in const ['All', 'Pending', 'Approved', 'Rejected'])
              ChoiceChip(
                selected: _approvalFilter == status,
                selectedColor: _plumSoft,
                label: Text(_statusLabel(status)),
                onSelected: (_) => setState(() => _approvalFilter = status),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (list.isEmpty)
          _emptyHint(t('Hakuna maombi kwenye kundi hili.', 'No submissions in this filter.'))
        else
          for (final a in list)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: _divider))),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text('${a['documentNumber']}',
                                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
                            const SizedBox(width: 8),
                            _pill(_approvalTypeLabel('${a['type']}'), _rowTint, _muted),
                            const SizedBox(width: 8),
                            _statusPill('${a['status']}'),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text('${a['summary']} · ${a['locationName']}',
                            style: const TextStyle(fontSize: 13, color: _ink)),
                        if ('${a['decision'] ?? ''}'.isNotEmpty)
                          Text(
                            '${t('Uamuzi wa meneja', 'Manager decision')} (${a['decidedByName'] ?? ''}): ${a['decision']}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: a['status'] == 'Rejected' ? _danger : _teal,
                            ),
                          ),
                      ],
                    ),
                  ),
                  OutlinedButton(
                    style: _smallBtn(),
                    onPressed: () => _openApprovalInspector(a),
                    child: Text(t('Maelezo', 'Details')),
                  ),
                ],
              ),
            ),
      ],
    );
  }

  // ==================== TAB 5: REPORTS (12 Reports) ====================

  Widget _buildReportsTab() {
    final locName = StorekeeperReports.locationNameOf(_locations, _reportLocId, widget.isSwahili);
    final report = StorekeeperReports.build(
      data: _data,
      reportKey: _reportKey,
      detailed: _reportDetailed,
      locationId: _reportLocId,
      locationName: locName,
      from: _reportFrom,
      to: _reportTo,
      sw: widget.isSwahili,
    );
    final totalPages = max(1, (report.rows.length / _pageSize).ceil());
    final page = _reportPage.clamp(0, totalPages - 1);
    final pageRows = report.rows.skip(page * _pageSize).take(_pageSize).toList();
    final pageMeta = report.rowMeta.skip(page * _pageSize).take(_pageSize).toList();

    return _sectionShell(
      title: t('Ripoti za Stoo', 'Reports'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _labeledField(
            t('Chagua ripoti · aina 12', 'Select report · 12 types'),
            DropdownButtonFormField<String>(
              value: _reportKey,
              decoration: _inputDeco(),
              items: [
                for (final k in StorekeeperReports.reportKeys)
                  DropdownMenuItem(value: k, child: Text(StorekeeperReports.label(k, widget.isSwahili))),
              ],
              onChanged: (v) => setState(() {
                _reportKey = v ?? 'balances';
                _reportPage = 0;
              }),
            ),
          ),
          const SizedBox(height: 12),
          _twoCol(
            _labeledField(
              t('Muonekano', 'View'),
              DropdownButtonFormField<bool>(
                value: _reportDetailed,
                decoration: _inputDeco(),
                items: [
                  DropdownMenuItem(value: false, child: Text(t('Muhtasari', 'Summary'))),
                  DropdownMenuItem(value: true, child: Text(t('Kwa undani', 'Detailed'))),
                ],
                onChanged: (v) => setState(() {
                  _reportDetailed = v ?? false;
                  _reportPage = 0;
                }),
              ),
            ),
            _labeledField(
              t('Eneo', 'Location'),
              DropdownButtonFormField<String>(
                value: _locationDropdownValue(_reportLocId, includeAll: true),
                decoration: _inputDeco(),
                items: _locationDropdownItems(includeAll: true),
                onChanged: (v) => setState(() {
                  _reportLocId = v ?? 'ALL';
                  _reportPage = 0;
                }),
              ),
            ),
          ),
          const SizedBox(height: 12),
          _twoCol(
            _labeledField(t('Kuanzia tarehe', 'From date'), _dateButton(_reportFrom, (d) => setState(() => _reportFrom = d))),
            _labeledField(t('Hadi tarehe', 'To date'), _dateButton(_reportTo, (d) => setState(() => _reportTo = d))),
          ),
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
              OutlinedButton(
                style: _outlineBtn(),
                onPressed: () => _exportReport(report, 'pdf'),
                child: const Text('PDF'),
              ),
              OutlinedButton(
                style: _outlineBtn(),
                onPressed: () => _exportReport(report, 'xlsx'),
                child: const Text('Excel'),
              ),
              OutlinedButton(
                style: _outlineBtn(),
                onPressed: () => _exportReport(report, 'print'),
                child: const Text('Print 80 mm'),
              ),
              OutlinedButton(
                style: _outlineBtn(),
                onPressed: () => _exportReport(report, 'printA4'),
                child: const Text('Print A4'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (report.notice != null) ...[
            _infoBanner(report.notice!),
            const SizedBox(height: 12),
          ],
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(color: _plumSoft, borderRadius: BorderRadius.circular(10)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(report.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: _ink)),
                const SizedBox(height: 2),
                Text(report.subtitle, style: const TextStyle(fontSize: 12.5, color: _muted)),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Report table
          _tableHeader([
            for (final h in report.headers) (h, 16),
            ('', 16),
          ]),
          if (pageRows.isEmpty)
            _emptyHint(t('Hakuna taarifa kwenye kipindi hiki.', 'No records found for this filter.'))
          else
            for (var i = 0; i < pageRows.length; i++)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
                decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: _divider))),
                child: Row(
                  children: [
                    for (final cell in pageRows[i])
                      Expanded(
                        flex: 16,
                        child: Text(cell, style: const TextStyle(fontSize: 13, fontFeatures: _tabular)),
                      ),
                    Expanded(
                      flex: 16,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: OutlinedButton(
                          style: _smallBtn(),
                          onPressed: () => setState(() => _inspector = pageMeta[i]),
                          child: Text(t('Maelezo / Historia', 'Details / History')),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          const SizedBox(height: 12),
          _pager(page, totalPages, report.rows.length, (next) => setState(() => _reportPage = next)),
        ],
      ),
    );
  }

  Future<void> _exportReport(StorekeeperReportData report, String format) async {
    try {
      await BarBill.report(report.title, report.headers, report.rows, format,
          paperWidthMm: format == 'print' ? 80 : null);
      widget.onNotify(format == 'print' || format == 'printA4'
          ? t('Ripoti imetumwa kwenye printa.', 'Report sent to printer.')
          : t('Ripoti imepakuliwa.', 'Report exported.'));
    } catch (e) {
      widget.onNotify('$e', isError: true);
    }
  }

  // ==================== RIGHT-SIDE DETAILS / HISTORY INSPECTOR ====================

  Widget _buildInspectorPanel(Map<String, dynamic> info) {
    final kind = '${info['kind']}';
    final item = info['item'] is Map
        ? Map<String, dynamic>.from(info['item'] as Map)
        : <String, dynamic>{};

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  t('Maelezo & Historia', 'Details & History'),
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: _ink),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded, size: 19),
                onPressed: () => setState(() => _inspector = null),
              ),
            ],
          ),
          const Divider(height: 16),
          if (kind == 'product') _buildProductInspector(item)
          else if (kind == 'receiving') _buildReceivingInspector(item)
          else if (kind == 'transfer') _buildTransferInspector(item)
          else if (kind == 'stockCount') _buildStockCountInspector(item)
          else if (kind == 'damage') _buildDamageInspector(item)
          else if (kind == 'deletion') _buildDeletionInspector(item)
          else _buildGenericInspector(item),
        ],
      ),
    );
  }

  Widget _buildProductInspector(Map<String, dynamic> p) {
    final pid = '${p['id']}';
    final prodMovements = _movements.where((m) => m['barProductId'] == pid).take(25).toList();
    final prodPrices = _priceChanges.where((x) => x['productId'] == pid).take(8).toList();
    final locMap = p['locationBalances'] is Map ? p['locationBalances'] as Map : {};

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('${p['name']}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 2),
        Text('${p['code']} · ${p['category']} · ${p['baseUnit']}',
            style: const TextStyle(fontSize: 12.5, color: _muted)),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              style: _smallBtn(),
              onPressed: () => _openEditProduct(p),
              icon: const Icon(Icons.edit_outlined, size: 15),
              label: Text(t('Hariri', 'Edit')),
            ),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: _danger,
                side: BorderSide(color: _danger.withOpacity(0.4)),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                minimumSize: Size.zero,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
              ),
              onPressed: '${p['status']}' == 'Pending deletion approval'
                  ? null
                  : () => _openDeleteProduct(p),
              icon: const Icon(Icons.delete_outline, size: 15),
              label: Text(t('Omba kufuta', 'Request delete')),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _detailRow(
            t('Bei ya kuuza', 'Selling price'),
            p['isIngredient'] == true
                ? t('Ingredient (haiuzwi)', 'Ingredient')
                : (numVal(p['priceTzs']) > 0 ? 'TSh ${money(p['priceTzs'])}' : t('Haijawekwa', 'Not set'))),
        _detailRow(t('Bei ya kununulia', 'Purchase cost'), 'TSh ${money(p['costPriceTzs'])} / ${p['baseUnit']}'),
        if ('${p['defaultStationName'] ?? ''}'.isNotEmpty)
          _detailRow(t('Sehemu ya print', 'Print station'), '${p['defaultStationName']}'),
        _detailRow(t('Kiwango cha chini', 'Min reorder point'), '${p['minReorderPoint']} ${p['baseUnit']}'),
        _detailRow(t('Kifurushi cha kawaida', 'Standard pack'), '${p['unitsPerCrate']} ${p['baseUnit']}'),
        const SizedBox(height: 10),
        Text(t('Salio kwa maeneo', 'Balances by location'),
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
        const SizedBox(height: 6),
        for (final loc in _locations)
          _detailRow('${loc['name']}', '${intVal(locMap[loc['id']])} ${p['baseUnit']}'),
        if (prodPrices.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(t('Mabadiliko ya bei', 'Purchase cost history'),
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
          const SizedBox(height: 4),
          for (final pc in prodPrices)
            Text(
              '${'${pc['occurredAt']}'.substring(0, 10)}: TSh ${money(pc['previousCostTzs'])} → TSh ${money(pc['newCostTzs'])} (${pc['supplierName']})',
              style: const TextStyle(fontSize: 12, color: _muted),
            ),
        ],
        const SizedBox(height: 12),
        Text(t('Mienendo ya hivi karibuni (${prodMovements.length})', 'Recent movements (${prodMovements.length})'),
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
        const SizedBox(height: 6),
        if (prodMovements.isEmpty)
          _emptyHint(t('Hakuna mienendo bado.', 'No movements recorded yet.'))
        else
          for (final m in prodMovements)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 6),
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: _divider))),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('${m['movementType']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                      Text(
                          '${m['createdAt']}'.length >= 10 ? '${m['createdAt']}'.substring(0, 10) : '',
                          style: const TextStyle(fontSize: 11, color: _muted)),
                    ],
                  ),
                  Text(
                    'Stoo: ${intVal(m['deltaMainStoreUnits']) >= 0 ? '+' : ''}${m['deltaMainStoreUnits']} · Outlet: ${intVal(m['deltaFrontBarUnits']) >= 0 ? '+' : ''}${m['deltaFrontBarUnits']}',
                    style: const TextStyle(fontSize: 12, fontFeatures: _tabular),
                  ),
                  if ('${m['notes'] ?? ''}'.isNotEmpty)
                    Text('${m['notes']}', style: const TextStyle(fontSize: 11.5, color: _muted)),
                ],
              ),
            ),
      ],
    );
  }

  Widget _buildReceivingInspector(Map<String, dynamic> r) {
    final lines = rows(r['lines']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('${r['number']}', style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
            _statusPill('${r['status']}'),
          ],
        ),
        const SizedBox(height: 8),
        _detailRow(t('Msambazaji', 'Supplier'), '${r['supplierName']}'),
        _detailRow(t('Eneo', 'Location'), '${r['locationName']}'),
        _detailRow(t('Tarehe', 'Date'), '${r['date']}'),
        if ('${r['reference'] ?? ''}'.isNotEmpty) _detailRow(t('Rejea', 'Ref'), '${r['reference']}'),
        _detailRow(t('Aliyetuma', 'Submitted by'), '${r['submittedByName']}'),
        if ('${r['decision'] ?? ''}'.isNotEmpty)
          _detailRow(t('Uamuzi wa meneja', 'Manager decision'), '${r['decision']} (${r['decidedByName'] ?? ''})'),
        const Divider(height: 18),
        for (final l in lines)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              '• ${l['productName']}: ${l['quantity']} ${l['entryUnitLabel']} (${l['baseUnits']} ${l['baseUnit']}) — TSh ${money(l['totalCostTzs'])}',
              style: const TextStyle(fontSize: 12.5),
            ),
          ),
        const SizedBox(height: 8),
        _detailRow(t('Jumla ya gharama', 'Total cost'), 'TSh ${money(r['totalCostTzs'])}'),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              style: _smallBtn(),
              onPressed: () => BarBill.report(
                '${t('Hati ya kupokea bidhaa', 'Goods Receiving Note')} ${r['number']}',
                [t('Bidhaa', 'Product'), t('Kizio', 'Unit'), t('Idadi', 'Qty'), 'Units', t('Jumla', 'Total')],
                [
                  for (final l in lines)
                    ['${l['productName']}', '${l['entryUnitLabel']}', '${l['quantity']}', '${l['baseUnits']}', 'TSh ${money(l['totalCostTzs'])}'],
                ],
                'pdf',
              ),
              icon: const Icon(Icons.picture_as_pdf_outlined, size: 15),
              label: const Text('PDF'),
            ),
            OutlinedButton.icon(
              style: _smallBtn(),
              onPressed: () => BarBill.report(
                '${t('Hati ya kupokea bidhaa', 'Goods Receiving Note')} ${r['number']}',
                [t('Bidhaa', 'Product'), t('Idadi', 'Qty'), t('Jumla', 'Total')],
                [for (final l in lines) ['${l['productName']}', '${l['baseUnits']} ${l['baseUnit']}', 'TSh ${money(l['totalCostTzs'])}']],
                'printA4',
              ),
              icon: const Icon(Icons.print_outlined, size: 15),
              label: const Text('Print A4'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildTransferInspector(Map<String, dynamic> tr) {
    final lines = rows(tr['lines']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('${tr['number']}', style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
            _statusPill('${tr['status']}'),
          ],
        ),
        const SizedBox(height: 8),
        _detailRow(t('Kutoka', 'From'), '${tr['fromLocationName']}'),
        _detailRow(t('Kwenda', 'To'), '${tr['toLocationName']}'),
        _detailRow(t('Tarehe', 'Date'), '${tr['date']}'),
        _detailRow(t('Aliyerekodi', 'Posted by'), '${tr['createdByName']}'),
        if ('${tr['receivedByName'] ?? ''}'.isNotEmpty)
          _detailRow(t('Aliyepokea', 'Received by'), '${tr['receivedByName']}'),
        const Divider(height: 18),
        for (final l in lines)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              '• ${l['productName']}: ${l['quantity']} ${l['entryUnitLabel']} (${l['baseUnits']} ${l['baseUnit']})',
              style: const TextStyle(fontSize: 12.5),
            ),
          ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          style: _smallBtn(),
          onPressed: () => BarBill.report(
            '${t('Hati ya kuhamisha bidhaa', 'Stock Transfer Note')} ${tr['number']}',
            [t('Bidhaa', 'Product'), t('Kizio', 'Unit'), t('Idadi', 'Qty'), 'Units'],
            [for (final l in lines) ['${l['productName']}', '${l['entryUnitLabel']}', '${l['quantity']}', '${l['baseUnits']} ${l['baseUnit']}']],
            'pdf',
          ),
          icon: const Icon(Icons.print_outlined, size: 15),
          label: Text(t('Chapisha / PDF', 'Print / PDF')),
        ),
      ],
    );
  }

  Widget _buildStockCountInspector(Map<String, dynamic> c) {
    final lines = rows(c['lines']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('${c['number']}', style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
            _statusPill('${c['status']}'),
          ],
        ),
        const SizedBox(height: 8),
        _detailRow(t('Eneo', 'Location'), '${c['locationName']}'),
        _detailRow(t('Tarehe', 'Date'), '${c['date']}'),
        _detailRow(t('Sababu', 'Explanation'), '${c['reason']}'),
        if ('${c['decision'] ?? ''}'.isNotEmpty)
          _detailRow(t('Uamuzi wa meneja', 'Manager decision'), '${c['decision']}'),
        const Divider(height: 16),
        for (final l in lines)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              '• ${l['productName']}: ${t('Mfumo', 'Sys')} ${l['systemQty']} → ${t('Hesabu', 'Count')} ${l['countedQty']} (${intVal(l['difference']) > 0 ? '+' : ''}${l['difference']})',
              style: const TextStyle(fontSize: 12.5),
            ),
          ),
      ],
    );
  }

  Widget _buildDamageInspector(Map<String, dynamic> d) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('${d['number']}', style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
            _statusPill('${d['status']}'),
          ],
        ),
        const SizedBox(height: 8),
        _detailRow(t('Bidhaa', 'Product'), '${d['productName']}'),
        _detailRow(t('Eneo', 'Location'), '${d['locationName']}'),
        _detailRow(t('Kiasi', 'Quantity'), '-${d['quantity']} ${d['baseUnit']}'),
        _detailRow(t('Aina', 'Category'), '${d['category']}'),
        _detailRow(t('Sababu', 'Reason'), '${d['reason']}'),
        _detailRow(t('Hasara', 'Loss value'), 'TSh ${money(d['totalLossTzs'])}'),
        if ('${d['decision'] ?? ''}'.isNotEmpty)
          _detailRow(t('Uamuzi wa meneja', 'Manager decision'), '${d['decision']} (${d['decidedByName'] ?? ''})'),
      ],
    );
  }

  Widget _buildDeletionInspector(Map<String, dynamic> d) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('${d['targetName']}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(
          '${d['targetType'] == 'Category' ? t('Futa category', 'Delete category') : t('Futa bidhaa', 'Delete product')} · ${d['number']}',
          style: const TextStyle(fontSize: 12.5, color: _muted),
        ),
        const SizedBox(height: 10),
        _detailRow(t('Sababu', 'Reason'), '${d['reason']}'),
        if ('${d['reassignToCategoryName'] ?? ''}'.isNotEmpty)
          _detailRow(t('Hamishia bidhaa', 'Reassign products to'),
              '${d['reassignToCategoryName']} (${intVal(d['affectedProductCount'])})'),
        const SizedBox(height: 8),
        Align(alignment: Alignment.centerLeft, child: _statusPill('${d['status']}')),
        if ('${d['decision'] ?? ''}'.isNotEmpty) ...[
          const SizedBox(height: 8),
          _detailRow(t('Uamuzi wa meneja', 'Manager decision'), '${d['decision']} (${d['decidedByName'] ?? ''})'),
        ],
        const SizedBox(height: 12),
        _infoBanner(t(
          'Approver: Manager · Hakuna kitufe cha kuapprove kwa Storekeeper.',
          'Approver: Manager · Storekeeper has no approve button.',
        )),
      ],
    );
  }

  Widget _buildGenericInspector(Map<String, dynamic> item) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final e in item.entries.take(12))
          _detailRow(e.key, '${e.value ?? ''}'),
      ],
    );
  }

  void _openApprovalInspector(Map<String, dynamic> approval) {
    final type = '${approval['type']}';
    final resId = approval['resourceId'];
    if (type == 'Receiving') {
      final doc = _receivings.where((r) => r['id'] == resId).firstOrNull;
      if (doc != null) {
        setState(() => _inspector = {'kind': 'receiving', 'item': doc});
        return;
      }
    } else if (type == 'StockCount') {
      final doc = _stockCounts.where((c) => c['id'] == resId).firstOrNull;
      if (doc != null) {
        setState(() => _inspector = {'kind': 'stockCount', 'item': doc});
        return;
      }
    } else if (type == 'Damage') {
      final doc = _damages.where((d) => d['id'] == resId).firstOrNull;
      if (doc != null) {
        setState(() => _inspector = {'kind': 'damage', 'item': doc});
        return;
      }
    } else if (type == 'DeleteProduct' || type == 'DeleteCategory') {
      final doc = _deletionRequests.where((d) => d['id'] == resId).firstOrNull;
      if (doc != null) {
        setState(() => _inspector = {'kind': 'deletion', 'item': doc});
        return;
      }
    }
    setState(() => _inspector = {'kind': 'approval', 'item': approval});
  }

  // ==================== MANAGER APPROVALS MODE ====================

  Widget _buildManagerApprovalsView() {
    final pending = _approvals.where((a) => a['status'] == 'Pending').toList();
    final decided = _approvals.where((a) => a['status'] != 'Pending').take(30).toList();
    return Container(
      color: _canvas,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionShell(
            title: t('Idhini za Mtunza Stoo (${pending.length})',
                'Storekeeper approvals (${pending.length})'),
            child: _loading
                ? const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: CircularProgressIndicator()),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_error != null) _buildErrorBanner(_error!),
                      if (pending.isEmpty)
                        _emptyHint(t('Hakuna ombi la stoo linalosubiri idhini.',
                            'No pending storekeeper submissions.'))
                      else
                        for (final a in pending)
                          _managerApprovalCard(a),
                      if (decided.isNotEmpty) ...[
                        const SizedBox(height: 18),
                        Text(t('Maamuzi ya hivi karibuni', 'Recent decisions'),
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                        const SizedBox(height: 8),
                        for (final a in decided)
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text('${a['documentNumber']} · ${a['summary']}',
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                            subtitle: Text('${a['decidedByName'] ?? ''}: ${a['decision'] ?? ''}',
                                style: const TextStyle(fontSize: 12, color: _muted)),
                            trailing: _statusPill('${a['status']}'),
                          ),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _managerApprovalCard(Map<String, dynamic> a) {
    final isOwn = a['requestedBy'] == _actorId;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _rowTint,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${a['documentNumber']} · ${_approvalTypeLabel('${a['type']}')} · ${a['locationName']}',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                ),
              ),
              _statusPill('Pending'),
            ],
          ),
          const SizedBox(height: 4),
          Text('${a['summary']}', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
          Text('${t('Aliyetuma', 'Submitted by')}: ${a['requestedByName']} · ${a['reason']}',
              style: const TextStyle(fontSize: 12.5, color: _muted)),
          const SizedBox(height: 10),
          if (isOwn)
            Text(
              t('Huwezi kuidhinisha ombi lako mwenyewe.', 'You cannot approve your own submission.'),
              style: const TextStyle(color: _danger, fontWeight: FontWeight.w700, fontSize: 12.5),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _teal,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: _busy ? null : () => _decideDialog(a, approve: true),
                  icon: const Icon(Icons.check_rounded, size: 17),
                  label: Text(t('Idhinisha', 'Approve')),
                ),
                OutlinedButton.icon(
                  style: _outlineBtn(danger: true),
                  onPressed: _busy ? null : () => _decideDialog(a, approve: false),
                  icon: const Icon(Icons.close_rounded, size: 17),
                  label: Text(t('Kataa', 'Reject')),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Future<void> _decideDialog(Map<String, dynamic> approval, {required bool approve}) async {
    _decisionCtrl.clear();
    _pinCtrl.clear();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(approve
            ? t('Idhinisha ${approval['documentNumber']}', 'Approve ${approval['documentNumber']}')
            : t('Kataa ${approval['documentNumber']}', 'Reject ${approval['documentNumber']}')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('${approval['summary']}', style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            TextField(
              controller: _decisionCtrl,
              decoration: _inputDeco(hint: t('Sababu ya uamuzi', 'Decision reason')),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _pinCtrl,
              obscureText: true,
              keyboardType: TextInputType.number,
              decoration: _inputDeco(hint: t('PIN ya meneja', 'Manager PIN')),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('Ghairi', 'Cancel'))),
          ElevatedButton(
            style: _primaryBtn(),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(approve ? t('Idhinisha', 'Approve') : t('Kataa', 'Reject')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    if (_decisionCtrl.text.trim().isEmpty || _pinCtrl.text.trim().isEmpty) {
      widget.onNotify(t('Weka sababu na PIN ya meneja.', 'Enter decision reason and manager PIN.'),
          isError: true);
      return;
    }
    await _exec(
      {
        'operation': 'Decide',
        'resourceId': approval['id'],
        'approve': approve,
        'decision': _decisionCtrl.text.trim(),
        'pin': _pinCtrl.text.trim(),
      },
      okMessage: approve
          ? t('Imeidhinishwa na stock imesasishwa.', 'Approved and stock updated.')
          : t('Ombi limekataliwa.', 'Submission rejected.'),
    );
  }

  // ==================== SHARED UI HELPERS ====================

  Widget _buildProductPickerCard({
    required TextEditingController searchCtrl,
    required String group,
    required ValueChanged<String> onGroup,
    required VoidCallback onSearch,
    required List<Map<String, dynamic>> items,
    required int totalCount,
    required int page,
    required int totalPages,
    required ValueChanged<int> onPage,
    required String? selectedId,
    required ValueChanged<Map<String, dynamic>> onChoose,
  }) {
    return _cardPanel(
      title: t('Chagua bidhaa', 'Choose product'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _twoCol(
            _labeledField(
              t('Tafuta jina / msimbo', 'Search name / code'),
              TextField(
                controller: searchCtrl,
                decoration: _inputDeco(),
                onChanged: (_) => onSearch(),
              ),
            ),
            _labeledField(
              t('Kundi', 'Category'),
              DropdownButtonFormField<String>(
                value: group,
                decoration: _inputDeco(),
                items: [
                  DropdownMenuItem(value: 'ALL', child: Text(t('Makundi yote', 'All categories'))),
                  DropdownMenuItem(value: 'Vinywaji', child: Text(t('Vinywaji', 'Drinks'))),
                  DropdownMenuItem(value: 'Vyakula', child: Text(t('Vyakula', 'Food'))),
                  DropdownMenuItem(value: 'Ingredients', child: Text(t('Viungo / Ingredients', 'Ingredients'))),
                ],
                onChanged: (v) => onGroup(v ?? 'ALL'),
              ),
            ),
          ),
          const SizedBox(height: 12),
          _tableHeader([
            (t('Msimbo', 'Code'), 18),
            (t('Bidhaa', 'Product'), 42),
            (t('Kizio', 'Unit'), 18),
            ('', 22),
          ]),
          if (items.isEmpty)
            _emptyHint(t('Hakuna bidhaa zilizopatikana.', 'No products found.'))
          else
            for (final p in items)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: _divider))),
                child: Row(
                  children: [
                    Expanded(flex: 18, child: Text('${p['code']}', style: const TextStyle(fontSize: 12.5, fontFeatures: _tabular))),
                    Expanded(flex: 42, child: Text('${p['name']}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13))),
                    Expanded(flex: 18, child: Text('${p['baseUnit']}', style: const TextStyle(fontSize: 12.5))),
                    Expanded(
                      flex: 22,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            backgroundColor: p['id'] == selectedId ? _plumSoft : _surface,
                            foregroundColor: p['id'] == selectedId ? _plum : _ink,
                            side: BorderSide(color: p['id'] == selectedId ? _plum : _border),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            minimumSize: Size.zero,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          onPressed: () => onChoose(p),
                          child: Text(
                            p['id'] == selectedId
                                ? '✓ ${t('Imechaguliwa', 'Chosen')}'
                                : t('Chagua', 'Select'),
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          const SizedBox(height: 10),
          _pager(page, totalPages, totalCount, onPage),
        ],
      ),
    );
  }

  Widget _sectionShell({required String title, List<Widget>? subTabs, required Widget child}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: _ink)),
            _pill(t('Eneo la Mtunza Stoo', 'Storekeeper workspace'), _plumSoft, _plum),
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
          child: Material(
        color: Colors.transparent,
        child: child,
      ),
        ),
      ],
    );
  }

  Widget _cardPanel({required String title, required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: _ink)),
          const SizedBox(height: 10),
          child,
        ],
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
            Text(label, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: _muted)),
            const SizedBox(height: 6),
            Text(value, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: accent, fontFeatures: _tabular)),
            const SizedBox(height: 4),
            Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, color: _muted)),
          ],
        ),
      ),
    );
  }

  Widget _subTabBtn(String label, bool active, VoidCallback onTap) {
    return OutlinedButton(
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
  }

  Widget _twoCol(Widget left, Widget right) {
    return LayoutBuilder(builder: (context, c) {
      if (c.maxWidth < 560) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [left, const SizedBox(height: 10), right],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: left),
          const SizedBox(width: 14),
          Expanded(child: right),
        ],
      );
    });
  }

  Widget _labeledField(String label, Widget field) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: _muted)),
        const SizedBox(height: 5),
        field,
      ],
    );
  }

  InputDecoration _inputDeco({String? hint, bool filled = false, bool dense = false}) {
    return InputDecoration(
      hintText: hint,
      isDense: dense,
      filled: filled,
      fillColor: filled ? _rowTint : _surface,
      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: dense ? 8 : 12),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(9), borderSide: const BorderSide(color: _inputBorder)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(9), borderSide: const BorderSide(color: _inputBorder)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(9), borderSide: const BorderSide(color: _plum, width: 1.4)),
    );
  }

  Widget _dateButton(DateTime current, ValueChanged<DateTime> onPicked) {
    return OutlinedButton.icon(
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
  }

  Widget _tableHeader(List<(String, int)> cols) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: _border, width: 1.2))),
      child: Row(
        children: [
          for (final (label, flex) in cols)
            Expanded(
              flex: flex,
              child: Text(label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: _ink)),
            ),
        ],
      ),
    );
  }

  Widget _pager(int page, int totalPages, int totalItems, ValueChanged<int> onPage) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          '${t('Jumla', 'Total')}: $totalItems · ${t('Ukurasa', 'Page')} ${page + 1}/$totalPages',
          style: const TextStyle(fontSize: 12, color: _muted),
        ),
        Row(
          children: [
            OutlinedButton(
              style: _smallBtn(),
              onPressed: page > 0 ? () => onPage(page - 1) : null,
              child: Text(t('Nyuma', 'Prev')),
            ),
            const SizedBox(width: 6),
            OutlinedButton(
              style: _smallBtn(),
              onPressed: page + 1 < totalPages ? () => onPage(page + 1) : null,
              child: Text(t('Mbele', 'Next')),
            ),
          ],
        ),
      ],
    );
  }

  List<DropdownMenuItem<String>> _locationDropdownItems({required bool includeAll}) {
    return [
      if (includeAll)
        DropdownMenuItem(value: 'ALL', child: Text(t('Maeneo yote', 'All locations'))),
      for (final l in _locations)
        DropdownMenuItem(value: '${l['id']}', child: Text('${l['name']}')),
    ];
  }

  String _locationDropdownValue(String current, {required bool includeAll}) {
    if (includeAll && current == 'ALL') return 'ALL';
    if (_locations.any((l) => l['id'] == current)) return current;
    return includeAll ? 'ALL' : (_locations.isNotEmpty ? '${_locations.first['id']}' : _mainStoreId);
  }

  String _approvalTypeLabel(String type) {
    switch (type) {
      case 'Receiving':
        return t('Mapokezi', 'Receiving');
      case 'StockCount':
        return t('Hesabu ya stoo', 'Stock count');
      case 'Damage':
        return t('Uharibifu', 'Damage');
      case 'DeleteProduct':
        return t('Futa bidhaa', 'Delete product');
      case 'DeleteCategory':
        return t('Futa category', 'Delete category');
      default:
        return type;
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'All':
        return t('Zote', 'All');
      case 'Pending':
        return t('Inasubiri meneja', 'Pending');
      case 'Approved':
        return t('Imeidhinishwa', 'Approved');
      case 'Rejected':
        return t('Imekataliwa', 'Rejected');
      case 'Posted':
        return t('Imerekodiwa', 'Posted');
      case 'Active':
        return t('Inatumika', 'Active');
      case 'Pending deletion approval':
        return t('Inasubiri kufutwa', 'Pending deletion approval');
      default:
        return status;
    }
  }

  Widget _statusPill(String status) {
    final (bg, fg) = switch (status) {
      'Approved' || 'Posted' || 'Active' => (_tealSoft, _teal),
      'Rejected' => (_dangerSoft, _danger),
      _ => (_amberSoft, _amber),
    };
    return _pill(_statusLabel(status), bg, fg);
  }

  Widget _pill(String label, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Text(label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: fg)),
    );
  }

  Widget _detailRow(String k, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 130, child: Text(k, style: const TextStyle(fontSize: 12.5, color: _muted))),
          Expanded(child: Text(v, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: _ink))),
        ],
      ),
    );
  }

  Widget _infoBanner(String text) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _plumSoft,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _plum.withOpacity(0.25)),
      ),
      child: Text(text, style: const TextStyle(fontSize: 12.5, color: _ink, fontWeight: FontWeight.w600)),
    );
  }

  Widget _buildErrorBanner(String msg) {
    return Container(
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
  }

  Widget _buildConflictBanner() {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _amberSoft,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _amber.withOpacity(0.35)),
      ),
      child: Text(
        t('Kuna rekodi ${_syncConflicts.length} za offline zinazohitaji mapitio. Taarifa zako zimehifadhiwa salama.',
            '${_syncConflicts.length} offline records require review. Your data remains safely preserved.'),
        style: const TextStyle(color: _amber, fontWeight: FontWeight.w700, fontSize: 12.5),
      ),
    );
  }

  Widget _emptyHint(String msg) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 18),
      child: Text(msg, style: const TextStyle(color: _muted, fontSize: 13)),
    );
  }

  ButtonStyle _primaryBtn() => ElevatedButton.styleFrom(
        backgroundColor: _plum,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
      );

  ButtonStyle _outlineBtn({bool danger = false}) => OutlinedButton.styleFrom(
        backgroundColor: _surface,
        foregroundColor: danger ? _danger : _ink,
        side: BorderSide(color: danger ? _danger.withOpacity(0.4) : _border),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
