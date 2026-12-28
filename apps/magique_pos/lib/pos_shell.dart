import 'package:magique_bar_ui/widgets/measured_stock_control.dart';
import 'package:magique_bar_ui/widgets/stock_emergency_control.dart';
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
import 'widgets/pos_window_controls.dart';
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
  int _selectedIndex = 0;
  bool _loading = true;
  bool _isOfflineFallback = false;
  String? _connectionIssue;
  Map<String, dynamic>? _serverSyncStatus;
  BarWorkspaceSnapshot _snapshot = BarClassic.offlineFallback();
  ShiftAuditMode _shiftMode = ShiftAuditMode.open;
  Timer? _idleTimer;
  bool _downloadingConfiguration = false;
  Timer? _workspaceSyncTimer;
  bool _isSyncingWorkspace = false;
  String? _cachedWorkspaceOwner;
  int _idleSecondsRemaining = 60;
  String? _lastActiveUserId;
  UserRole? _lastActiveRole;

  bool get _isOwnerWatcher =>
      widget.state.currentRole == UserRole.managingDirector ||
      widget.state.currentRole == UserRole.executiveOwner;

  bool get _canManageShift => false;

  bool get _canAccessDeviceTools {
    final role = widget.state.currentRole;
    return _canManageBarOperations ||
        role == UserRole.mainStoreManager ||
        role == UserRole.barCashier;
  }

  bool get _canQuickRegisterStaff =>
      widget.state.currentRole == UserRole.barOperationsManager ||
      widget.state.currentRole == UserRole.barSupervisor ||
      widget.state.currentRole == UserRole.groupBarManager ||
      widget.state.currentRole == UserRole.directorOfOperations ||
      widget.state.currentRole == UserRole.systemAdministrator;

  bool get _canManageBarOperations {
    final role = widget.state.currentRole;
    return role == UserRole.barOperationsManager ||
        role == UserRole.barSupervisor ||
        role == UserRole.groupBarManager ||
        role == UserRole.directorOfOperations ||
        role == UserRole.systemAdministrator;
  }

  bool get _canVoidItems {
    final role = widget.state.currentRole;
    return role == UserRole.barOperationsManager ||
        role == UserRole.barSupervisor ||
        role == UserRole.groupBarManager ||
        role == UserRole.directorOfOperations ||
        role == UserRole.systemAdministrator;
  }

  int _resolveDefaultTabIndex() {
    if (_isOwnerWatcher) return 0;
    if (widget.state.currentRole == UserRole.mainStoreManager) return 0;
    if (widget.state.currentRole == UserRole.barOperationsManager ||
        widget.state.currentRole == UserRole.barSupervisor ||
        widget.state.currentRole == UserRole.groupBarManager ||
        widget.state.currentRole == UserRole.directorOfOperations ||
        widget.state.currentRole == UserRole.systemAdministrator) {
      return 0; // Dashboard (Biashara)
    }
    final dept = widget.state.currentPersona.department.toLowerCase();
    if (widget.state.currentRole == UserRole.barCashier ||
        dept.contains('cashier') ||
        dept.contains('keshia')) {
      return 0; // Cashier is the first tab
    }
    if (widget.state.currentRole == UserRole.frontBarBartender) {
      return 0;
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
    BarOfflineTill.instance
      ..floorCode = widget.state.posTerminalProvisioned ? widget.state.posTerminalCode : null
      ..waiterName = widget.state.currentRole == UserRole.waiterFloorStaff ? widget.state.currentPersona.name : null
      ..floorUnit = widget.state.posBusinessUnitId;
    final cachedUnit = widget.state.posBusinessUnitId;
    final instant = cachedUnit == null ? null : BarOfflineTill.instance.instantWorkspace(cachedUnit);
    if (instant != null) {
      _snapshot = BarWorkspaceSnapshot.fromJson(instant);
      _loading = false;
      _cachedWorkspaceOwner = widget.state.currentUserId;
    }
    _selectedIndex = _resolveDefaultTabIndex();
    _lastActiveUserId = widget.state.currentUserId;
    _lastActiveRole = widget.state.currentRole;
    widget.state.addListener(_onAppStateChanged);
    widget.state.onRealtimeNotificationReceived = _onRealtimeEvent;
    widget.state.onRealtimeConnectionChanged = _onRealtimeConnectionChanged;
    _resetIdleTimer();
    _startIdleCountdown();
    GestureBinding.instance.pointerRouter.addGlobalRoute(_handleGlobalPointer);
    HardwareKeyboard.instance.addHandler(_handleGlobalKey);
    _loadWorkspace();
    _workspaceSyncTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted && widget.state.isLoggedIn &&
          widget.state.currentRole != UserRole.frontBarBartender) {
        unawaited(BarOfflineTill.instance.syncAutomatically());
        _loadWorkspace(silent: true);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        MandatoryCredentialDialogs.checkAndPrompt(context, widget.state, pinOnly: true);
      }
    });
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

  bool get _isManagerRole => const {
        UserRole.barOperationsManager,
        UserRole.mainStoreManager,
        UserRole.barSupervisor,
        UserRole.managingDirector,
        UserRole.systemAdministrator,
      }.contains(widget.state.currentRole);

  int get _timeout {
    if (_isManagerRole) return 0;
    return widget.state.posLockAfterOrder &&
            widget.state.currentRole == UserRole.waiterFloorStaff
        ? 15
        : widget.state.posIdleTimeoutSeconds;
  }
  void _resetIdleTimer() {
    final configured = _timeout;
    _idleSecondsRemaining = configured;
  }

  void _startIdleCountdown() {
    _idleTimer?.cancel();
    _idleTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_downloadingConfiguration || widget.state.posHasBackgroundOperation) {
        _resetIdleTimer();
        return;
      }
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
      widget.state.onRealtimeConnectionChanged = _onRealtimeConnectionChanged;
    }
  }

  @override
  void dispose() {
    BarOfflineTill.instance.forgetPendingLogin(_lastActiveUserId);
    _idleTimer?.cancel();
    _workspaceSyncTimer?.cancel();
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_handleGlobalPointer);
    HardwareKeyboard.instance.removeHandler(_handleGlobalKey);
    widget.state.removeListener(_onAppStateChanged);
    if (widget.state.onRealtimeNotificationReceived == _onRealtimeEvent) {
      widget.state.onRealtimeNotificationReceived = null;
    }
    if (widget.state.onRealtimeConnectionChanged == _onRealtimeConnectionChanged) {
      widget.state.onRealtimeConnectionChanged = null;
    }
    super.dispose();
  }

  void _onAppStateChanged() {
    if (!mounted) return;
    if (widget.state.currentUserId != _lastActiveUserId ||
        widget.state.currentRole != _lastActiveRole) {
      _lastActiveUserId = widget.state.currentUserId;
      _lastActiveRole = widget.state.currentRole;
      final till = BarOfflineTill.instance;
      till.waiterName = widget.state.currentRole == UserRole.waiterFloorStaff ? widget.state.currentPersona.name : null;
      till.floorCode = widget.state.posTerminalProvisioned ? widget.state.posTerminalCode : null;
      till.floorUnit = widget.state.posBusinessUnitId;
      final unit = widget.state.posBusinessUnitId;
      final cached = unit == null ? null : till.instantWorkspace(unit);
      _snapshot = cached == null ? BarClassic.offlineFallback() : BarWorkspaceSnapshot.fromJson(cached);
      _cachedWorkspaceOwner = cached == null ? null : widget.state.currentUserId;
      _loading = false;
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

  void _onRealtimeConnectionChanged(bool connected) {
    if (!mounted || !connected || widget.state.currentRole == UserRole.frontBarBartender) return;
    unawaited(_loadWorkspace(silent: true));
    if (!ApiService.isOfficeLanMode) {
      unawaited(BarOfflineTill.instance.refreshPrepared());
    }
    unawaited(_refreshServerSyncStatus());
  }

  Future<void> _refreshServerSyncStatus() async {
    if (!ApiService.hasActiveSession) return;
    final status = await ApiService.fetchSyncStatus();
    if (mounted && status != null) {
      setState(() => _serverSyncStatus = status);
    }
  }

  void _showSyncStatusDialog(bool sw) {
    final st = _serverSyncStatus;
    final statusLabel = st?['status']?.toString() ?? (_isOfflineFallback ? 'Offline' : 'Unknown');
    final pending = (st?['pendingOutboxCount'] ?? 0).toString();
    final applied = (st?['deliveredOrAppliedCount'] ?? 0).toString();
    final failed = (st?['failedCount'] ?? 0).toString();
    final dead = (st?['deadLetteredCount'] ?? 0).toString();
    final lastSync = st?['lastSuccessfulSyncAtUtc']?.toString() ?? (sw ? 'Bado' : 'Never');
    final lastError = st?['lastError']?.toString();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(sw ? 'Hali ya Usawazishaji (Sync)' : 'Sync Status'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${sw ? 'Hali' : 'Status'}: $statusLabel'),
            Text('${sw ? 'Zinasubiri' : 'Pending'}: $pending'),
            Text('${sw ? 'Zimetumwa / Kutumika' : 'Delivered / Applied'}: $applied'),
            Text('${sw ? 'Imeshindikana' : 'Failed'}: $failed (Dead: $dead)'),
            Text('${sw ? 'Mwisho' : 'Last sync'}: $lastSync'),
            if (lastError != null && lastError.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(lastError, style: const TextStyle(color: AppColors.dangerRed, fontSize: 12)),
            ],
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(sw ? 'Funga' : 'Close')),
        ],
      ),
    );
  }

  void _onRealtimeEvent(AppNotification item) {
    if (!mounted) return;
    if (item.type == 'SYNC_USER_REVOKED') {
      final revokedUserId = item.entityId ?? item.message;
      if (revokedUserId == widget.state.currentUserId) {
        _notify(widget.state.isSwahili
            ? 'Ruhusa zako zimebadilishwa. Ingia tena.'
            : 'Your access was revoked. Please sign in again.', isError: true);
        widget.state.lockToTerminalGrid();
        return;
      }
      if (!ApiService.isOfficeLanMode) {
        unawaited(BarOfflineTill.instance.refreshPrepared());
      }
      return;
    }
    if (item.type == 'SYNC_DATA_UPDATED') {
      unawaited(_loadWorkspace(silent: true));
      if (!ApiService.isOfficeLanMode) {
        unawaited(BarOfflineTill.instance.refreshPrepared());
      }
      unawaited(_refreshServerSyncStatus());
      return;
    }
    _loadWorkspace();
    _notify('${item.title}${item.message.isNotEmpty ? ': ${item.message}' : ''}');
  }

  Future<void> _loadWorkspace({bool silent = false}) async {
    if (widget.state.currentRole == UserRole.frontBarBartender) {
      if (mounted && _loading) setState(() => _loading = false);
      return;
    }
    if (_isSyncingWorkspace) return;
    final till = BarOfflineTill.instance;
    final unit = widget.state.posBusinessUnitId ?? widget.state.selectedBusinessUnitId ??
        widget.state.currentPersona.businessUnitId;
    till.floorCode = widget.state.posTerminalProvisioned ? widget.state.posTerminalCode : null;
    till.floorUnit = widget.state.posBusinessUnitId;
    till.currentUser = widget.state.currentUserId;
    till.localUnit = unit;
    if (_loading && unit != null && _cachedWorkspaceOwner != widget.state.currentUserId) {
      final owner = widget.state.currentUserId;
      final cached = await till.cachedWorkspace(unit);
      if (!mounted || owner != widget.state.currentUserId) return;
      if (cached != null && owner != null) {
        setState(() {
          _snapshot = BarWorkspaceSnapshot.fromJson(cached);
          _cachedWorkspaceOwner = owner;
          _loading = false;
        });
        silent = true;
      }
    }
    Future<void> useCache() async {
      if (!mounted) return;
      setState(() {
        till.localMode = true;
        _isOfflineFallback = true;
        _loading = false;
      });
      Map<String, dynamic>? cached;
      if (unit != null) {
        try { cached = await till.cachedWorkspace(unit); } catch (_) {}
      }
      if (!mounted || !till.localMode || till.currentUser != widget.state.currentUserId) return;
      setState(() {
        if (cached != null) _snapshot = BarWorkspaceSnapshot.fromJson(cached);
      });
    }
    if (!ApiService.hasActiveSession) {
      unawaited(till.restoreOnlineSession(widget.state.posTerminalCode, unit).then((_) {
        if (mounted && till.rejectedOnlineUser == widget.state.currentUserId &&
            till.rejectedOnlineUser != null) {
          till.rejectedOnlineUser = null;
          widget.state.lockToTerminalGrid();
        }
      }));
      await useCache();
      return;
    }
    _isSyncingWorkspace = true;
    if (!silent && mounted && _cachedWorkspaceOwner != widget.state.currentUserId) {
      setState(() => _loading = true);
    }
    try {
      if (till.localMode) {
        final hasPendingEntries = (await till.entries()).any((e) => !e.acknowledged);
        if (hasPendingEntries) {
          try {
            await till.syncAutomatically();
            if ((await till.entries()).any((e) => !e.acknowledged)) {
              await useCache();
              return;
            }
          } catch (_) {
            await useCache();
            return;
          }
        }
      }
      if (!widget.state.posTerminalProvisioned && unit != null) {
        final registration = await ApiService.registerPosTerminal(businessUnitId: unit);
        final terminal = registration['data'];
        if (registration['success'] == true && terminal is Map && terminal['terminalCode'] is String) {
          await widget.state.provisionPosTerminal(terminalCode: terminal['terminalCode'] as String, businessUnitId: unit);
          till.floorCode = widget.state.posTerminalCode;
          till.floorUnit = unit;
        }
      }
      final user = widget.state.currentUserId;
      final unitId = unit;
      final wsJson = await ApiService.fetchBarWorkspace(businessUnitId: unitId);
      if (!mounted) return;
      if (user != widget.state.currentUserId) return;
      if (wsJson == null) {
        final failure = ApiService.barWorkspaceFailure(businessUnitId: unitId);
        if (failure != 'unreachable' && _cachedWorkspaceOwner == user && user != null) {
          setState(() { _loading = false; _isOfflineFallback = false; _connectionIssue = failure; });
          return;
        }
        await useCache();
        return;
      }
      final assigned = unitId == null ? wsJson : await till.acceptFloor(unitId, wsJson);
      if (!mounted || user != widget.state.currentUserId) return;
      setState(() {
        _snapshot = BarWorkspaceSnapshot.fromJson(assigned);
        _cachedWorkspaceOwner = user;
        _isOfflineFallback = false;
        _connectionIssue = null;
        till.localMode = false;
        _loading = false;
      });
      unawaited(_refreshServerSyncStatus());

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

  Future<void> _downloadStaffConfiguration() async {
    if (_downloadingConfiguration) return;
    final sw = widget.state.isSwahili;
    final pin = await BarClassic.promptPin(context, title: sw ? 'Andaa POS kwa offline' : 'Prepare POS for offline', isSwahili: sw);
    if (!mounted || pin == null) return;
    final progress = ValueNotifier<double>(0);
    widget.state.beginPosBackgroundOperation();
    setState(() => _downloadingConfiguration = true);
    final dialog = showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => PopScope(
        canPop: false,
        child: AlertDialog(
          title: Text(sw ? 'Inapakua Configuration' : 'Downloading Configuration'),
          content: ValueListenableBuilder<double>(
            valueListenable: progress,
            builder: (context, value, _) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(value < 0.65
                  ? (sw ? 'Inapakua staff…' : 'Downloading staff…')
                  : (sw ? 'Inahifadhi kwenye kifaa…' : 'Saving on this device…')),
                const SizedBox(height: 12),
                LinearProgressIndicator(value: value),
                const SizedBox(height: 6),
                Text('${(value * 100).round()}%', textAlign: TextAlign.end),
              ],
            ),
          ),
        ),
      ),
    );
    try {
      final count = await widget.state.downloadPosStaffConfiguration(
        managerPin: pin,
        onProgress: (value) => progress.value = value,
      );
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();
      await dialog;
      if (!mounted) return;
      if (count == null) {
        AppToast.error(context, sw
          ? 'Imeshindwa kupakua staff. Kagua mtandao na ruhusa za akaunti.'
          : 'Staff download failed. Check connection and account permissions.');
      } else {
        AppToast.success(context, sw
          ? 'POS imehifadhi wafanyakazi, bidhaa na meza kwa offline ($count).'
          : 'Staff, products and tables saved for offline use ($count).');
      }
    } catch (_) {
      if (mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }
      if (mounted) {
        AppToast.error(context, sw ? 'Imeshindwa kuhifadhi configuration.' : 'Could not save configuration.');
      }
    } finally {
      if (mounted) setState(() {
        _downloadingConfiguration = false;
        _resetIdleTimer();
      });
      widget.state.endPosBackgroundOperation();
      progress.dispose();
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
    if (_canAccessDeviceTools || widget.state.currentRole == UserRole.frontBarBartender) {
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
    widget.state.beginPosBackgroundOperation();
    try {
      await _runDirectForceUpdate();
    } finally {
      widget.state.endPosBackgroundOperation();
      if (mounted) _resetIdleTimer();
    }
  }

  Future<void> _runDirectForceUpdate() async {
    final sw = widget.state.isSwahili;
    final status = await platformForceUpdateDesktopPos(
      serverBaseUrl: ApiService.baseUrl,
      currentVersion: AppVersion.version,
    );
    if (!mounted) return;
    if (status == 'LAUNCHED') {
      AppToast.success(
        context,
        sw ? 'Sasisho limethibitishwa (SHA-256)... Programu inajisasisha na itafunguka upya.' : 'Update verified (SHA-256)... App will restart automatically.',
      );
      return;
    }
    if (status == 'UP_TO_DATE') {
      AppToast.info(
        context,
        sw ? 'POS tayari ina toleo jipya zaidi (v${AppVersion.version}).' : 'POS is already up to date (v${AppVersion.version}).',
      );
      return;
    }
    if (status == 'NO_UPDATE_ON_SERVER') {
      AppToast.info(
        context,
        sw ? 'Hakuna sasisho jipya lililowekwa kwenye server ya ofisini kwa sasa.' : 'No newer POS update is staged on the office server yet.',
      );
      return;
    }
    if (status != null && status.startsWith('ERROR:')) {
      AppToast.error(
        context,
        sw ? 'Sasisho limeshindikana: ${status.substring(6)}' : 'Update failed: ${status.substring(6)}',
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
    final isOwnerWatcher = _isOwnerWatcher;
    final isBartender = role == UserRole.frontBarBartender;
    final isCashier = role == UserRole.barCashier ||
        (role == UserRole.waiterFloorStaff && (dept.contains('cashier') || dept.contains('keshia')));
    final isKitchen = role == UserRole.kitchenChef ||
        dept.contains('kitchen') ||
        dept.contains('jikoni') ||
        dept.contains('cook');
    final isManagerOrSupervisor = _canManageBarOperations;

    final canAccessOrder = !isOwnerWatcher &&
        !isManagerOrSupervisor &&
        role == UserRole.waiterFloorStaff && !isCashier && !isKitchen;
    final canAccessCashier = !isOwnerWatcher && !isManagerOrSupervisor && isCashier;
    final canAccessQueue = !isOwnerWatcher && !isManagerOrSupervisor && isKitchen;
    final canAccessStock = !isOwnerWatcher &&
        (role == UserRole.mainStoreManager || isManagerOrSupervisor);

    final queuedCount = _snapshot.stationTickets.where((t) => t.status == 'Queued').length;
    final incomingRestockCount = _snapshot.restockTransfers.where((r) => r.status == 'Dispatched').length;
    final unpaidBillsCount = _snapshot.activeOrders
        .where((o) => o.status != 'Voided' && o.paymentStatus != 'Paid')
        .length;

    final pendingGrnCount = _snapshot.grnReceipts.where((g) => g.status == 'Pending').length;
    final pendingBreakageCount = _snapshot.breakages.where((b) => b.status == 'Pending').length;
    final managerApprovalCount = pendingGrnCount + pendingBreakageCount + incomingRestockCount;

    final tabs = <_PosNavTab>[
      if (isOwnerWatcher) ...[
        _PosNavTab(
          id: 'owner',
          label: sw ? 'Mmiliki' : 'Owner',
          icon: Icons.business_center_outlined,
        ),
        _PosNavTab(
          id: 'analytics',
          label: sw ? 'Muhtasari' : 'Executive Overview',
          icon: Icons.dashboard_outlined,
        ),
        _PosNavTab(
          id: 'reports',
          label: sw ? 'Ukaguzi' : 'Reports & Audit',
          icon: Icons.analytics_outlined,
        ),
      ] else if (isBartender) ...[
        _PosNavTab(
          id: 'printer-only',
          label: sw ? 'Huduma ya Printa' : 'Printer Only',
          icon: Icons.print_outlined,
        ),
      ] else if (isManagerOrSupervisor) ...[
        _PosNavTab(
          id: 'manager',
          label: sw ? 'Eneo la Meneja' : 'Manager',
          icon: Icons.admin_panel_settings_outlined,
          badgeCount: managerApprovalCount,
        ),
        _PosNavTab(
          id: 'analytics',
          label: sw ? 'Biashara' : 'Dashboard',
          icon: Icons.dashboard_outlined,
        ),
        _PosNavTab(
          id: 'reports',
          label: sw ? 'Ripoti' : 'Reports',
          icon: Icons.analytics_outlined,
        ),
        _PosNavTab(
          id: 'cashier-approvals',
          label: sw ? 'Maombi ya cashier' : 'Cashier approvals',
          icon: Icons.payments_outlined,
        ),
        _PosNavTab(
          id: 'storekeeper-approvals',
          label: sw ? 'Maombi ya stoo' : 'Store approvals',
          icon: Icons.inventory_outlined,
          badgeCount: pendingGrnCount + pendingBreakageCount,
        ),
        _PosNavTab(
          id: 'stock',
          label: sw ? 'Idhini & Stoo' : 'Approvals',
          icon: Icons.fact_check_outlined,
          badgeCount: managerApprovalCount,
        ),
      ] else ...[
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
            label: sw ? 'Zamu ya Kaunta' : 'Counter Shift',
            icon: Icons.fact_check_outlined,
          ),
      ],
    ];

    final activeIdx = _selectedIndex.clamp(0, tabs.length - 1);
    final activeTabId = tabs[activeIdx].id;
    final isDark = widget.state.isPosDarkMode;

    Widget bodyContent;
    if (_loading) {
      bodyContent = Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MagiqueChartSkeleton(height: 150, darkMode: isDark),
            const SizedBox(height: 14),
            MagiqueChartSkeleton(height: 120, bars: 5, darkMode: isDark),
          ],
        ),
      );
    } else {
      switch (activeTabId) {
        case 'owner':
          bodyContent = SingleChildScrollView(
            child: OwnerWorkspace(
              key: ValueKey('owner:${widget.state.currentUserId}:${_snapshot.businessUnitId}'),
              snapshot: _snapshot,
              fallbackBusinessUnitId: widget.state.selectedBusinessUnitId,
              isSwahili: sw,
              onRefresh: _loadWorkspace,
              onNotify: _notify,
              onPrinterSettings: () => TerminalPrinterSetup.show(
                context,
                _snapshot.businessUnitId ?? widget.state.selectedBusinessUnitId ?? '',
                _snapshot,
                sw,
              ),
              onLock: widget.state.lockToTerminalGrid,
              onSignOut: widget.state.logout,
              onLanguage: widget.state.toggleLanguage,
            ),
          );
          break;
        case 'manager':
          bodyContent = SingleChildScrollView(
            child: ManagerWorkspace(
              key: ValueKey('manager:${widget.state.currentUserId}:${_snapshot.businessUnitId}:$isOwnerWatcher'),
              snapshot: _snapshot,
              isSwahili: sw,
              readOnly: isOwnerWatcher,
              onRefresh: _loadWorkspace,
              onNotify: _notify,
              onPrinterSettings: () => TerminalPrinterSetup.show(
                context,
                _snapshot.businessUnitId ?? widget.state.selectedBusinessUnitId ?? '',
                _snapshot,
                sw,
              ),
              onLock: widget.state.lockToTerminalGrid,
              onSignOut: widget.state.logout,
              onLanguage: widget.state.toggleLanguage,
              onQuickRegisterStaff: _canQuickRegisterStaff &&
                      (_snapshot.businessUnitId ?? widget.state.selectedBusinessUnitId) != null
                  ? () => QuickStaffRegisterDialog.show(
                        context,
                        widget.state,
                        businessUnitId: (_snapshot.businessUnitId ?? widget.state.selectedBusinessUnitId)!,
                        onStaffAdded: _loadWorkspace,
                      )
                  : null,
            ),
          );
          break;
        case 'cashier-approvals':
          bodyContent = SingleChildScrollView(
            padding: const EdgeInsets.all(14),
            child: CashierWorkspace(
              key: ValueKey('cashier-approvals:${widget.state.currentUserId}:${_snapshot.businessUnitId}'),
              snapshot: _snapshot, isSwahili: sw, managerApprovalsOnly: true,
              onRefresh: _loadWorkspace, onNotify: _notify,
            ),
          );
          break;
        case 'storekeeper-approvals':
          bodyContent = SingleChildScrollView(
            padding: const EdgeInsets.all(14),
            child: StorekeeperWorkspace(
              key: ValueKey('storekeeper-approvals:${widget.state.currentUserId}:${_snapshot.businessUnitId}'),
              snapshot: _snapshot,
              isSwahili: sw,
              managerApprovalsOnly: true,
              onRefresh: _loadWorkspace,
              onNotify: _notify,
            ),
          );
          break;
        case 'analytics':
          bodyContent = ManagementSalesDashboard(
            venue: _snapshot.businessUnitId ?? widget.state.selectedBusinessUnitId, isSwahili: sw,
          );
          break;
        case 'reports':
          bodyContent = MagiqueReportsCenter(
            snapshot: _snapshot,
            isSwahili: sw,
            onNotify: _notify,
          );
          break;
        case 'printer-only':
          bodyContent = Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.print_rounded, size: 52, color: PosBrandTheme.logoSky),
                    const SizedBox(height: 16),
                    Text(
                      sw ? 'Akaunti za bartender ni kwa huduma za printa pekee.' : 'Bartender accounts are for printer functions only.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ],
                ),
              ),
            ),
          );
          break;
        case 'order':
          bodyContent = _snapshot.zones.isNotEmpty
              ? Padding(
                  padding: const EdgeInsets.all(14),
                  child: BarFloorAndCockpitScreen(
                    snapshot: _snapshot,
                    isSwahili: sw,
                    canManageCatalog: _canManageBarOperations,
                    canPlaceOrder: widget.state.currentRole == UserRole.waiterFloorStaff,
                    canCloseOrder: _canManageBarOperations ||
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
                    canManageCatalog: _canManageBarOperations,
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
                  _canManageBarOperations,
              onRefresh: _loadWorkspace,
              onNotify: _notify,
              onPrinterSettings: () => TerminalPrinterSetup.show(context, _snapshot.businessUnitId ?? widget.state.selectedBusinessUnitId ?? '', _snapshot, sw),
              onLock: widget.state.lockToTerminalGrid,
              onSignOut: widget.state.logout,
              onLanguage: widget.state.toggleLanguage,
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
              canAcceptRestockDelivery: false,
              canRequestRestock: false,
              canIssueTickets: isKitchen,
              initialStationFilterMode: 'KITCHEN',
              onRefresh: _loadWorkspace,
              onNotify: _notify,
            ),
          );
          break;
        case 'stock': {
          if (role == UserRole.mainStoreManager) {
            bodyContent = SingleChildScrollView(
              child: StorekeeperWorkspace(
                key: ValueKey('storekeeper:${widget.state.currentUserId}:${_snapshot.businessUnitId}'),
                snapshot: _snapshot,
                isSwahili: sw,
                onRefresh: _loadWorkspace,
                onNotify: _notify,
                onPrinterSettings: () => TerminalPrinterSetup.show(
                  context,
                  _snapshot.businessUnitId ?? widget.state.selectedBusinessUnitId ?? '',
                  _snapshot,
                  sw,
                ),
                onLock: widget.state.lockToTerminalGrid,
                onSignOut: widget.state.logout,
                onLanguage: widget.state.toggleLanguage,
              ),
            );
            break;
          }
          final stockView = PosStockRestockView(
            snapshot: _snapshot,
            isSwahili: sw,
            canApproveAndMove: _canManageBarOperations,
            storeManager: role == UserRole.mainStoreManager || isManagerOrSupervisor,
            darkMode: isDark,
            onRefresh: _loadWorkspace,
            onNotify: _notify,
          );
          bodyContent = (role == UserRole.mainStoreManager || isManagerOrSupervisor)
              ? stockView
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(14),
                  child: stockView,
                );
          break;
        }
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
                  canApproveBreakage: _canManageBarOperations,
                  onRefresh: _loadWorkspace,
                  onNotify: _notify,
                ),
              ],
            ),
          );
      }
    }

    final showAutoLockWarning =
        _timeout > 0 && _idleSecondsRemaining <= 5;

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
                    _isOfflineFallback ? (sw ? 'IMEHIFADHIWA KIFAA' : 'LOCAL MODE') :
                    _connectionIssue == 'session' ? (sw ? 'INGIA TENA' : 'SESSION EXPIRED') :
                    _connectionIssue == 'permission' ? (sw ? 'RUHUSA IMEKATALIWA' : 'ACCESS DENIED') :
                    _connectionIssue != null ? (sw ? 'SERVER HAIJAJIBU' : 'SERVER DELAYED') : 'POS',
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
                      '${persona.name} • ${persona.title}',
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
              ValueListenableBuilder<String>(
                valueListenable: BarOfflineTill.instance.syncStatus,
                builder: (context, status, _) => status == 'pending' || status == 'review'
                  ? Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: Text(
                      status == 'review' ? (sw ? 'Inahitaji ukaguzi' : 'Needs review') :
                        (sw ? 'Imehifadhiwa · inasubiri kutumwa' : 'Saved · pending sync'),
                      style: const TextStyle(fontSize: 11, color: Colors.amber)))
                  : const SizedBox.shrink(),
              ),
              if (_serverSyncStatus != null && _serverSyncStatus!['enabled'] == true) ...[
                const SizedBox(width: 6),
                Builder(builder: (context) {
                  final st = _serverSyncStatus!['status']?.toString() ?? 'Idle';
                  final pending = (_serverSyncStatus!['pendingOutboxCount'] as num?)?.toInt() ?? 0;
                  final failed = ((_serverSyncStatus!['failedCount'] as num?)?.toInt() ?? 0) +
                      ((_serverSyncStatus!['deadLetteredCount'] as num?)?.toInt() ?? 0);
                  final color = failed > 0
                      ? AppColors.dangerRed
                      : (st == 'Healthy' ? AppColors.successGreen : AppColors.warningAmber);
                  final label = failed > 0
                      ? 'SYNC !$failed'
                      : (pending > 0 ? 'SYNC $pending' : 'SYNC OK');
                  return InkWell(
                    onTap: () => _showSyncStatusDialog(sw),
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: color),
                      ),
                      child: Text(label, style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.w800, color: color)),
                    ),
                  );
                }),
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
          if (widget.state.hasMultipleRoles && !_isOwnerWatcher)
            PopupMenuButton<String>(
              tooltip: sw ? 'Badili Nafasi (Role)' : 'Switch Role',
              onSelected: (selectedRole) {
                widget.state.switchActiveRole(selectedRole);
                setState(() => _selectedIndex = _resolveDefaultTabIndex());
                _loadWorkspace();
              },
              itemBuilder: (_) => [
                for (final r in widget.state.assignedRoles)
                  PopupMenuItem<String>(
                    value: r,
                    child: Row(
                      children: [
                        Icon(
                          r.toLowerCase() == widget.state.currentRole.name.toLowerCase()
                              ? Icons.check_circle_rounded
                              : Icons.swap_horiz_rounded,
                          size: 16,
                          color: r.toLowerCase() == widget.state.currentRole.name.toLowerCase()
                              ? AppColors.successGreen
                              : AppColors.primaryBlue,
                        ),
                        const SizedBox(width: 8),
                        Text(AppState.formatRoleLabel(r)),
                      ],
                    ),
                  ),
              ],
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.swap_horiz_rounded, size: 15, color: Colors.white),
                    const SizedBox(width: 4),
                    Text(
                      sw ? 'Badili Role' : 'Switch Role',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          if (!_canManageBarOperations && (isCashier || role == UserRole.mainStoreManager))
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => MagiqueReportsCenter.showModal(
                  context,
                  snapshot: _snapshot,
                  isSwahili: sw,
                  allowedTabs: role == UserRole.mainStoreManager ? const [1, 2, 3] : const [0, 4],
                ),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.analytics_outlined, size: 15, color: Colors.white),
                      const SizedBox(width: 4),
                      Text(
                        sw ? 'Ripoti' : 'Reports',
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (_canManageBarOperations && _snapshot.businessUnitId != null)
            IconButton(tooltip: sw ? 'Saini Bili' : 'Sign Bill', icon: const Icon(Icons.draw_outlined),
              onPressed: () => StaffBills.manageSigned(context, _snapshot.businessUnitId!, sw, _loadWorkspace)),
          if (role == UserRole.waiterFloorStaff && _snapshot.businessUnitId != null)
            StaffBills.button(context, _snapshot.businessUnitId!, sw, _loadWorkspace, snapshot: _snapshot),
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
          PosMinimizeButton(isSwahili: sw, iconColor: Colors.white),
          PopupMenuButton<String>(
            tooltip: s.moreOptions,
            icon: const Icon(Icons.more_vert_rounded, size: 20),
            onSelected: (val) {
              if (val == 'download_staff_config') {
                _downloadStaffConfiguration();
              } else if (val == 'theme') {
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
              if (_canAccessDeviceTools)
                PopupMenuItem(
                  value: 'download_staff_config',
                  child: Text(sw ? 'Pakua POS kwa Offline' : 'Download POS for Offline'),
                ),
              if (_canQuickRegisterStaff)
                PopupMenuItem(
                  value: 'quick_staff',
                  child: Row(children: [
                    const Icon(Icons.person_add_alt_1_rounded, size: 18),
                    const SizedBox(width: 10),
                    Flexible(child: Text(sw ? 'Sajili Mhudumu Haraka' : 'Quick Add Staff')),
                  ]),
                ),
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
              if (!_isOwnerWatcher && !isBartender)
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
              if (_canAccessDeviceTools)
                PopupMenuItem(
                  value: 'terminal_settings',
                  child: Row(children: [
                    const Icon(Icons.settings_outlined, size: 18),
                    const SizedBox(width: 10),
                    Text(sw ? 'Mipangilio ya POS' : 'POS Settings'),
                  ]),
                ),
              if (!_isOwnerWatcher && !isBartender)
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
              if (!_isOwnerWatcher)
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
          if (isKitchen && _snapshot.businessUnitId!=null && _snapshot.stations.isNotEmpty)
            CounterDesk(key:_desk,snapshot:_snapshot,sw:sw,refresh:()=>_loadWorkspace(silent:true)),
          if (_canManageBarOperations && role != UserRole.mainStoreManager)
            MeasuredStockControl(snapshot: _snapshot, sw: sw, refresh: () => _loadWorkspace()),
          if (!_canManageBarOperations && (role == UserRole.kitchenChef || role == UserRole.barCashier))
            MeasuredStockControl(snapshot: _snapshot, sw: sw, serviceOnly: true, refresh: () => _loadWorkspace()),
          StockEmergencyControl(unit: _snapshot.businessUnitId, until: _snapshot.stockOverrideUntilUtc,
            canManage: _canManageBarOperations,
            sw: sw, offline: _isOfflineFallback || BarOfflineTill.instance.localMode,
            refresh: () => _loadWorkspace()),
          AppUpdateBanner(
            appId: 'magique-pos',
            isSwahili: sw,
            darkMode: isDark,
          ),
          Expanded(
            child: isWide && tabs.length > 1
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
      bottomNavigationBar: (isWide || tabs.length <= 1)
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
