import 'package:flutter/material.dart';
import 'package:magique_core/magique_core.dart';
import 'package:magique_hardware/magique_hardware.dart';
import 'package:magique_ops_ui/magique_ops_ui.dart';
import 'package:magique_ui/magique_ui.dart';

/// Dedicated Mobile & Tablet Field / Warehouse Asset Operations Shell.
class OpsShell extends StatefulWidget {
  final AppState state;

  const OpsShell({super.key, required this.state});

  @override
  State<OpsShell> createState() => _OpsShellState();
}

class _OpsShellState extends State<OpsShell> {
  final TextEditingController _scanCtrl = TextEditingController();
  final OfflineSyncQueue _syncQueue = OfflineSyncQueue();
  int _selectedIndex = 0;
  int _custodyMode = 0; // 0: My Gear, 1: Requests
  int _dispatchMode = 0; // 0: Check Out, 1: Check In
  AssetItem? _scannedMatch;
  String? _scanError;
  bool _isRefreshing = false;

  bool get _canApproveRequests {
    final p = widget.state.currentPersona;
    return p.isGroupOwner ||
        p.role == UserRole.assetStoreKeeper ||
        p.role == UserRole.departmentHead ||
        p.hasCapability(UserCapability.dispatchAssets);
  }

  bool get _canDispatchOrCheckin {
    final p = widget.state.currentPersona;
    return p.isGroupOwner ||
        p.role == UserRole.assetStoreKeeper ||
        p.role == UserRole.inventoryAuditor ||
        p.hasCapability(UserCapability.dispatchAssets);
  }

  @override
  void initState() {
    super.initState();
    _syncQueue.addListener(_onQueueChanged);
    widget.state.onRealtimeNotificationReceived = _onRealtimeEvent;
    HardwareScannerService.instance.registerListener('ops_shell_scan', (code) {
      if (!mounted) return;
      _lookupTag(code);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        MandatoryCredentialDialogs.checkAndPrompt(context, widget.state);
      }
    });
  }

  @override
  void dispose() {
    HardwareScannerService.instance.unregisterListener('ops_shell_scan');
    _syncQueue.removeListener(_onQueueChanged);
    if (widget.state.onRealtimeNotificationReceived == _onRealtimeEvent) {
      widget.state.onRealtimeNotificationReceived = null;
    }
    _scanCtrl.dispose();
    super.dispose();
  }

  void _onQueueChanged() {
    if (mounted) setState(() {});
  }

  void _onRealtimeEvent(AppNotification item) {
    if (!mounted) return;
    widget.state.syncAllLiveDataFromApi();
    AppToast.info(
      context,
      item.message.isNotEmpty ? item.message : item.title,
      title: item.title,
    );
  }

  Future<void> _refreshData() async {
    setState(() => _isRefreshing = true);
    await widget.state.syncAllLiveDataFromApi();
    if (mounted) setState(() => _isRefreshing = false);
  }

  void _lookupTag(String raw) {
    final query = raw.trim();
    if (query.isEmpty) return;
    _scanCtrl.text = query;
    final found = widget.state.lookupAssetByScan(query);
    setState(() {
      _scannedMatch = found;
      _scanError = found == null
          ? (widget.state.isSwahili ? 'Haikupatikana: "$query"' : 'Not found: "$query"')
          : null;
    });
  }

  void _openTagScanner() {
    OpticalScannerModal.show(context, widget.state, (asset) {
      setState(() {
        _scannedMatch = asset;
        _scanError = null;
        _scanCtrl.text = asset.displayTag;
      });
    });
  }

  void _openAssetDrawer(AssetItem asset) {
    final sw = widget.state.isSwahili;
    AssetDetailDrawer.show(
      context,
      asset: asset,
      state: widget.state,
      language: widget.state.currentLanguage,
      onPrintLabel: () {
        AppToast.info(
          context,
          sw ? 'Chapa kupitia Portal' : 'Print on Portal',
        );
      },
      onRequest: () => MobileRequestBottomSheet.show(
        context,
        widget.state,
        preselectedAsset: asset,
      ),
      onQuickDispatch: _canDispatchOrCheckin
          ? () => setState(() {
                _dispatchMode = 0;
                _selectedIndex = 2;
              })
          : null,
      onQuickReceive: _canDispatchOrCheckin
          ? () => setState(() {
                _dispatchMode = 1;
                _selectedIndex = 2;
              })
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.state.isSwahili;
    final s = AppStrings.of(widget.state.currentLanguage);
    final persona = widget.state.currentPersona;
    final isWide = MediaQuery.sizeOf(context).width >= 768;
    final pendingReqs = widget.state.assetRequests
        .where((r) => r.status.toLowerCase() == 'pending')
        .length;
    final pendingOutbox = _syncQueue.pendingCount;

    final tabs = <_OpsNavTab>[
      _OpsNavTab(
        id: 'scan',
        label: sw ? 'Skani' : 'Scan',
        icon: Icons.qr_code_scanner_rounded,
      ),
      _OpsNavTab(
        id: 'custody',
        label: sw ? 'Vifaa' : 'Assets',
        icon: Icons.inventory_2_outlined,
        badgeCount: _canApproveRequests ? pendingReqs : 0,
      ),
      if (_canDispatchOrCheckin)
        _OpsNavTab(
          id: 'dispatch',
          label: sw ? 'Toa/Pokea' : 'Dispatch',
          icon: Icons.local_shipping_outlined,
        ),
      _OpsNavTab(
        id: 'sync',
        label: sw ? 'Foleni' : 'Outbox',
        icon: Icons.cloud_sync_outlined,
        badgeCount: pendingOutbox,
      ),
    ];

    final activeIdx = _selectedIndex.clamp(0, tabs.length - 1);
    final activeTabId = tabs[activeIdx].id;

    Widget body;
    if (_isRefreshing && widget.state.assets.isEmpty) {
      body = Padding(
        padding: Responsive.pagePadding(context),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MagiqueKpiSkeletonStrip(cardCount: 2),
            SizedBox(height: 14),
            MagiqueTableSkeleton(rows: 6, columns: 3),
          ],
        ),
      );
    } else {
      switch (activeTabId) {
        case 'scan':
          body = _buildScanView(sw, s);
          break;
        case 'custody':
          body = _buildCustodyView(sw, s, pendingReqs);
          break;
        case 'dispatch':
          body = _buildDispatchReturnView(sw, s);
          break;
        default:
          body = _buildOutboxView(sw, s);
      }
    }

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).appBarTheme.backgroundColor,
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
                  const Text(
                    'MAGIQUE OPS',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, letterSpacing: 0.6),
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
          ],
        ),
        actions: [
          IconButton(
            tooltip: widget.state.isDarkMode
                ? (sw ? 'Washa mwanga' : 'Switch to light mode')
                : (sw ? 'Washa giza' : 'Switch to dark mode'),
            icon: Icon(
              widget.state.isDarkMode ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
              color: AppColors.goldLight,
            ),
            onPressed: widget.state.toggleDarkMode,
          ),
          IconButton(
            tooltip: s.refreshLabel,
            icon: _isRefreshing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.refresh_rounded, size: 20),
            onPressed: _isRefreshing ? null : _refreshData,
          ),
          PopupMenuButton<String>(
            tooltip: s.moreOptions,
            icon: const Icon(Icons.more_vert_rounded, size: 20),
            onSelected: (val) {
              if (val == 'lang') {
                widget.state.setLanguage(sw ? AppLanguage.english : AppLanguage.swahili);
              } else if (val == 'logout') {
                widget.state.logout();
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'lang',
                child: Row(
                  children: [
                    const Icon(Icons.translate_rounded, size: 18, color: AppColors.textPrimary),
                    const SizedBox(width: 10),
                    Text(sw ? 'English' : 'Kiswahili'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'logout',
                child: Row(
                  children: [
                    const Icon(Icons.logout_rounded, size: 18, color: AppColors.dangerRed),
                    const SizedBox(width: 10),
                    Text(s.signOutTooltip, style: const TextStyle(color: AppColors.dangerRed)),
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
          AppUpdateBanner(appId: 'magique-ops', isSwahili: sw),
          _buildSyncBanner(sw, pendingOutbox),
          Expanded(
            child: isWide
                ? Row(
                    children: [
                      NavigationRail(
                      backgroundColor: Theme.of(context).colorScheme.surface,
                        selectedIndex: activeIdx,
                        onDestinationSelected: (i) => setState(() => _selectedIndex = i),
                        labelType: NavigationRailLabelType.all,
                        destinations: [
                          for (final t in tabs)
                            NavigationRailDestination(
                              icon: _badgedIcon(t.icon, t.badgeCount),
                              label: Text(t.label, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
                            ),
                        ],
                      ),
                      const VerticalDivider(width: 1, color: AppColors.borderLight),
                      Expanded(child: body),
                    ],
                  )
                : body,
          ),
        ],
      ),
      bottomNavigationBar: isWide
          ? null
          : NavigationBar(
              selectedIndex: activeIdx,
              onDestinationSelected: (i) => setState(() => _selectedIndex = i),
              destinations: [
                for (final t in tabs)
                  NavigationDestination(
                    icon: _badgedIcon(t.icon, t.badgeCount),
                    label: t.label,
                  ),
              ],
            ),
    );
  }

  Widget _buildSyncBanner(bool sw, int pendingOutbox) {
    final isOnline = ApiService.hasActiveSession;
    final hasQueue = pendingOutbox > 0;
    final tone = hasQueue
        ? TrafficLightTone.amber
        : (isOnline ? TrafficLightTone.green : TrafficLightTone.amber);
    final icon = hasQueue
        ? Icons.cloud_upload_outlined
        : (isOnline ? Icons.cloud_done_outlined : Icons.cloud_off_rounded);
    final text = hasQueue
        ? (sw ? '$pendingOutbox Inasubiri' : '$pendingOutbox Queued')
        : (isOnline
            ? (sw ? 'Mtandao Sawa' : 'Online · Synced')
            : (sw ? 'Nje ya Mtandao' : 'Offline Mode'));

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: tone.background,
        border: Border(bottom: BorderSide(color: tone.foreground.withValues(alpha: 0.25))),
      ),
      child: Row(
        children: [
          Icon(icon, size: 15, color: tone.foreground),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: tone.foreground),
            ),
          ),
          if (hasQueue)
            TextButton(
              onPressed: _refreshData,
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              ),
              child: Text(
                sw ? 'Tuma' : 'Sync',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: tone.foreground),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildScanView(bool sw, AppStrings s) {
    final assets = widget.state.visibleAssets.take(6).toList();
    return SingleChildScrollView(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: AppRadius.radiusLg,
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(Icons.qr_code_scanner_rounded, color: AppColors.primaryBlue, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        s.scanTagLabel,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _scanCtrl,
                  onSubmitted: _lookupTag,
                  decoration: InputDecoration(
                    hintText: s.searchGunHint,
                    prefixIcon: const Icon(Icons.search_rounded, size: 18),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.arrow_forward_rounded),
                      onPressed: () => _lookupTag(_scanCtrl.text),
                    ),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    SizedBox(
                      height: 48,
                      child: ElevatedButton.icon(
                        onPressed: _openTagScanner,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryBlue,
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
                        label: Text(s.scanTagLabel),
                      ),
                    ),
                    SizedBox(
                      height: 48,
                      child: OutlinedButton.icon(
                        onPressed: () => MobileRequestBottomSheet.show(context, widget.state),
                        icon: const Icon(Icons.add_box_outlined, size: 18),
                        label: Text(s.gearRequestLabel),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (_scanError != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.dangerRedBg,
                borderRadius: AppRadius.radiusMd,
                border: Border.all(color: AppColors.dangerRed.withValues(alpha: 0.3)),
              ),
              child: Text(
                _scanError!,
                style: const TextStyle(color: AppColors.dangerRed, fontWeight: FontWeight.w700, fontSize: 12.5),
              ),
            ),
          ],
          if (_scannedMatch != null) ...[
            const SizedBox(height: 12),
            AssetCardItem(
              asset: _scannedMatch!,
              language: widget.state.currentLanguage,
              onPrintLabel: () => AppToast.info(context, sw ? 'Chapa kupitia Portal' : 'Print on Portal'),
              onViewAudit: () => _openAssetDrawer(_scannedMatch!),
              onRequest: () => MobileRequestBottomSheet.show(
                context,
                widget.state,
                preselectedAsset: _scannedMatch!,
              ),
              onQuickDispatch: _canDispatchOrCheckin
                  ? () => setState(() {
                        _dispatchMode = 0;
                        _selectedIndex = 2;
                      })
                  : null,
            ),
          ],
          const SizedBox(height: 16),
          Text(
            '${s.tabAllItems.toUpperCase()} (${assets.length})',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
              color: AppColors.textMuted,
            ),
          ),
          const SizedBox(height: 8),
          for (final asset in assets) ...[
            AssetCardItem(
              asset: asset,
              language: widget.state.currentLanguage,
              onPrintLabel: () => AppToast.info(context, sw ? 'Chapa kupitia Portal' : 'Print on Portal'),
              onViewAudit: () => _openAssetDrawer(asset),
              onRequest: () => MobileRequestBottomSheet.show(
                context,
                widget.state,
                preselectedAsset: asset,
              ),
              onQuickDispatch: _canDispatchOrCheckin
                  ? () => setState(() {
                        _dispatchMode = 0;
                        _selectedIndex = 2;
                      })
                  : null,
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }

  Widget _buildCustodyView(bool sw, AppStrings s, int pendingReqs) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_canApproveRequests) ...[
            SegmentedButton<int>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                  value: 0,
                  label: Text(s.tabMyItems),
                ),
                ButtonSegment(
                  value: 1,
                  label: Text(sw ? 'Maombi ($pendingReqs)' : 'Requests ($pendingReqs)'),
                ),
              ],
              selected: {_custodyMode},
              onSelectionChanged: (sel) => setState(() => _custodyMode = sel.first),
            ),
            const SizedBox(height: 12),
          ],
          if (_custodyMode == 1 && _canApproveRequests)
            IncomingRequisitionsTab(state: widget.state)
          else
            MyInHandGearTab(state: widget.state),
        ],
      ),
    );
  }

  Widget _buildDispatchReturnView(bool sw, AppStrings s) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SegmentedButton<int>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(
                value: 0,
                label: Text(s.tabDispatch),
                icon: const Icon(Icons.outbox_rounded, size: 16),
              ),
              ButtonSegment(
                value: 1,
                label: Text(s.tabReturn),
                icon: const Icon(Icons.move_to_inbox_rounded, size: 16),
              ),
            ],
            selected: {_dispatchMode},
            onSelectionChanged: (sel) => setState(() => _dispatchMode = sel.first),
          ),
          const SizedBox(height: 12),
          if (_dispatchMode == 0)
            ConcertDispatchTab(
              state: widget.state,
              onNavigateToReturn: (_, __) => setState(() => _dispatchMode = 1),
            )
          else
            ReturnCheckinTab(state: widget.state),
        ],
      ),
    );
  }

  Widget _buildOutboxView(bool sw, AppStrings s) {
    final ops = _syncQueue.pendingOperations;
    final tone = ops.isEmpty ? TrafficLightTone.green : TrafficLightTone.amber;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: AppRadius.radiusLg,
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Row(
              children: [
                Icon(
                  ops.isEmpty ? Icons.cloud_done_outlined : Icons.cloud_upload_outlined,
                  color: tone.foreground,
                  size: 26,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    ops.isEmpty
                        ? (sw ? 'Kila kitu kipo sawa' : 'All synced')
                        : (sw ? '${ops.length} Inasubiri' : '${ops.length} Queued'),
                    style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    onPressed: _syncQueue.isSyncing ? null : () => _syncQueue.processSyncQueue(),
                    child: Text(_syncQueue.isSyncing ? (sw ? 'Inatuma...' : 'Syncing...') : (sw ? 'Sawazisha' : 'Sync Now')),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (ops.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: AppRadius.radiusMd,
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Center(
                child: Text(
                  sw ? 'Hakuna miamala' : 'Queue empty',
                  style: const TextStyle(color: AppColors.textMuted, fontWeight: FontWeight.w600),
                ),
              ),
            )
          else
            for (final op in ops)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: AppRadius.radiusMd,
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.pending_actions_rounded, size: 18, color: AppColors.warningAmber),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(op.type.name.toUpperCase(), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                          Text(
                            'Retries: ${op.retryAttempts}${op.lastError != null ? " · ${op.lastError}" : ""}',
                            style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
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

  Widget _badgedIcon(IconData icon, int count) {
    if (count <= 0) return Icon(icon);
    return Badge(label: Text('$count'), child: Icon(icon));
  }
}

class _OpsNavTab {
  final String id;
  final String label;
  final IconData icon;
  final int badgeCount;

  const _OpsNavTab({
    required this.id,
    required this.label,
    required this.icon,
    this.badgeCount = 0,
  });
}
