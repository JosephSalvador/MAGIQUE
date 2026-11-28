import 'package:flutter/material.dart';
import '../../core/models/app_models.dart';
import '../../core/services/api_service.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/responsive.dart';
import 'bar_models.dart';
import 'bar_ui_kit.dart';
import 'tabs/pos_counters_tab.dart';
import 'tabs/reports_settlement_tab.dart';
import 'tabs/shift_handover_tab.dart';
import 'tabs/stock_restock_tab.dart';

/// Minimalist Classic Multi-Counter Bar & Lounge OS Workspace.
/// Replaces the legacy single-table & mocked variance/restock screens with 4 crisp classic views:
///   0: POS & Counters (Waiter Order Pad · Cashier Pay-First/Tabs · Counter BDS Queue)
///   1: Stock & Restock (Crates/Bottles/Tots · Two-Tier GRN · Empty-Bottle Restock)
///   2: Blind Shift & Breakage (Masked Count · Visual Slider / Gram Scale · Breakage Approval)
///   3: Z-Report & Settlement (Payment Breakdown · Independent Jiko/Chipsi/Shisha · Variance Ledger)
class BarInventoryScreen extends StatefulWidget {
  final AppState state;

  const BarInventoryScreen({super.key, required this.state});

  @override
  State<BarInventoryScreen> createState() => _BarInventoryScreenState();
}

class _BarInventoryScreenState extends State<BarInventoryScreen> {
  int _activeTab = 0;
  bool _loading = true;
  bool _isOfflineFallback = false;
  BarWorkspaceSnapshot _snapshot = BarClassic.offlineFallback();
  BarReportsModel? _reports;

  bool get _isManagerOrStore {
    final role = widget.state.currentRole;
    return role == UserRole.mainStoreManager ||
        role == UserRole.barOperationsManager ||
        widget.state.currentPersona.isGroupOwner;
  }

  bool get _canAuditOrReport =>
      _isManagerOrStore || widget.state.currentRole == UserRole.inventoryAuditor;

  int _resolveAuthorizedTab(int requested) {
    if (requested == 1 && !_isManagerOrStore) return 0;
    if ((requested == 2 || requested == 3) && !_canAuditOrReport) return 0;
    return requested.clamp(0, 3);
  }

  @override
  void initState() {
    super.initState();
    _activeTab = _resolveAuthorizedTab(widget.state.subScreenIndex);
    _loadWorkspace();
  }

  @override
  void didUpdateWidget(covariant BarInventoryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = _resolveAuthorizedTab(widget.state.subScreenIndex);
    if (next != _activeTab) {
      setState(() => _activeTab = next);
      if (next == 3) _loadReportsOnly();
    }
  }

  Future<void> _loadWorkspace() async {
    if (mounted) setState(() => _loading = true);
    final wsJson = await ApiService.fetchBarWorkspace();
    Map<String, dynamic>? repJson;
    if (_canAuditOrReport) {
      repJson = await ApiService.fetchBarReports();
    }
    if (!mounted) return;
    setState(() {
      if (wsJson != null) {
        _snapshot = BarWorkspaceSnapshot.fromJson(wsJson);
        _isOfflineFallback = false;
      } else {
        _snapshot = BarClassic.offlineFallback();
        _isOfflineFallback = true;
      }
      if (repJson != null) {
        _reports = BarReportsModel.fromJson(repJson);
      }
      _loading = false;
    });
  }

  Future<void> _loadReportsOnly() async {
    if (!_canAuditOrReport) return;
    final repJson = await ApiService.fetchBarReports();
    if (mounted && repJson != null) {
      setState(() => _reports = BarReportsModel.fromJson(repJson));
    }
  }

  void _notify(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
        backgroundColor: isError ? AppColors.dangerRed : BarClassic.ink,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _selectTab(int idx) {
    final authorized = _resolveAuthorizedTab(idx);
    widget.state.setSubScreen(authorized);
    setState(() => _activeTab = authorized);
    if (authorized == 3) _loadReportsOnly();
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.state.isSwahili;

    return SingleChildScrollView(
      padding: Responsive.pagePadding(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Minimalist Classic Header & Underline Tab Strip
          Container(
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: BarClassic.border)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _tabButton(0, sw ? 'POS & Counters' : 'POS & Counters'),
                        if (_isManagerOrStore) _tabButton(1, sw ? 'Stoo & Restock' : 'Stock & Restock'),
                        if (_canAuditOrReport) _tabButton(2, sw ? 'Shift & Breakage' : 'Shift & Breakage'),
                        if (_canAuditOrReport) _tabButton(3, sw ? 'Z-Report & Hesabu' : 'Z-Report & Variance'),
                      ],
                    ),
                  ),
                ),
                if (_isOfflineFallback)
                  Padding(
                    padding: const EdgeInsets.only(right: 8, bottom: 6),
                    child: BarClassic.tag(sw ? 'OFFLINE DEMO' : 'OFFLINE PREVIEW', bg: AppColors.warningBg, fg: AppColors.warningAmber),
                  ),
                IconButton(
                  onPressed: _loading ? null : _loadWorkspace,
                  tooltip: sw ? 'Onyesha upya' : 'Refresh',
                  icon: _loading
                      ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2, color: BarClassic.ink))
                      : const Icon(Icons.refresh_rounded, size: 18, color: BarClassic.muted),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Active Minimalist Classic Workspace View
          if (_activeTab == 0)
            PosCountersTab(
              snapshot: _snapshot,
              isSwahili: sw,
              canVoidItems: _canAuditOrReport,
              onRefresh: _loadWorkspace,
              onNotify: _notify,
            )
          else if (_activeTab == 1)
            StockRestockTab(
              snapshot: _snapshot,
              isSwahili: sw,
              canManageGrnAndRestock: _isManagerOrStore,
              onRefresh: _loadWorkspace,
              onNotify: _notify,
            )
          else if (_activeTab == 2)
            ShiftHandoverTab(
              snapshot: _snapshot,
              isSwahili: sw,
              canApproveBreakage: _canAuditOrReport,
              onRefresh: _loadWorkspace,
              onNotify: _notify,
            )
          else
            ReportsSettlementTab(
              reports: _reports,
              fallbackShifts: _snapshot.recentShifts,
              isSwahili: sw,
            ),
        ],
      ),
    );
  }

  Widget _tabButton(int index, String label) {
    final active = _activeTab == index;
    return InkWell(
      onTap: () => _selectTab(index),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: active ? BarClassic.ink : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: active ? FontWeight.w800 : FontWeight.w600,
            color: active ? BarClassic.ink : BarClassic.muted,
          ),
        ),
      ),
    );
  }
}
