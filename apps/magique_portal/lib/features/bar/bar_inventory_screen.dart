import 'package:magique_bar_ui/widgets/settlement_tools.dart';
import 'package:magique_bar_ui/widgets/measured_stock_control.dart';
import 'package:magique_bar_ui/widgets/stock_emergency_control.dart';
import 'dart:async';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:magique_bar_ui/widgets/staff_bills.dart';
import 'package:magique_bar_ui/widgets/quick_staff_register_dialog.dart';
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
import 'tabs/bar_guests_offers_tab.dart';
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
  bool _loading = true;
  bool _refreshingWorkspace = false;
  Timer? _workspaceRefreshTimer;
  String? _workspaceOwner;
  BarWorkspaceSnapshot _snapshot = BarClassic.offlineFallback();

  bool get _isStorekeeper => widget.state.currentRole == UserRole.mainStoreManager;

  bool get _isOwnerRole => const [
        UserRole.executiveOwner,
        UserRole.managingDirector,
        UserRole.systemAdministrator,
      ].contains(widget.state.currentRole);

  bool get _isBarManager {
    final role = widget.state.currentRole;
    return role == UserRole.barOperationsManager ||
        role == UserRole.barSupervisor ||
        role == UserRole.groupBarManager ||
        role == UserRole.directorOfOperations ||
        _isOwnerRole ||
        widget.state.currentPersona.isGroupOwner;
  }

  bool get _isManagerOrStore => _isBarManager || _isStorekeeper;

  int _resolveAuthorizedScreen(int requested) {
    final role = widget.state.currentRole;
    if (role == UserRole.mainStoreManager) return 3;
    if (role == UserRole.barCashier) return 1;
    if (_isOwnerRole) {
      return const [6, 7, 8].contains(requested) ? requested : 6;
    }
    if (role == UserRole.inventoryAuditor) return 6;
    if (role == UserRole.barOperationsManager ||
        role == UserRole.groupBarManager ||
        role == UserRole.directorOfOperations) {
      return const [0, 1, 2, 3, 6, 7, 8].contains(requested) ? requested : 6;
    }
    if (role == UserRole.barSupervisor) {
      return const [0, 1, 2, 6].contains(requested) ? requested : 6;
    }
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
      if (!mounted || owner != ApiService.currentUserId) return;
      setState(() {
        if (wsJson != null) {
          _snapshot = BarWorkspaceSnapshot.fromJson(wsJson);
          _workspaceOwner = owner;
        } else {
          if (_workspaceOwner != owner) _snapshot = BarClassic.offlineFallback();
        }
        _loading = false;
      });
    } finally {
      _refreshingWorkspace = false;
    }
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
      case 4:
        return sw ? 'Stoo' : 'Storekeeper';
      case 5:
      case 6:
        return _isOwnerRole
            ? (sw ? 'Mmiliki' : 'Owner')
            : (sw ? 'Meneja' : 'Manager');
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
            StorekeeperWorkspace(
              key: ValueKey('portal-storekeeper:${widget.state.currentUserId}:${_snapshot.businessUnitId}'),
              snapshot: _snapshot,
              isSwahili: sw,
              onRefresh: _loadWorkspace,
              onNotify: _notify,
              onLock: widget.state.lockToTerminalGrid,
              onSignOut: widget.state.logout,
              onLanguage: widget.state.toggleLanguage,
            )
          else if (_activeScreen == 5 || _activeScreen == 6)
            _isOwnerRole
                ? OwnerWorkspace(
                    key: ValueKey('portal-owner:${widget.state.currentUserId}:${_snapshot.businessUnitId}'),
                    snapshot: _snapshot,
                    fallbackBusinessUnitId: resolvedBusinessUnitId,
                    isSwahili: sw,
                    onRefresh: _loadWorkspace,
                    onNotify: _notify,
                    onLock: widget.state.lockToTerminalGrid,
                    onSignOut: widget.state.logout,
                    onLanguage: widget.state.toggleLanguage,
                  )
                : ManagerWorkspace(
                    key: ValueKey('portal-manager:${widget.state.currentUserId}:${_snapshot.businessUnitId}'),
                    snapshot: _snapshot,
                    isSwahili: sw,
                    readOnly: widget.state.currentRole == UserRole.inventoryAuditor,
                    onRefresh: _loadWorkspace,
                    onNotify: _notify,
                    onLock: widget.state.lockToTerminalGrid,
                    onSignOut: widget.state.logout,
                    onLanguage: widget.state.toggleLanguage,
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
