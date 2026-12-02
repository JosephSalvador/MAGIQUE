import 'package:flutter/material.dart';
import 'package:magique_bar_ui/magique_bar_ui.dart';
import 'package:magique_core/magique_core.dart';
import 'package:magique_hardware/magique_hardware.dart';
import 'package:magique_ui/magique_ui.dart';

/// Dedicated Mobile & Tablet Hospitality POS Shell.
/// Zero back-office Portal clutter — focused exclusively on:
/// 1. POS Ordering (`PosCountersTab`)
/// 2. Cashier & Bill Settlement (`PosCashierView`)
/// 3. Bar Display System Queue (`PosBdsQueueView`)
/// 4. Shift Open / Blind Close (`ShiftHandoverTab`, for Bar Managers & Store Managers)
class PosShell extends StatefulWidget {
  final AppState state;

  const PosShell({super.key, required this.state});

  @override
  State<PosShell> createState() => _PosShellState();
}

class _PosShellState extends State<PosShell> {
  int _selectedIndex = 0;
  bool _loading = true;
  bool _nightBarMode = true;
  bool _isOfflineFallback = false;
  BarWorkspaceSnapshot _snapshot = BarClassic.offlineFallback();
  ShiftAuditMode _shiftMode = ShiftAuditMode.close;

  bool get _canManageShift {
    final role = widget.state.currentRole;
    return role == UserRole.barOperationsManager ||
        role == UserRole.mainStoreManager ||
        widget.state.currentPersona.isGroupOwner;
  }

  bool get _canVoidItems {
    final role = widget.state.currentRole;
    return role == UserRole.barOperationsManager ||
        role == UserRole.mainStoreManager ||
        widget.state.currentPersona.isGroupOwner;
  }

  @override
  void initState() {
    super.initState();
    widget.state.onRealtimeNotificationReceived = _onRealtimeEvent;
    _loadWorkspace();
  }

  @override
  void dispose() {
    if (widget.state.onRealtimeNotificationReceived == _onRealtimeEvent) {
      widget.state.onRealtimeNotificationReceived = null;
    }
    super.dispose();
  }

  void _onRealtimeEvent(AppNotification item) {
    if (!mounted) return;
    _loadWorkspace();
    _notify('${item.title}${item.message.isNotEmpty ? ': ${item.message}' : ''}');
  }

  Future<void> _loadWorkspace() async {
    if (mounted) setState(() => _loading = true);
    final wsJson = await ApiService.fetchBarWorkspace();
    if (!mounted) return;
    setState(() {
      if (wsJson != null) {
        _snapshot = BarWorkspaceSnapshot.fromJson(wsJson);
        _isOfflineFallback = false;
      } else {
        _snapshot = BarClassic.offlineFallback();
        _isOfflineFallback = true;
      }
      _loading = false;
    });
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
      terminalCode: 'POS-BAR-SHARED',
    );
    if (switched == true && mounted) {
      await _loadWorkspace();
    }
  }

  void _showPrinterStatus() {
    final sw = widget.state.isSwahili;
    final hw = WorkstationHardwareStore.instance.config.value;
    final printer = hw.receiptPrinterName.isNotEmpty
        ? '${hw.receiptPrinterName} (${hw.receiptPaperWidthMm}mm)'
        : (sw ? 'Hakuna printa iliyofungwa bado' : 'No receipt printer bound yet');
    AppToast.info(
      context,
      printer,
      title: sw ? 'Hali ya Printa ya Risiti' : 'Receipt Printer Status',
    );
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.state.isSwahili;
    final persona = widget.state.currentPersona;
    final isWide = MediaQuery.sizeOf(context).width >= 768;

    final isBartender = widget.state.currentRole == UserRole.frontBarBartender;
    final queuedBdsCount = _snapshot.stationTickets.where((t) => t.status == 'Queued').length;
    final incomingRestockCount = _snapshot.restockTransfers.where((r) => r.status == 'Dispatched').length;
    final unpaidBillsCount = _snapshot.activeOrders
        .where((o) => o.status != 'Voided' && o.paymentStatus != 'Paid')
        .length;

    final tabs = <_PosNavTab>[
      _PosNavTab(
        label: sw ? 'Agiza (POS)' : 'POS Order',
        icon: Icons.point_of_sale_rounded,
      ),
      _PosNavTab(
        label: sw ? 'Malipo' : 'Cashier',
        icon: Icons.payments_outlined,
        badgeCount: unpaidBillsCount,
      ),
      _PosNavTab(
        label: sw ? 'Kaunta (BDS)' : 'Bar Queue',
        icon: Icons.local_bar_outlined,
        badgeCount: queuedBdsCount + (isBartender ? incomingRestockCount : 0),
      ),
      if (_canManageShift)
        _PosNavTab(
          label: sw ? 'Shift' : 'Shift',
          icon: Icons.fact_check_outlined,
        ),
    ];

    final activeIdx = _selectedIndex.clamp(0, tabs.length - 1);

    final palette = BarPosPalette.of(_nightBarMode);

    Widget bodyContent;
    if (_loading) {
      bodyContent = Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MagiqueKpiSkeletonStrip(cardCount: 4, darkMode: _nightBarMode),
            const SizedBox(height: 14),
            Container(
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: AppRadius.radiusLg,
                border: Border.all(color: palette.border),
              ),
              child: MagiqueTableSkeleton(rows: 6, columns: 4, darkMode: _nightBarMode),
            ),
          ],
        ),
      );
    } else {
      switch (activeIdx) {
        case 0:
          bodyContent = SingleChildScrollView(
            padding: const EdgeInsets.all(14),
            child: PosCountersTab(
              snapshot: _snapshot,
              fallbackBusinessUnitId: widget.state.selectedBusinessUnitId,
              isSwahili: sw,
              canVoidItems: _canVoidItems,
              darkMode: _nightBarMode,
              onRefresh: _loadWorkspace,
              onNotify: _notify,
            ),
          );
          break;
        case 1:
          bodyContent = SingleChildScrollView(
            padding: const EdgeInsets.all(14),
            child: PosCashierView(
              snapshot: _snapshot,
              isSwahili: sw,
              onRefresh: _loadWorkspace,
              onNotify: _notify,
            ),
          );
          break;
        case 2:
          bodyContent = SingleChildScrollView(
            padding: const EdgeInsets.all(14),
            child: PosBdsQueueView(
              snapshot: _snapshot,
              isSwahili: sw,
              canAcceptRestockDelivery: isBartender,
              canRequestRestock: isBartender || _canManageShift,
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
                      label: Text(sw ? 'Fungua Shift' : 'Open Shift'),
                      icon: const Icon(Icons.lock_open_rounded, size: 16),
                    ),
                    ButtonSegment(
                      value: ShiftAuditMode.close,
                      label: Text(sw ? 'Funga Shift & Breakage' : 'Close Shift & Breakage'),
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

    return Scaffold(
      backgroundColor: activeIdx == 0 ? palette.canvas : AppColors.workspaceBg,
      appBar: AppBar(
        backgroundColor: AppColors.sidebarBg,
        foregroundColor: Colors.white,
        elevation: 0,
        titleSpacing: 14,
        title: Row(
          children: [
            const MagiqueLogoBadge(size: 28, showText: false, isDark: true),
            const SizedBox(width: 10),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'MAGIQUE POS',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, letterSpacing: 0.6),
                  ),
                  Text(
                    '${persona.name} · ${persona.businessUnitName}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 10.5, color: AppColors.sidebarTextMuted),
                  ),
                ],
              ),
            ),
            if (_isOfflineFallback) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.warningAmber.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: AppColors.warningAmber),
                ),
                child: Text(
                  sw ? 'OFFLINE' : 'OFFLINE',
                  style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: Colors.amberAccent),
                ),
              ),
            ],
          ],
        ),
        actions: [
          IconButton(
            tooltip: _nightBarMode
                ? (sw ? 'Mwanga wa Mchana' : 'Switch to Day Mode')
                : (sw ? 'Hali ya Usiku (Bar)' : 'Switch to Night Bar Mode'),
            icon: Icon(
              _nightBarMode ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
              size: 20,
              color: _nightBarMode ? Colors.amberAccent : Colors.white,
            ),
            onPressed: () => setState(() => _nightBarMode = !_nightBarMode),
          ),
          IconButton(
            tooltip: sw ? 'Pakia upya' : 'Refresh Bar Data',
            icon: const Icon(Icons.refresh_rounded, size: 20),
            onPressed: _loadWorkspace,
          ),
          IconButton(
            tooltip: sw ? 'Badili Mhudumu (PIN)' : 'Switch Staff (PIN)',
            icon: const Icon(Icons.dialpad_rounded, size: 20),
            onPressed: _switchCashier,
          ),
          PopupMenuButton<String>(
            tooltip: sw ? 'Zaidi' : 'More',
            icon: const Icon(Icons.more_vert_rounded, size: 20),
            onSelected: (val) {
              if (val == 'printer') {
                _showPrinterStatus();
              } else if (val == 'lang') {
                widget.state.setLanguage(sw ? AppLanguage.english : AppLanguage.swahili);
              } else if (val == 'logout') {
                widget.state.logout();
              }
            },
            itemBuilder: (ctx) => [
              PopupMenuItem(
                value: 'printer',
                child: Row(
                  children: [
                    const Icon(Icons.print_outlined, size: 18, color: AppColors.textPrimary),
                    const SizedBox(width: 10),
                    Text(sw ? 'Hali ya Printa' : 'Receipt Printer'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'lang',
                child: Row(
                  children: [
                    const Icon(Icons.translate_rounded, size: 18, color: AppColors.textPrimary),
                    const SizedBox(width: 10),
                    Text(sw ? 'Switch to English' : 'Badili kwenda Kiswahili'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'logout',
                child: Row(
                  children: [
                    const Icon(Icons.logout_rounded, size: 18, color: AppColors.dangerRed),
                    const SizedBox(width: 10),
                    Text(
                      sw ? 'Ondoka' : 'Sign Out',
                      style: const TextStyle(color: AppColors.dangerRed),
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
          AppUpdateBanner(
            appId: 'magique-pos',
            isSwahili: sw,
            darkMode: _nightBarMode,
          ),
          Expanded(
            child: isWide
                ? Row(
                    children: [
                      NavigationRail(
                        backgroundColor: AppColors.cardSurface,
                        selectedIndex: activeIdx,
                        onDestinationSelected: (i) => setState(() => _selectedIndex = i),
                        labelType: NavigationRailLabelType.all,
                        destinations: [
                          for (final tab in tabs)
                            NavigationRailDestination(
                              icon: _badgedIcon(tab.icon, tab.badgeCount),
                              label: Text(tab.label, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
                            ),
                        ],
                      ),
                      const VerticalDivider(width: 1, color: AppColors.borderLight),
                      Expanded(child: bodyContent),
                    ],
                  )
                : bodyContent,
          ),
        ],
      ),
      bottomNavigationBar: isWide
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
  final String label;
  final IconData icon;
  final int badgeCount;

  const _PosNavTab({
    required this.label,
    required this.icon,
    this.badgeCount = 0,
  });
}
