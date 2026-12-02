import 'package:flutter/material.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/core/utils/responsive.dart';
import 'package:magique_ui/shared/widgets/common_widgets.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_bar_ui/magique_bar_ui.dart';
import 'tabs/reports_settlement_tab.dart';
import 'tabs/stock_restock_tab.dart';

/// Standalone Router for Bar & Hospitality Screens (Zero internal tab switchers).
/// Routes:
///   0: POS Terminal
///   1: Cashier & Payments
///   2: Counter Queue (BDS)
///   3: Stock, Products & GRN
///   4: Open Shift (Morning Audit)
///   5: Close Shift & Breakage
///   6: Z-Report & Settlement
class BarInventoryScreen extends StatefulWidget {
  final AppState state;

  const BarInventoryScreen({super.key, required this.state});

  @override
  State<BarInventoryScreen> createState() => _BarInventoryScreenState();
}

class _BarInventoryScreenState extends State<BarInventoryScreen> {
  int _activeScreen = 0;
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

  int _resolveAuthorizedScreen(int requested) {
    if (requested == 3 && !_isManagerOrStore) return 0;
    if ((requested == 4 || requested == 5 || requested == 6) && !_canAuditOrReport) return 0;
    return requested.clamp(0, 6);
  }

  @override
  void initState() {
    super.initState();
    _activeScreen = _resolveAuthorizedScreen(widget.state.subScreenIndex);
    _loadWorkspace();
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

  String _activeTitle(bool sw) {
    switch (_activeScreen) {
      case 0:
        return sw ? 'Kituo cha Mauzo (POS Terminal)' : 'POS Terminal';
      case 1:
        return sw ? 'Cashier & Uthibitisho wa Malipo' : 'Cashier & Order Payments';
      case 2:
        return sw ? 'Foleni ya Kaunta (BDS Queue)' : 'Counter Fulfillment Queue (BDS)';
      case 3:
        return sw ? 'Bidhaa, Stoo Kuu & Manunuzi (GRN)' : 'Products, Stock & GRN';
      case 4:
        return sw ? 'Kufungua Zamu (Shift Opening Audit)' : 'Open Shift & Float Audit';
      case 5:
        return sw ? 'Kufunga Zamu & Breakage' : 'Close Shift & Breakage Control';
      case 6:
        return sw ? 'Ripoti ya Z-Report & Hesabu za Kaunta' : 'Z-Report & Station Settlement';
      default:
        return sw ? 'Baa & Vinywaji' : 'Bar & Hospitality';
    }
  }

  String _activeSubtitle(bool sw) {
    switch (_activeScreen) {
      case 0:
        return sw
            ? 'Gusa vinywaji kuongeza kwenye kapu, lipa papo hapo au tuma mezani.'
            : 'Tap items to build an order, pay & pour instantly, or send to a table tab.';
      case 1:
        return sw
            ? 'Thibitisha malipo ya Cash, M-Pesa, Mixx, Airtel au Kadi kufungua oda.'
            : 'Settle unpaid bills via Cash, M-Pesa, Mixx, Airtel, or Card.';
      case 2:
        return sw
            ? 'Orodha ya oda zilizothibitishwa zinazosubiri kumiminwa na kutolewa.'
            : 'Released station tickets queued for pouring and dispensing.';
      case 3:
        return sw
            ? 'Sajili vinywaji, kaunta/meza, pokea mzigo (GRN) na jaza kaunta.'
            : 'Manage beverages, counters & tables, supplier GRNs, and restocks.';
      case 4:
        return sw
            ? 'Hesabu ya mwanzo wa shift na chenji ya droo kabla ya kuanza mauzo.'
            : 'Reconcile starting float and detect overnight leakage before opening.';
      case 5:
        return sw
            ? 'Funga shift kwa hesabu halisi (blind count) na ripoti chupa zilizovunjika.'
            : 'Submit physical closing counts and review spillage/breakage claims.';
      case 6:
        return sw
            ? 'Hesabu ya jumla ya siku na mgawanyo wa mapato kwa kila kaunta.'
            : 'Daily Z-Report revenue breakdown and per-station gross margin.';
      default:
        return '';
    }
  }

  Widget _buildSyncStatusPill(bool sw) {
    final online = !_isOfflineFallback;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: AppRadius.radiusPill,
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: online ? AppColors.successGreen : AppColors.warningAmber,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            online
                ? (sw ? 'Mkondoni' : 'Live Sync')
                : (sw ? 'Offline Cache' : 'Offline Cache'),
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.state.isSwahili;
    final resolvedBusinessUnitId = _snapshot.businessUnitId ??
        widget.state.selectedBusinessUnitId ??
        (widget.state.businessUnits.isNotEmpty ? widget.state.businessUnits.first.id : null);
    final buName = (widget.state.currentPersona.businessUnitName ?? 'Magique Lounge').toUpperCase();

    return SingleChildScrollView(
      padding: Responsive.pagePadding(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // LAYER 1: STANDARDIZED MODULE PAGE HEADER (Matches Asset Management Shell)
          ModulePageHeader(
            eyebrow: sw ? 'BAA & VINYWAJI · $buName' : 'BAR & HOSPITALITY · $buName',
            title: _activeTitle(sw),
            subtitle: _activeSubtitle(sw),
            trailing: _buildSyncStatusPill(sw),
            actions: [
              OutlinedButton.icon(
                onPressed: _loading ? null : _loadWorkspace,
                icon: _loading
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primaryBlue),
                      )
                    : const Icon(Icons.sync_rounded, size: 16),
                label: Text(
                  sw ? 'Sasisha' : 'Refresh',
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
                style: OutlinedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppColors.textPrimary,
                  side: const BorderSide(color: AppColors.borderLight),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
              ),
              if (_activeScreen == 3 && _isManagerOrStore)
                ElevatedButton.icon(
                  onPressed: resolvedBusinessUnitId == null
                      ? () => _notify(
                            sw ? 'Hakuna kampuni iliyochaguliwa.' : 'Select a company/branch first.',
                            isError: true,
                          )
                      : () => AddBarProductDialog.show(
                            context: context,
                            businessUnitId: resolvedBusinessUnitId,
                            stations: _snapshot.stations,
                            isSwahili: sw,
                            onSuccess: _loadWorkspace,
                            onNotify: _notify,
                          ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryBlue,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                    shape: RoundedRectangleBorder(borderRadius: AppRadius.radiusMd),
                  ),
                  icon: const Icon(Icons.add_rounded, size: 17),
                  label: Text(
                    sw ? 'Sajili Bidhaa Mpya' : 'Add Drink / Item',
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),

          // DEDICATED WORKSPACE SCREEN (Zero Tabs)
          if (_activeScreen == 0)
            PosCountersTab(
              snapshot: _snapshot,
              fallbackBusinessUnitId: resolvedBusinessUnitId,
              isSwahili: sw,
              canVoidItems: _canAuditOrReport,
              onRefresh: _loadWorkspace,
              onNotify: _notify,
            )
          else if (_activeScreen == 1)
            PosCashierView(
              snapshot: _snapshot,
              isSwahili: sw,
              onRefresh: _loadWorkspace,
              onNotify: _notify,
            )
          else if (_activeScreen == 2)
            PosBdsQueueView(
              snapshot: _snapshot,
              isSwahili: sw,
              canAcceptRestockDelivery: widget.state.currentRole == UserRole.frontBarBartender,
              canRequestRestock: widget.state.currentRole == UserRole.frontBarBartender || _isManagerOrStore,
              onRefresh: _loadWorkspace,
              onNotify: _notify,
            )
          else if (_activeScreen == 3)
            StockRestockTab(
              snapshot: _snapshot,
              fallbackBusinessUnitId: resolvedBusinessUnitId,
              isSwahili: sw,
              canManageGrnAndRestock: _isManagerOrStore,
              onRefresh: _loadWorkspace,
              onNotify: _notify,
            )
          else if (_activeScreen == 4)
            ShiftHandoverTab(
              key: const ValueKey('shift-open'),
              snapshot: _snapshot,
              mode: ShiftAuditMode.open,
              isSwahili: sw,
              canApproveBreakage: _canAuditOrReport,
              onRefresh: _loadWorkspace,
              onNotify: _notify,
            )
          else if (_activeScreen == 5)
            ShiftHandoverTab(
              key: const ValueKey('shift-close'),
              snapshot: _snapshot,
              mode: ShiftAuditMode.close,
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
}
