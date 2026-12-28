import 'package:magique_bar_ui/widgets/stock_manager_workspace.dart';
import 'package:magique_bar_ui/widgets/settlement_tools.dart';
import 'package:magique_bar_ui/widgets/measured_stock_control.dart';
import 'package:magique_bar_ui/widgets/stock_emergency_control.dart';
import 'dart:async';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:magique_bar_ui/widgets/staff_bills.dart';
import 'package:magique_bar_ui/widgets/quick_staff_register_dialog.dart';
import 'bulk_bottles.dart';
import 'package:flutter/material.dart';
import 'package:magique_core/core/localization/app_strings.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/utils/responsive.dart';
import 'package:magique_ui/shared/widgets/common_widgets.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_bar_ui/magique_bar_ui.dart';
import 'tabs/reports_settlement_tab.dart';
import 'tabs/bar_guests_offers_tab.dart';
import 'tabs/bar_receive_stock_tab.dart';
import 'tabs/daily_stock_sheet.dart';
import 'tabs/bar_venue_setup_tab.dart';

/// Standalone Router for Bar Screens.
/// Routes:
///   0: Order
///   1: Cashier
///   2: Bar Queue
///   3: Bar Stock
///   4: Open Shift
///   5: Close Shift
///   6: Shift Cash
///   7: Guests
class BarInventoryScreen extends StatefulWidget {
  final AppState state;

  const BarInventoryScreen({super.key, required this.state});

  @override
  State<BarInventoryScreen> createState() => _BarInventoryScreenState();
}

class _BarInventoryScreenState extends State<BarInventoryScreen> {
  Timer? _idle;
  void _touch(PointerEvent e) {
    if (e is PointerDownEvent || e is PointerScrollEvent) _reset();
  }

  bool _key(KeyEvent e) {
    _reset();
    return false;
  }

  void _reset() {
    _idle?.cancel();
    if (![
      UserRole.waiterFloorStaff,
      UserRole.frontBarBartender,
      UserRole.barCashier,
      UserRole.kitchenChef
    ].contains(widget.state.currentRole)) {
      return;
    }
    _idle = Timer(const Duration(seconds: 30), () {
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).popUntil((r) => r.isFirst);
      widget.state.lockToTerminalGrid();
    });
  }

  @override
  void dispose() {
    _workspaceRefreshTimer?.cancel();
    _idle?.cancel();
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_touch);
    HardwareKeyboard.instance.removeHandler(_key);
    super.dispose();
  }

  int _activeScreen = 0;
  int _reportSection = 0;
  ShiftAuditMode _shiftMode = ShiftAuditMode.open;
  bool _loading = true;
  bool _refreshingWorkspace = false;
  Timer? _workspaceRefreshTimer;
  String? _workspaceOwner;
  BarWorkspaceSnapshot _snapshot = BarClassic.offlineFallback();
  BarReportsModel? _reports;
  DateTimeRange _reportRange = DateTimeRange(
    start: DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day),
    end: DateTime.now(),
  );
  bool _reportsLoading = false;
  bool _reportsFailed = false;
  int _reportRequestId = 0;

  bool get _isStorekeeper => widget.state.currentRole == UserRole.mainStoreManager;

  bool get _isBarManager {
    final role = widget.state.currentRole;
    return role == UserRole.barOperationsManager ||
        role == UserRole.barSupervisor ||
        role == UserRole.managingDirector ||
        role == UserRole.systemAdministrator ||
        widget.state.currentPersona.isGroupOwner;
  }

  bool get _isManagerOrStore => _isBarManager || _isStorekeeper;

  bool get _canAuditOrReport =>
      widget.state.currentRole == UserRole.managingDirector ||
      widget.state.currentRole == UserRole.barOperationsManager ||
      widget.state.currentRole == UserRole.barSupervisor ||
      widget.state.currentRole == UserRole.inventoryAuditor ||
      widget.state.currentPersona.isGroupOwner;

  int _resolveAuthorizedScreen(int requested) {
    final role = widget.state.currentRole;
    if (role == UserRole.mainStoreManager) {
      return const [3, 4, 6].contains(requested) ? requested : 3;
    }
    if (_isBarManager) {
      if ((requested == 5 || requested == 6) && !_canAuditOrReport) return 3;
      return requested.clamp(0, 8);
    }

    // Portal staff should land only on the work their role handles. Managers
    // retain the full venue workspace; directors and auditors get reporting.
    if (role == UserRole.managingDirector || role == UserRole.inventoryAuditor) {
      return 6;
    }
    if (role == UserRole.barSupervisor) {
      return const [0, 1, 2, 5, 6].contains(requested) ? requested : 6;
    }
    if (role == UserRole.barCashier) return requested == 6 ? 6 : 1;
    if (role == UserRole.frontBarBartender) {
      return requested == 0 || requested == 2 ? requested : 2;
    }
    if (role == UserRole.kitchenChef) return 2;
    if (role == UserRole.waiterFloorStaff) return 0;
    return requested.clamp(0, 8);
  }

  @override
  void initState() {
    super.initState();
    GestureBinding.instance.pointerRouter.addGlobalRoute(_touch);
    HardwareKeyboard.instance.addHandler(_key);
    _reset();
    if (widget.state.currentRole == UserRole.managingDirector ||
        widget.state.currentPersona.isGroupOwner) {
      _reportSection = 1;
    }
    _activeScreen = _resolveAuthorizedScreen(widget.state.subScreenIndex);
    final cached = ApiService.cachedBarWorkspace();
    if (cached != null) {
      _snapshot = BarWorkspaceSnapshot.fromJson(cached);
      _workspaceOwner = ApiService.currentUserId;
      _loading = false;
    }
    _restoreWorkspaceThenLoad();
    _workspaceRefreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted && ApiService.hasActiveSession) _loadWorkspace();
    });
  }

  @override
  void didUpdateWidget(covariant BarInventoryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = _resolveAuthorizedScreen(widget.state.subScreenIndex);
    if (next != _activeScreen) {
      setState(() => _activeScreen = next);
      if (next == 6) _loadReportsOnly();
    }
  }

  Future<void> _restoreWorkspaceThenLoad() async {
    if (_workspaceOwner == null) {
      final owner = ApiService.currentUserId;
      final saved = await ApiService.loadSavedBarWorkspace();
      if (!mounted || owner != ApiService.currentUserId) return;
      if (saved != null && _workspaceOwner == null) {
        setState(() {
          _snapshot = BarWorkspaceSnapshot.fromJson(saved);
          _workspaceOwner = owner;
          _loading = false;
        });
      }
    }
    if (mounted) await _loadWorkspace();
  }

  Future<void> _loadWorkspace() async {
    if (_refreshingWorkspace) return;
    _refreshingWorkspace = true;
    final owner = ApiService.currentUserId;
    try {
    final wsJson = await ApiService.fetchBarWorkspace();
    Map<String, dynamic>? repJson;
    if (_canAuditOrReport && _activeScreen == 6) {
      repJson = await _fetchReports();
    }
    if (!mounted || owner != ApiService.currentUserId) return;
    setState(() {
      if (wsJson != null) {
        _snapshot = BarWorkspaceSnapshot.fromJson(wsJson);
        _workspaceOwner = owner;
      } else {
        if (_workspaceOwner != owner) _snapshot = BarClassic.offlineFallback();
      }
      if (repJson != null) {
        _reports = BarReportsModel.fromJson(repJson);
        _reportsFailed = false;
      } else if (_canAuditOrReport && _activeScreen == 6) {
        _reportsFailed = true;
      }
      _reportsLoading = false;
      _loading = false;
    });
    } finally { _refreshingWorkspace = false; }
  }

  Future<void> _loadReportsOnly() async {
    if (!_canAuditOrReport) return;
    final requestId = ++_reportRequestId;
    setState(() { _reportsLoading = true; _reportsFailed = false; });
    final repJson = await _fetchReports();
    if (!mounted || requestId != _reportRequestId) return;
    setState(() {
      if (repJson != null) {
        _reports = BarReportsModel.fromJson(repJson);
      } else {
        _reportsFailed = true;
      }
      _reportsLoading = false;
    });
  }

  Future<Map<String, dynamic>?> _fetchReports() => ApiService.fetchBarReports(
        fromUtc: DateTime(_reportRange.start.year, _reportRange.start.month,
                _reportRange.start.day).toUtc(),
        toUtc: _reportRange.end.toUtc(),
      );

  void _changeReportRange(DateTimeRange range) {
    setState(() {
      _reportRange = range;
      _reports = null;
    });
    _loadReportsOnly();
  }

  void _notify(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message,
            style:
                const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
        backgroundColor: isError ? AppColors.dangerRed : BarClassic.ink,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _openExcelProducts(String unit, bool sw,
      {String? initialChoice}) async {
    final choice = initialChoice ??
        await showDialog<String>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(
                sw ? 'Ongeza bidhaa kwa Excel' : 'Add products from Excel'),
            content: Column(mainAxisSize: MainAxisSize.min, children: [
              ListTile(
                leading: const Icon(Icons.inventory_2_outlined),
                title: Text(sw
                    ? 'Orodha ya stock sheet (bidhaa 338)'
                    : 'Stock sheet list (338 products)'),
                subtitle: Text(sw
                    ? 'Kagua orodha; bidhaa mpya zinaanza na stock 0.'
                    : 'Review the list; new products start at 0 stock.'),
                onTap: () => Navigator.pop(context, 'stock-sheet'),
              ),
              ListTile(
                leading: const Icon(Icons.upload_file_outlined),
                title: Text(
                    sw ? 'Pakia Excel yako' : 'Upload your Excel template'),
                subtitle: Text(sw
                    ? 'Kwa bidhaa mpya zisizo kwenye orodha.'
                    : 'For custom products outside the stock sheet list.'),
                onTap: () => Navigator.pop(context, 'upload'),
              ),
            ]),
          ),
        );
    if (choice == 'stock-sheet' && mounted) {
      await DailyStockSheet.openCatalog(
        context: context,
        unit: unit,
        snapshot: _snapshot,
        sw: sw,
        refresh: _loadWorkspace,
        notify: _notify,
      );
    } else if (choice == 'upload' && mounted) {
      final count = await showDialog<int>(
        context: context,
        barrierDismissible: false,
        builder: (_) => BulkBottles(
          unit: unit,
          sw: sw,
          stations: _snapshot.stations
              .where((s) => s.businessUnitId == unit)
              .toList(),
        ),
      );
      if (count == null || !mounted) return;
      _notify(sw ? 'Bidhaa $count zimeongezwa' : 'Added $count products');
      await _loadWorkspace();
    }
  }

  String _activeTitle(AppStrings s) {
    final sw = widget.state.isSwahili;
    switch (_activeScreen) {
      case 0:
        return sw ? 'Ukumbi & Oda' : 'Floor & Orders';
      case 1:
        return s.barCashierTab;
      case 2:
        return s.barQueueTab;
      case 3:
        return sw ? 'Menyu & Stoo' : 'Menu & Stock';
      case 4:
        return sw ? 'Pokea Mzigo' : 'Receive Stock';
      case 5:
        return sw ? 'Zamu (Fungua & Funga)' : 'Shifts';
      case 6:
        return sw ? 'Ripoti za Baa' : 'Bar Reports';
      case 7:
        return s.barGuestsTab;
      case 8:
        return sw ? 'Ukumbi & Kaunta' : 'Floor & Counters';
      default:
        return s.menuBarStock;
    }
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.state.isSwahili;
    final s = AppStrings.of(widget.state.currentLanguage);
    final resolvedBusinessUnitId = _snapshot.businessUnitId ??
        widget.state.selectedBusinessUnitId ??
        (widget.state.businessUnits.isNotEmpty
            ? widget.state.businessUnits.first.id
            : null);

    return SingleChildScrollView(
      padding: Responsive.pagePadding(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_isManagerOrStore)
            MeasuredStockControl(snapshot: _snapshot, sw: sw, refresh: _loadWorkspace),
          StockEmergencyControl(unit: resolvedBusinessUnitId, until: _snapshot.stockOverrideUntilUtc,
            canManage: widget.state.currentRole == UserRole.barOperationsManager ||
              widget.state.currentRole == UserRole.barSupervisor ||
              widget.state.currentRole == UserRole.managingDirector ||
              widget.state.currentRole == UserRole.systemAdministrator || widget.state.currentPersona.isGroupOwner,
            sw: sw, offline: false, refresh: _loadWorkspace),
          ModulePageHeader(
            title: _activeTitle(s),
            actions: [
              if ([UserRole.executiveOwner, UserRole.managingDirector, UserRole.systemAdministrator].contains(widget.state.currentRole))
                ElevatedButton.icon(
                  icon: const Icon(Icons.business_center_outlined, size: 18),
                  label: Text(sw ? 'Eneo la Mmiliki' : 'Owner workspace'),
                  onPressed: () => showDialog<void>(context: context, builder: (ctx) => Dialog(
                    child: SizedBox(width: 1240, height: 820, child: Column(children: [
                      Align(alignment: Alignment.centerRight, child: IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close))),
                      Expanded(child: SingleChildScrollView(padding: const EdgeInsets.all(16), child: OwnerWorkspace(
                        snapshot: _snapshot,
                        fallbackBusinessUnitId: resolvedBusinessUnitId,
                        isSwahili: sw,
                        onRefresh: _loadWorkspace,
                        onNotify: _notify,
                      ))),
                    ])),
                  )),
                ),
              if ([UserRole.barOperationsManager, UserRole.barSupervisor, UserRole.groupBarManager, UserRole.directorOfOperations].contains(widget.state.currentRole)) ...[
                ElevatedButton.icon(
                  icon: const Icon(Icons.admin_panel_settings_outlined, size: 18),
                  label: Text(sw ? 'Eneo la Meneja' : 'Manager workspace'),
                  onPressed: () => showDialog<void>(context: context, builder: (ctx) => Dialog(
                    child: SizedBox(width: 1200, height: 800, child: Column(children: [
                      Align(alignment: Alignment.centerRight, child: IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close))),
                      Expanded(child: SingleChildScrollView(padding: const EdgeInsets.all(16), child: ManagerWorkspace(
                        snapshot: _snapshot,
                        isSwahili: sw,
                        onRefresh: _loadWorkspace,
                        onNotify: _notify,
                      ))),
                    ])),
                  )),
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.fact_check_outlined),
                  label: Text(sw ? 'Maombi ya cashier' : 'Cashier approvals'),
                  onPressed: () => showDialog<void>(context: context, builder: (ctx) => Dialog(
                    child: SizedBox(width: 1100, height: 760, child: Column(children: [
                      Align(alignment: Alignment.centerRight, child: IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close))),
                      Expanded(child: SingleChildScrollView(padding: const EdgeInsets.all(16), child: CashierWorkspace(
                        snapshot: _snapshot, isSwahili: sw, managerApprovalsOnly: true,
                        onRefresh: _loadWorkspace, onNotify: _notify,
                      ))),
                    ])),
                  )),
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.inventory_outlined),
                  label: Text(sw ? 'Maombi ya stoo' : 'Store approvals'),
                  onPressed: () => showDialog<void>(context: context, builder: (ctx) => Dialog(
                    child: SizedBox(width: 1100, height: 760, child: Column(children: [
                      Align(alignment: Alignment.centerRight, child: IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close))),
                      Expanded(child: SingleChildScrollView(padding: const EdgeInsets.all(16), child: StorekeeperWorkspace(
                        snapshot: _snapshot, isSwahili: sw, managerApprovalsOnly: true,
                        onRefresh: _loadWorkspace, onNotify: _notify,
                      ))),
                    ])),
                  )),
                ),
              ],
              RoleSummaryReport(unit: resolvedBusinessUnitId, sw: sw),
              if (resolvedBusinessUnitId != null &&
                  (widget.state.currentRole == UserRole.barOperationsManager ||
                   widget.state.currentRole == UserRole.managingDirector ||
                   widget.state.currentRole == UserRole.systemAdministrator ||
                   widget.state.currentPersona.isGroupOwner))
                ElevatedButton.icon(
                  icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                  label: Text(sw ? 'Sajili Mhudumu Haraka' : 'Quick Add Staff'),
                  onPressed: () => QuickStaffRegisterDialog.show(
                    context, widget.state,
                    businessUnitId: resolvedBusinessUnitId,
                    onStaffAdded: _loadWorkspace,
                  ),
                ),
              if (_isManagerOrStore ||
                  widget.state.currentRole == UserRole.waiterFloorStaff ||
                  widget.state.currentRole == UserRole.frontBarBartender ||
                  widget.state.currentRole == UserRole.barCashier ||
                  widget.state.currentRole == UserRole.barSupervisor)
                BarDutyButton(
                    snapshot: _snapshot,
                    venue: resolvedBusinessUnitId,
                    sw: sw,
                    refresh: _loadWorkspace),
              OutlinedButton.icon(
                onPressed: _loading ? null : _loadWorkspace,
                icon: _loading
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: AppColors.primaryBlue),
                      )
                    : const Icon(Icons.sync_rounded, size: 16),
                label: Text(
                  s.refreshLabel,
                  style: const TextStyle(
                      fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
                style: OutlinedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppColors.textPrimary,
                  side: const BorderSide(color: AppColors.borderLight),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
              ),
              if (_activeScreen == 3 &&
                  _isBarManager &&
                  resolvedBusinessUnitId != null)
                PopupMenuButton<String>(
                  tooltip: sw ? 'Bidhaa' : 'Products',
                  onSelected: (action) {
                    if (action == 'new') {
                      AddBarProductDialog.show(
                        context: context,
                        businessUnitId: resolvedBusinessUnitId,
                        stations: _snapshot.stations,
                        isSwahili: sw,
                        onSuccess: _loadWorkspace,
                        onNotify: _notify,
                      );
                    } else {
                      _openExcelProducts(resolvedBusinessUnitId, sw,
                          initialChoice: action);
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                        value: 'new',
                        child: Text(sw ? 'Bidhaa mpya' : 'Add product')),
                    PopupMenuItem(
                        value: 'stock-sheet',
                        child: Text(
                            sw ? 'Orodha ya stock sheet' : 'Stock sheet list')),
                    PopupMenuItem(
                        value: 'upload',
                        child: Text(sw ? 'Pakia Excel yako' : 'Upload Excel')),
                  ],
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.borderLight),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.inventory_2_outlined,
                          size: 17, color: AppColors.textPrimary),
                      const SizedBox(width: 7),
                      Text(sw ? 'Bidhaa' : 'Products',
                          style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary)),
                      const SizedBox(width: 5),
                      const Icon(Icons.arrow_drop_down,
                          size: 18, color: AppColors.textSecondary),
                    ]),
                  ),
                ),
              if (_activeScreen == 3 && _isBarManager)
                ElevatedButton.icon(
                  onPressed: () => BarReceiveStockTab.openReceivePanel(
                    context: context,
                    snapshot: _snapshot,
                    businessUnitId: resolvedBusinessUnitId,
                    isSwahili: sw,
                    onRefresh: _loadWorkspace,
                    onNotify: _notify,
                  ),
                  icon: const Icon(Icons.local_shipping_outlined, size: 17),
                  label: Text(sw ? 'Pokea stoo kuu' : 'Receive at main store',
                      style: const TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w700)),
                ),
              if (_activeScreen == 4 && _isBarManager)
                ElevatedButton.icon(
                  onPressed: () => BarReceiveStockTab.openReceivePanel(
                    context: context,
                    snapshot: _snapshot,
                    businessUnitId: resolvedBusinessUnitId,
                    isSwahili: sw,
                    onRefresh: _loadWorkspace,
                    onNotify: _notify,
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryBlue,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                  ),
                  icon: const Icon(Icons.local_shipping_outlined, size: 17),
                  label: Text(sw ? '+ Pokea Mzigo' : '+ Receive Stock',
                      style: const TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w700)),
                ),
            ],
          ),

          if (_activeScreen == 0 &&
              _snapshot.businessUnitId != null &&
              (widget.state.currentRole == UserRole.waiterFloorStaff ||
                  widget.state.currentRole == UserRole.frontBarBartender))
            StaffBills(
                key: ValueKey(_snapshot.businessUnitId),
                venue: _snapshot.businessUnitId!,
                sw: sw,
                cashier: false,
                refresh: _loadWorkspace),
          // DEDICATED SINGLE-PURPOSE WORKSPACE SCREEN (Zero Numbered Sub-Pills)
          if (_activeScreen == 0)
            BarFloorAndCockpitScreen(
              snapshot: _snapshot,
              fallbackBusinessUnitId: resolvedBusinessUnitId,
              isSwahili: sw,
              canManageCatalog: _isManagerOrStore,
              canPlaceOrder:
                  widget.state.currentRole == UserRole.waiterFloorStaff ||
                      widget.state.currentRole == UserRole.frontBarBartender,
              canCloseOrder: _isManagerOrStore ||
                  widget.state.currentRole == UserRole.barCashier ||
                  widget.state.currentRole == UserRole.barSupervisor,
              currentUserName: widget.state.currentPersona.name,
              showBarCounter:
                  widget.state.currentRole != UserRole.waiterFloorStaff,
              bartenderCounterOnly:
                  widget.state.currentRole == UserRole.frontBarBartender,
              onRefresh: _loadWorkspace,
              onNotify: _notify,
            )
          else if (_activeScreen == 1)
            PosCashierView(
              snapshot: _snapshot,
              isSwahili: sw,
              canConfirmPayments: widget.state.currentRole ==
                      UserRole.barCashier ||
                  widget.state.currentRole == UserRole.barOperationsManager ||
                  widget.state.currentRole == UserRole.barSupervisor,
              onRefresh: _loadWorkspace,
              onNotify: _notify,
              onLock: widget.state.lockToTerminalGrid,
              onSignOut: widget.state.logout,
              onLanguage: widget.state.toggleLanguage,
            )
          else if (_activeScreen == 2)
            PosBdsQueueView(
              snapshot: _snapshot,
              isSwahili: sw,
              initialStationFilterMode: widget.state.currentRole == UserRole.kitchenChef ? 'KITCHEN' :
                  widget.state.currentRole == UserRole.frontBarBartender ? 'BAR' : 'ALL',
              canAcceptRestockDelivery:
                  widget.state.currentRole == UserRole.frontBarBartender,
              canRequestRestock: widget.state.currentRole ==
                      UserRole.frontBarBartender ||
                  widget.state.currentRole == UserRole.barOperationsManager ||
                  widget.state.currentRole == UserRole.barSupervisor ||
                  widget.state.currentPersona.isGroupOwner,
              canIssueTickets:
                  widget.state.currentRole == UserRole.frontBarBartender ||
                      widget.state.currentRole == UserRole.kitchenChef,
              onRefresh: _loadWorkspace,
              onNotify: _notify,
            )
          else if (_activeScreen == 3 || _activeScreen == 4)
            _isStorekeeper
                ? StorekeeperWorkspace(
                    key: ValueKey('portal-storekeeper:${widget.state.currentUserId}:${_snapshot.businessUnitId}'),
                    snapshot: _snapshot,
                    isSwahili: sw,
                    onRefresh: _loadWorkspace,
                    onNotify: _notify,
                    onLock: widget.state.lockToTerminalGrid,
                    onSignOut: widget.state.logout,
                    onLanguage: widget.state.toggleLanguage,
                  )
                : StockManagerWorkspace(
                    snapshot: _snapshot,
                    sw: sw,
                    refresh: _loadWorkspace,
                    notify: _notify,
                    transferPinRequired: _isBarManager,
                    canApproveStock: _isBarManager,
                  )
          else if (_activeScreen == 5)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: SegmentedButton<ShiftAuditMode>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(
                        value: ShiftAuditMode.open,
                        icon: const Icon(Icons.lock_open_rounded, size: 16),
                        label: Text(s.barOpenShift),
                      ),
                      ButtonSegment(
                        value: ShiftAuditMode.close,
                        icon: const Icon(Icons.assignment_turned_in_outlined,
                            size: 16),
                        label: Text(s.barCloseShift),
                      ),
                    ],
                    selected: {_shiftMode},
                    onSelectionChanged: (sel) =>
                        setState(() => _shiftMode = sel.first),
                  ),
                ),
                const SizedBox(height: 14),
                ShiftHandoverTab(
                  key: ValueKey('shift-${_shiftMode.name}'),
                  snapshot: _snapshot,
                  mode: _shiftMode,
                  isSwahili: sw,
                  canApproveBreakage: _canAuditOrReport,
                  onRefresh: _loadWorkspace,
                  onNotify: _notify,
                ),
              ],
            )
          else if (_activeScreen == 6 && !_canAuditOrReport)
            SizedBox(
              height: 640,
              child: MagiqueReportsCenter(
                snapshot: _snapshot,
                isSwahili: sw,
                allowedTabs: _isStorekeeper
                    ? const [1, 2, 3]
                    : (widget.state.currentRole == UserRole.barCashier
                        ? const [0, 4]
                        : null),
                onNotify: (msg, {bool isError = false}) {
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(msg),
                    backgroundColor:
                        isError ? AppColors.dangerRed : AppColors.successGreen,
                  ));
                },
              ),
            )
          else if (_activeScreen == 6)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      avatar: const Icon(Icons.storefront_outlined, size: 16),
                      label: Text(sw ? 'Muhtasari wa venue' : 'Venue overview'),
                      selected: _reportSection == 0,
                      onSelected: (_) => setState(() => _reportSection = 0),
                    ),
                    ChoiceChip(
                      avatar: const Icon(Icons.analytics_outlined, size: 16),
                      label: Text(sw ? 'Kundi na uchambuzi' : 'Group & analytics'),
                      selected: _reportSection == 1,
                      onSelected: (_) => setState(() => _reportSection = 1),
                    ),
                    if (_canAuditOrReport)
                      ChoiceChip(
                        avatar: const Icon(Icons.bar_chart_rounded, size: 16),
                        label: Text(sw ? 'Mauzo ya Wakuu' : 'Management Sales'),
                        selected: _reportSection == 2,
                        onSelected: (_) => setState(() => _reportSection = 2),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                if (_reportSection == 0)
                  _reportsLoading && _reports == null
                      ? const Center(child: Padding(
                          padding: EdgeInsets.all(36),
                          child: CircularProgressIndicator(),
                        ))
                      : _reportsFailed && _reports == null
                          ? Center(child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(mainAxisSize: MainAxisSize.min, children: [
                                Text(sw ? 'Ripoti hazikupatikana.' : 'Reports could not be loaded.'),
                                const SizedBox(height: 8),
                                OutlinedButton.icon(
                                  onPressed: _loadReportsOnly,
                                  icon: const Icon(Icons.refresh),
                                  label: Text(sw ? 'Jaribu tena' : 'Try again'),
                                ),
                              ]),
                            ))
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                SizedBox(
                                  height: 640,
                                  child: MagiqueReportsCenter(
                                    snapshot: _snapshot,
                                    isSwahili: sw,
                                    onNotify: (msg, {bool isError = false}) {
                                      if (!mounted) return;
                                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                                        content: Text(msg),
                                        backgroundColor: isError ? AppColors.dangerRed : AppColors.successGreen,
                                      ));
                                    },
                                  ),
                                ),
                                const SizedBox(height: 16),
                                ReportsSettlementTab(
                                  reports: _reports,
                                  fallbackShifts: _snapshot.recentShifts,
                                  isSwahili: sw,
                                  selectedRange: _reportRange,
                                  isRefreshing: _reportsLoading,
                                  onRangeChanged: _changeReportRange,
                                ),
                              ],
                            )
                else if (_reportSection == 2)
                  SizedBox(height: 640, child: ManagementSalesDashboard(
                    venue: resolvedBusinessUnitId, isSwahili: sw,
                  ))
                else
                  BarEnterpriseOversightTab(
                    businessUnitId: resolvedBusinessUnitId,
                    isSwahili: sw,
                    onNotify: _notify,
                  ),
              ],
            )
          else if (_activeScreen == 7)
            BarGuestsOffersTab(
              snapshot: _snapshot,
              fallbackBusinessUnitId: resolvedBusinessUnitId,
              isSwahili: sw,
              canManageGuestsAndOffers: _isBarManager,
              onRefresh: _loadWorkspace,
              onNotify: _notify,
            )
          else
            BarVenueSetupTab(
              snapshot: _snapshot,
              fallbackBusinessUnitId: resolvedBusinessUnitId,
              isSwahili: sw,
              canManageSetup: _isBarManager,
              onRefresh: _loadWorkspace,
              onNotify: _notify,
            ),
        ],
      ),
    );
  }
}
