import 'dart:async';
import 'package:magique_bar_ui/widgets/staff_bills.dart';
import 'package:magique_bar_ui/widgets/counter_desk.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:magique_bar_ui/magique_bar_ui.dart';
import 'package:magique_core/magique_core.dart';
import 'package:magique_core/core/services/bar_offline_till.dart';
import 'package:magique_hardware/magique_hardware.dart';
import 'package:magique_ui/magique_ui.dart';
import 'pos_brand_theme.dart';
import 'widgets/pos_terminal_settings_dialog.dart';
import 'widgets/quick_staff_register_dialog.dart';
import 'widgets/terminal_printer_setup.dart';

/// Mobile & Tablet Hospitality POS Shell.
/// Role-smart landing: Muhudumu -> Order, Cashier -> Cashier, Bartender/Cooker -> Bar/Jikoni Queue, Manager -> All + Shift.
class PosShell extends StatefulWidget {
  final AppState state;

  const PosShell({super.key, required this.state});

  @override
  State<PosShell> createState() => _PosShellState();
}

class _PosShellState extends State<PosShell> {
  String? get _printVenueName => widget.state.businessUnits
      .where((b) => b.id == _snapshot.businessUnitId).firstOrNull?.name ??
      widget.state.currentPersona.businessUnitName;
  bool _printingStationTickets = false;
  final Set<String> _observedQueuedTickets = {};
  bool _stationPrintInitialized = false;

  Future<void> _printStationTickets(BarWorkspaceSnapshot snapshot) async {
    if (_printingStationTickets || !BarBill.windows) return;
    _printingStationTickets = true;
    try {
      final queued = snapshot.stationTickets.where((t) => t.status == 'Queued').toList();
      if (!_stationPrintInitialized) {
        _observedQueuedTickets.addAll(queued.map((t) => t.id));
        _stationPrintInitialized = true;
        return;
      }
      final newTickets = queued.where((t) => !_observedQueuedTickets.contains(t.id)).toList();
      _observedQueuedTickets.addAll(queued.map((t) => t.id));
      if (newTickets.isEmpty) return;
      final routes = (await WorkstationHardwareStore.instance.load()).printRoutes;
      for (final ticket in newTickets) {
        if (!routes.containsKey('station:${ticket.stationId}')) continue;
        final printer = await BarBill.stationPrinter(ticket.stationId);
        if (printer == null) continue;
        if (!await ApiService.claimStationPrint(ticket.id)) continue;
        try {
          await BarBill.printStationTicket(ticket, printer, venueName: _printVenueName);
        } catch (_) {
          if (mounted) _notify('Check printer · ${ticket.ticketNumber}', isError: true);
        }
      }
    } finally {
      _printingStationTickets = false;
    }
  }
  int _selectedIndex = 0;
  bool _loading = true;
  bool _isOfflineFallback = false;
  bool _offlineTillAvailable = false;
  BarWorkspaceSnapshot _snapshot = BarClassic.offlineFallback();
  ShiftAuditMode _shiftMode = ShiftAuditMode.close;
  Timer? _idleTimer;
  Timer? _workspaceSyncTimer;
  bool _isSyncingWorkspace = false;
  int _idleSecondsRemaining = 60;
  String? _lastActiveUserId;
  UserRole? _lastActiveRole;

  bool get _canManageShift {
    final role = widget.state.currentRole;
    return _canManageBarOperations || role == UserRole.mainStoreManager;
  }

  bool get _canManageBarOperations {
    final role = widget.state.currentRole;
    return role == UserRole.barOperationsManager ||
        role == UserRole.barSupervisor ||
        role == UserRole.mainStoreManager ||
        widget.state.currentPersona.isGroupOwner;
  }

  bool get _canVoidItems {
    final role = widget.state.currentRole;
    return role == UserRole.barOperationsManager ||
        role == UserRole.barSupervisor ||
        role == UserRole.mainStoreManager ||
        widget.state.currentPersona.isGroupOwner;
  }

  String get _queueFilterMode {
    final dept = widget.state.currentPersona.department.toLowerCase();
    if (widget.state.currentRole == UserRole.kitchenChef ||
        dept.contains('kitchen') ||
        dept.contains('jikoni') ||
        dept.contains('cook')) {
      return 'KITCHEN';
    }
    if (widget.state.currentRole == UserRole.frontBarBartender) {
      return 'BAR';
    }
    return 'ALL';
  }

  int _resolveDefaultTabIndex() {
    final dept = widget.state.currentPersona.department.toLowerCase();
    if (widget.state.currentRole == UserRole.barCashier ||
        dept.contains('cashier') ||
        dept.contains('keshia')) {
      return 1; // Cashier
    }
    if (widget.state.currentRole == UserRole.frontBarBartender) {
      return 1; // Bartender tabs: [order, queue, stock] -> Queue is index 1
    }
    if (widget.state.currentRole == UserRole.kitchenChef ||
        dept.contains('kitchen') ||
        dept.contains('jikoni') ||
        dept.contains('cook')) {
      return 0; // Kitchen tabs: [queue] -> Queue is index 0
    }
    return 0; // Order (Muhudumu / Manager)
  }

  @override
  void initState() {
    super.initState();
    _selectedIndex = _resolveDefaultTabIndex();
    _lastActiveUserId = widget.state.currentUserId;
    _lastActiveRole = widget.state.currentRole;
    widget.state.addListener(_onAppStateChanged);
    widget.state.onRealtimeNotificationReceived = _onRealtimeEvent;
    _resetIdleTimer();
    _startIdleCountdown();
    GestureBinding.instance.pointerRouter.addGlobalRoute(_handleGlobalPointer);
    HardwareKeyboard.instance.addHandler(_handleGlobalKey);
    _loadWorkspace();
    unawaited(_checkOfflineTill());
    _workspaceSyncTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted && widget.state.isLoggedIn) {
        _loadWorkspace(silent: true);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        MandatoryCredentialDialogs.checkAndPrompt(context, widget.state, pinOnly: true);
      }
    });
  }

  Future<void> _checkOfflineTill() async {
    try {
      final tills = await BarOfflineTill.instance.contexts();
      if (mounted) setState(() => _offlineTillAvailable = tills.isNotEmpty);
    } catch (_) {
      // No native till storage is available on this platform.
    }
  }

  void _handleGlobalPointer(PointerEvent event) {
    if (event is PointerDownEvent ||
        event is PointerMoveEvent ||
        event is PointerScrollEvent) {
      _resetIdleTimer();
    }
  }

  bool _handleGlobalKey(KeyEvent event) {
    _resetIdleTimer();
    return false;
  }

  int get _timeout => widget.state.posLockAfterOrder && widget.state.currentRole==UserRole.waiterFloorStaff
      ? 15 : widget.state.posIdleTimeoutSeconds;
  void _resetIdleTimer() {
    final configured = _timeout;
    _idleSecondsRemaining = configured;
  }

  void _startIdleCountdown() {
    _idleTimer?.cancel();
    _idleTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final configured = _timeout;
      if (configured <= 0) return;
      if (_idleSecondsRemaining > 1) {
        setState(() => _idleSecondsRemaining--);
      } else {
        _idleTimer?.cancel();
        Navigator.of(context,rootNavigator:true).popUntil((r)=>r.isFirst);
        widget.state.lockToTerminalGrid();
      }
    });
  }

  @override
  void didUpdateWidget(covariant PosShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state) {
      oldWidget.state.removeListener(_onAppStateChanged);
      if (oldWidget.state.onRealtimeNotificationReceived == _onRealtimeEvent) {
        oldWidget.state.onRealtimeNotificationReceived = null;
      }
      widget.state.addListener(_onAppStateChanged);
      widget.state.onRealtimeNotificationReceived = _onRealtimeEvent;
    }
  }

  @override
  void dispose() {
    _idleTimer?.cancel();
    _workspaceSyncTimer?.cancel();
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_handleGlobalPointer);
    HardwareKeyboard.instance.removeHandler(_handleGlobalKey);
    widget.state.removeListener(_onAppStateChanged);
    if (widget.state.onRealtimeNotificationReceived == _onRealtimeEvent) {
      widget.state.onRealtimeNotificationReceived = null;
    }
    super.dispose();
  }

  void _onAppStateChanged() {
    if (!mounted) return;
    if (widget.state.currentUserId != _lastActiveUserId ||
        widget.state.currentRole != _lastActiveRole) {
      _lastActiveUserId = widget.state.currentUserId;
      _lastActiveRole = widget.state.currentRole;
      _snapshot = BarClassic.offlineFallback();
      _stationPrintInitialized = false;
      _observedQueuedTickets.clear();
      _selectedIndex = _resolveDefaultTabIndex();
      _resetIdleTimer();
      _loadWorkspace(silent: true);
      MandatoryCredentialDialogs.checkAndPrompt(context, widget.state, pinOnly: true);
    }
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    } else {
      setState(() {});
    }
  }

  void _onRealtimeEvent(AppNotification item) {
    if (!mounted) return;
    _loadWorkspace();
    _notify('${item.title}${item.message.isNotEmpty ? ': ${item.message}' : ''}');
  }

  Future<void> _loadWorkspace({bool silent = false}) async {
    if (_isSyncingWorkspace) return;
    _isSyncingWorkspace = true;
    if (!silent && mounted) setState(() => _loading = true);
    try {
      final user = widget.state.currentUserId;
      final unitId = widget.state.selectedBusinessUnitId;
      final wsJson = await ApiService.fetchBarWorkspace(businessUnitId: unitId);
      if (!mounted) return;
      if (user != widget.state.currentUserId || unitId != widget.state.selectedBusinessUnitId) return;
      setState(() {
        if (wsJson != null) {
          _snapshot = BarWorkspaceSnapshot.fromJson(wsJson);
          _isOfflineFallback = false;
        } else {
          _isOfflineFallback = true;
        }
        _loading = false;
      });
      if (wsJson != null) unawaited(_printStationTickets(_snapshot));
      final unit = wsJson?['businessUnitId']?.toString();
      if (wsJson != null && unit != null) {
        unawaited(BarOfflineTill.instance.refreshCatalogs(unit, wsJson).catchError((Object _) {}));
      }
    } finally {
      _isSyncingWorkspace = false;
    }
  }

  void _notify(String message, {bool isError = false}) {
    if (!mounted) return;
    if (isError) {
      AppToast.error(context, message);
    } else {
      AppToast.success(context, message);
    }
  }

  Future<void> _switchCashier() async {
    final switched = await WorkstationTerminalDialog.show(
      context: context,
      state: widget.state,
      terminalCode: 'POS-BAR',
    );
    if (switched == true && mounted) {
      await _loadWorkspace();
    }
  }

  final _desk = GlobalKey<CounterDeskState>();
  void _showPrinterStatus() {
    final venue = _snapshot.businessUnitId ?? widget.state.posBusinessUnitId ??
        widget.state.selectedBusinessUnitId ?? widget.state.currentPersona.businessUnitId;
    if (widget.state.currentRole == UserRole.barOperationsManager ||
        widget.state.currentRole == UserRole.barSupervisor || widget.state.currentPersona.isGroupOwner) {
      TerminalPrinterSetup.show(context, venue ?? '', _snapshot, widget.state.isSwahili);
      return;
    }
    final sw = widget.state.isSwahili;
    final hw = WorkstationHardwareStore.instance.config.value;
    final printer = hw.receiptPrinterName.isNotEmpty
        ? '${hw.receiptPrinterName} (${hw.receiptPaperWidthMm}mm)'
        : (sw ? 'Hakuna printa' : 'No printer');
    AppToast.info(
      context,
      printer,
      title: sw ? 'Printa' : 'Printer',
    );
  }

  Future<void> _triggerDirectForceUpdate() async {
    final sw = widget.state.isSwahili;
    final status = await platformForceUpdateDesktopPos();
    if (!mounted) return;
    if (status == 'LAUNCHED') {
      AppToast.success(
        context,
        sw ? 'Inaanzisha sasisho la POS... Programu itafunguka upya.' : 'Updating POS... App will restart automatically.',
      );
      return;
    }
    if (status == 'RESET_ONLY') {
      AppToast.info(
        context,
        sw ? 'Funga na ufungue tena Magique Bar POS kupata sasisho.' : 'Close and reopen Magique Bar POS to pull the latest update.',
      );
      return;
    }
    PosTerminalSettingsDialog.show(context, widget.state);
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.state.isSwahili;
    final s = AppStrings.of(widget.state.currentLanguage);
    final persona = widget.state.currentPersona;
    final isWide = MediaQuery.sizeOf(context).width >= 768;

    final role = widget.state.currentRole;
    final dept = persona.department.toLowerCase();
    final isBartender = role == UserRole.frontBarBartender;
    final isCashier = role == UserRole.barCashier ||
        (role == UserRole.waiterFloorStaff && (dept.contains('cashier') || dept.contains('keshia')));
    final isKitchen = role == UserRole.kitchenChef ||
        dept.contains('kitchen') ||
        dept.contains('jikoni') ||
        dept.contains('cook');
    final isManagerOrSupervisor = _canManageShift;

    final canAccessOrder = isManagerOrSupervisor ||
        isBartender ||
        (role == UserRole.waiterFloorStaff && !isCashier && !isKitchen);
    final canAccessCashier = !isManagerOrSupervisor && isCashier;
    final canAccessQueue = !isManagerOrSupervisor && (isBartender || isKitchen);
    final canAccessStock = !isManagerOrSupervisor && isBartender;

    final queuedCount = _snapshot.stationTickets.where((t) => t.status == 'Queued').length;
    final incomingRestockCount = _snapshot.restockTransfers.where((r) => r.status == 'Dispatched').length;
    final unpaidBillsCount = _snapshot.activeOrders
        .where((o) => o.status != 'Voided' && o.paymentStatus != 'Paid')
        .length;

    final tabs = <_PosNavTab>[
      if (canAccessOrder)
        _PosNavTab(
          id: 'order',
          label: s.barOrderTab,
          icon: Icons.point_of_sale_rounded,
        ),
      if (canAccessCashier)
        _PosNavTab(
          id: 'cashier',
          label: s.barCashierTab,
          icon: Icons.payments_outlined,
          badgeCount: unpaidBillsCount,
        ),
      if (canAccessQueue)
        _PosNavTab(
          id: 'queue',
          label: sw ? 'Jikoni' : 'Queue',
          icon: isKitchen ? Icons.soup_kitchen_outlined : Icons.local_bar_outlined,
          badgeCount: queuedCount + (isBartender ? incomingRestockCount : 0),
        ),
      if (canAccessStock)
        _PosNavTab(
          id: 'stock',
          label: sw ? 'Stoo' : 'Stock',
          icon: Icons.inventory_2_outlined,
          badgeCount: incomingRestockCount,
        ),
      if (_canManageShift)
        _PosNavTab(
          id: 'shift',
          label: s.barShiftTab,
          icon: Icons.fact_check_outlined,
        ),
      if (widget.state.currentRole == UserRole.barOperationsManager ||
          widget.state.currentRole == UserRole.barSupervisor || widget.state.currentPersona.isGroupOwner)
        _PosNavTab(id: 'analytics', label: sw ? 'Mauzo' : 'Sales', icon: Icons.bar_chart_rounded),
    ];

    final activeIdx = _selectedIndex.clamp(0, tabs.length - 1);
    final activeTabId = tabs[activeIdx].id;
    final isDark = widget.state.isPosDarkMode;
    final palette = BarPosPalette.of(isDark);

    Widget bodyContent;
    if (_loading) {
      bodyContent = Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MagiqueKpiSkeletonStrip(cardCount: 4, darkMode: isDark),
            const SizedBox(height: 14),
            Container(
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: AppRadius.radiusLg,
                border: Border.all(color: palette.border),
              ),
              child: MagiqueTableSkeleton(rows: 6, columns: 4, darkMode: isDark),
            ),
          ],
        ),
      );
    } else {
      switch (activeTabId) {
        case 'analytics':
          bodyContent = ManagementSalesDashboard(
            venue: _snapshot.businessUnitId ?? widget.state.selectedBusinessUnitId, isSwahili: sw,
          );
          break;
        case 'order':
          bodyContent = _snapshot.zones.isNotEmpty
              ? Padding(
                  padding: const EdgeInsets.all(14),
                  child: BarFloorAndCockpitScreen(
                    snapshot: _snapshot,
                    isSwahili: sw,
                    canManageCatalog: _canManageShift,
                    canPlaceOrder: widget.state.currentRole == UserRole.waiterFloorStaff ||
                        widget.state.currentRole == UserRole.frontBarBartender,
                    canCloseOrder: _canManageShift ||
                        widget.state.currentRole == UserRole.barCashier,
                    currentUserName: widget.state.currentPersona.name,
                    showBarCounter: widget.state.currentRole != UserRole.waiterFloorStaff,
                    bartenderCounterOnly: widget.state.currentRole == UserRole.frontBarBartender,
                    onRefresh: _loadWorkspace,
                    onNotify: _notify,
                    onOrderSubmitted: () {
                      if (widget.state.posLockAfterOrder &&
                          widget.state.currentRole == UserRole.waiterFloorStaff) {
                        widget.state.lockToTerminalGrid();
                      }
                    },
                  ),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(14),
                  child: PosCountersTab(
                    snapshot: _snapshot,
                    fallbackBusinessUnitId: widget.state.selectedBusinessUnitId,
                    isSwahili: sw,
                    canVoidItems: _canVoidItems,
                    canManageCatalog: _canManageShift,
                    darkMode: isDark,
                    onRefresh: _loadWorkspace,
                    onNotify: _notify,
                    onOrderSubmitted: () {
                      if (widget.state.posLockAfterOrder &&
                          widget.state.currentRole == UserRole.waiterFloorStaff) {
                        widget.state.lockToTerminalGrid();
                      }
                    },
                  ),
                );
          break;
        case 'cashier':
          bodyContent = SingleChildScrollView(
            padding: const EdgeInsets.all(14),
            child: PosCashierView(
              snapshot: _snapshot,
              isSwahili: sw,
              canConfirmPayments: widget.state.currentRole == UserRole.barCashier ||
                  widget.state.currentRole == UserRole.barOperationsManager ||
                  widget.state.currentRole == UserRole.barSupervisor ||
                  widget.state.currentPersona.isGroupOwner,
              onRefresh: _loadWorkspace,
              onNotify: _notify,
            ),
          );
          break;
        case 'queue':
          bodyContent = SingleChildScrollView(
            padding: const EdgeInsets.all(14),
            child: PosBdsQueueView(
              snapshot: _snapshot,
              venueName: _printVenueName,
              isSwahili: sw,
              canAcceptRestockDelivery: isBartender,
              canRequestRestock: isBartender ||
                  widget.state.currentRole == UserRole.barOperationsManager ||
                  widget.state.currentRole == UserRole.barSupervisor ||
                  widget.state.currentPersona.isGroupOwner,
              canIssueTickets: isBartender || isKitchen,
              initialStationFilterMode: _queueFilterMode,
              onRefresh: _loadWorkspace,
              onNotify: _notify,
            ),
          );
          break;
        case 'stock':
          bodyContent = SingleChildScrollView(
            padding: const EdgeInsets.all(14),
            child: PosStockRestockView(
              snapshot: _snapshot,
              isSwahili: sw,
              canApproveAndMove: _canManageShift,
              darkMode: isDark,
              onRefresh: _loadWorkspace,
              onNotify: _notify,
            ),
          );
          break;
        default:
          bodyContent = SingleChildScrollView(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SegmentedButton<ShiftAuditMode>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(
                      value: ShiftAuditMode.open,
                      label: Text(s.barOpenShift),
                      icon: const Icon(Icons.lock_open_rounded, size: 16),
                    ),
                    ButtonSegment(
                      value: ShiftAuditMode.close,
                      label: Text(s.barCloseShift),
                      icon: const Icon(Icons.assignment_turned_in_outlined, size: 16),
                    ),
                  ],
                  selected: {_shiftMode},
                  onSelectionChanged: (sel) => setState(() => _shiftMode = sel.first),
                ),
                const SizedBox(height: 14),
                ShiftHandoverTab(
                  snapshot: _snapshot,
                  mode: _shiftMode,
                  isSwahili: sw,
                  canApproveBreakage: _canManageShift,
                  onRefresh: _loadWorkspace,
                  onNotify: _notify,
                ),
              ],
            ),
          );
      }
    }

    final showAutoLockWarning =
        widget.state.posIdleTimeoutSeconds > 0 && _idleSecondsRemaining <= 5;

    return Scaffold(
      backgroundColor: PosBrandTheme.canvas(isDark),
        appBar: AppBar(
          backgroundColor: PosBrandTheme.logoNavy,
          foregroundColor: Colors.white,
          elevation: 0,
          titleSpacing: MediaQuery.sizeOf(context).width < 500 ? 4 : 14,
          title: LayoutBuilder(builder: (context, size) {
            if (size.maxWidth < 100) {
              return FittedBox(fit: BoxFit.scaleDown, child: Text(
                showAutoLockWarning ? '${_idleSecondsRemaining}s' :
                    _isOfflineFallback ? (sw ? 'NJE' : 'OFFLINE') : 'POS',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
              ));
            }
            return Row(
            children: [
              if (MediaQuery.sizeOf(context).width >= 500) ...[
                const MagiqueLogoBadge(size: 26, showText: false, isDark: true),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'MAGIQUE POS',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, letterSpacing: 0.5),
                    ),
                    Text(
                      persona.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 10.5, color: AppColors.sidebarTextMuted),
                    ),
                  ],
                ),
              ),
              if (showAutoLockWarning) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.warningAmber.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: AppColors.warningAmber),
                  ),
                  child: Text(
                    '${_idleSecondsRemaining}s',
                    style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: Colors.amberAccent),
                  ),
                ),
              ],
              if (_isOfflineFallback) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.warningAmber.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: AppColors.warningAmber),
                  ),
                  child: Text(
                    sw ? 'NJE' : 'OFFLINE',
                    style: const TextStyle(fontSize: 8.5, fontWeight: FontWeight.w800, color: Colors.amberAccent),
                  ),
                ),
              ],
            ],
          );
          }),
        actions: [
          if (widget.state.currentRole == UserRole.barCashier ||
              widget.state.currentRole == UserRole.frontBarBartender ||
              widget.state.currentRole == UserRole.waiterFloorStaff ||
              widget.state.currentRole == UserRole.kitchenChef)
            IconButton(
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              tooltip: sw ? 'Kaunta offline' : 'Offline till',
              icon: const Icon(Icons.offline_pin_outlined, size: 19),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => BarOfflineTillScreen(sw: sw),
              )),
            ),
          if((role==UserRole.waiterFloorStaff||isBartender)&&_snapshot.businessUnitId!=null)
            StaffBills.button(context,_snapshot.businessUnitId!,sw,_loadWorkspace),
          BarDutyButton(
              snapshot: _snapshot,
              venue: _snapshot.businessUnitId ?? (widget.state.posBusinessUnitId ?? widget.state.selectedBusinessUnitId),
              sw: sw,
              refresh: _loadWorkspace,
              compact: true,
            ),
          IconButton(
            tooltip: s.refreshLabel,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            icon: const Icon(Icons.refresh_rounded, size: 19),
            onPressed: _loadWorkspace,
          ),
          IconButton(
            tooltip: sw ? 'Funga / Badili Mhudumu' : 'Lock / Switch Staff',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            icon: Icon(Icons.lock_person_rounded, size: 19, color: PosBrandTheme.logoSky),
            onPressed: widget.state.lockToTerminalGrid,
          ),
          PopupMenuButton<String>(
            tooltip: s.moreOptions,
            icon: const Icon(Icons.more_vert_rounded, size: 20),
            onSelected: (val) {
              if (val == 'theme') {
                widget.state.togglePosDarkMode();
              } else if (val == 'cashier_terminal') {
                _switchCashier();
              } else if (val == 'printer') {
                _showPrinterStatus();
              } else if (val == 'lang') {
                widget.state.setLanguage(sw ? AppLanguage.english : AppLanguage.swahili);
              } else if (val == 'quick_staff') {
                QuickStaffRegisterDialog.show(context, widget.state);
              } else if (val == 'terminal_settings') {
                PosTerminalSettingsDialog.show(context, widget.state);
              } else if (val == 'force_update') {
                _triggerDirectForceUpdate();
              } else if (val == 'table_qr') {
                PosTableQrHubDialog.show(context, snapshot: _snapshot, isSwahili: sw, isDark: isDark);
              } else if (val == 'logout') {
                widget.state.logout();
              }
            },
            itemBuilder: (ctx) => [
              PopupMenuItem(value: 'theme', child: Text(isDark
                  ? (sw ? 'Mwanga' : 'Light Mode') : (sw ? 'Usiku' : 'Dark Mode'))),
              if (canAccessCashier)
                PopupMenuItem(
                  value: 'cashier_terminal',
                  child: Row(
                    children: [
                      const Icon(Icons.dialpad_rounded, size: 18, color: AppColors.textPrimary),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(s.loginTerminalBtn, overflow: TextOverflow.ellipsis),
                      ),
                    ],
                  ),
                ),
              PopupMenuItem(
                value: 'force_update',
                child: Row(
                  children: [
                    const Icon(Icons.system_update_alt_rounded, size: 18, color: AppColors.primaryBlue),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(sw ? 'Sasisha POS Sasa' : 'Force Update POS', overflow: TextOverflow.ellipsis),
                    ),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'table_qr',
                child: Row(
                  children: [
                    const Icon(Icons.qr_code_2_rounded, size: 18, color: AppColors.textPrimary),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(sw ? 'QR za Meza (Wateja)' : 'Customer Table QRs', overflow: TextOverflow.ellipsis),
                    ),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'printer',
                child: Row(
                  children: [
                    const Icon(Icons.print_outlined, size: 18, color: AppColors.textPrimary),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(sw ? 'Mipangilio ya Printa' : 'Printer Setup', overflow: TextOverflow.ellipsis),
                    ),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'lang',
                child: Row(
                  children: [
                    const Icon(Icons.translate_rounded, size: 18, color: AppColors.textPrimary),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(sw ? s.english : s.swahili, overflow: TextOverflow.ellipsis),
                    ),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'logout',
                child: Row(
                  children: [
                    const Icon(Icons.logout_rounded, size: 18, color: AppColors.dangerRed),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        s.signOutTooltip,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: AppColors.dangerRed),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!(_isOfflineFallback && _offlineTillAvailable) && (isBartender || isKitchen) && _snapshot.businessUnitId!=null && _snapshot.stations.isNotEmpty)
            CounterDesk(key:_desk,snapshot:_snapshot,sw:sw,refresh:()=>_loadWorkspace(silent:true)),
          AppUpdateBanner(
            appId: 'magique-pos',
            isSwahili: sw,
            darkMode: isDark,
          ),
          Expanded(
            child: _isOfflineFallback && _offlineTillAvailable
                ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(
                    mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.cloud_off_outlined, size: 40),
                      Text(sw ? 'Mtandao haupatikani' : 'Connection unavailable',
                        style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 12),
                      FilledButton.icon(onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) => BarOfflineTillScreen(sw: sw))),
                        icon: const Icon(Icons.offline_pin_outlined),
                        label: Text(sw ? 'Fungua kaunta offline' : 'Open offline till')),
                      TextButton(onPressed: _loadWorkspace, child: Text(sw ? 'Jaribu tena' : 'Retry')),
                    ])))
                : isWide && tabs.length > 1
                ? Row(
                    children: [
                      NavigationRail(
                        backgroundColor: PosBrandTheme.surface(isDark),
                        selectedIndex: activeIdx,
                        onDestinationSelected: (i) => setState(() {
                          _selectedIndex = i;
                          _resetIdleTimer();
                        }),
                        labelType: NavigationRailLabelType.all,
                        destinations: [
                          for (final tab in tabs)
                            NavigationRailDestination(
                              icon: _badgedIcon(tab.icon, tab.badgeCount),
                              label: Text(tab.label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                            ),
                        ],
                      ),
                      VerticalDivider(width: 1, color: PosBrandTheme.border(isDark)),
                      Expanded(child: bodyContent),
                    ],
                  )
                : bodyContent,
          ),
        ],
      ),
      bottomNavigationBar: ((_isOfflineFallback && _offlineTillAvailable) || isWide || tabs.length <= 1)
          ? null
          : NavigationBar(
              selectedIndex: activeIdx,
              onDestinationSelected: (i) => setState(() => _selectedIndex = i),
              destinations: [
                for (final tab in tabs)
                  NavigationDestination(
                    icon: _badgedIcon(tab.icon, tab.badgeCount),
                    label: tab.label,
                  ),
              ],
            ),
    );
  }

  Widget _badgedIcon(IconData icon, int count) {
    if (count <= 0) return Icon(icon);
    return Badge(
      label: Text('$count'),
      child: Icon(icon),
    );
  }
}

class _PosNavTab {
  final String id;
  final String label;
  final IconData icon;
  final int badgeCount;

  const _PosNavTab({
    required this.id,
    required this.label,
    required this.icon,
    this.badgeCount = 0,
  });
}
