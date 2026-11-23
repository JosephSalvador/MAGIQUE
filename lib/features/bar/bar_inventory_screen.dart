import 'package:flutter/material.dart';
import '../../core/models/app_models.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens/design_tokens.dart';
import '../../core/utils/responsive.dart';
import '../../shared/design_system/magique_ui_components.dart';
import '../../shared/widgets/common_widgets.dart';

class _BarRestockRequestItem {
  final String id;
  final String productName;
  final int requestedUnits;
  final String requesterName;
  final String sourceDepartment;
  String status;

  _BarRestockRequestItem({
    required this.id,
    required this.productName,
    required this.requestedUnits,
    required this.requesterName,
    required this.sourceDepartment,
    String? status,
  }) : status = status ?? 'Pending';
}

class _ShiftVarianceEntry {
  final String id;
  final String shiftId;
  final String productName;
  final int varianceUnits;
  final double varianceTzs;
  final String responsibleStaff;

  const _ShiftVarianceEntry({
    required this.id,
    required this.shiftId,
    required this.productName,
    required this.varianceUnits,
    required this.varianceTzs,
    required this.responsibleStaff,
  });
}

class BarInventoryScreen extends StatefulWidget {
  final AppState state;

  const BarInventoryScreen({super.key, required this.state});

  @override
  State<BarInventoryScreen> createState() => _BarInventoryScreenState();
}

class _BarInventoryScreenState extends State<BarInventoryScreen> {
  // Active Filter / Sub-view State (0: Roster, 1: Approval Inbox, 2: Variance, 3: Store Audit)
  int _activeKpiIndex = 0;

  // Local state for restock requests
  late final List<_BarRestockRequestItem> _restockRequests;

  // Mocked shift variance records
  final List<_ShiftVarianceEntry> _variances = const [
    _ShiftVarianceEntry(
      id: 'var-1',
      shiftId: 'SHIFT-2026-031',
      productName: 'Hennessy VS 700ml',
      varianceUnits: -2,
      varianceTzs: 36000,
      responsibleStaff: 'Baraka Peter (Bartender)',
    ),
    _ShiftVarianceEntry(
      id: 'var-2',
      shiftId: 'SHIFT-2026-030',
      productName: 'Johnnie Walker Black Label 750ml',
      varianceUnits: -1,
      varianceTzs: 12000,
      responsibleStaff: 'Amina Bakari (Floor Supervisor)',
    ),
    _ShiftVarianceEntry(
      id: 'var-3',
      shiftId: 'SHIFT-2026-029',
      productName: 'Kilimanjaro Premium Lager 500ml',
      varianceUnits: -4,
      varianceTzs: 16000,
      responsibleStaff: 'Peter John (Main Store)',
    ),
  ];

  // Blind Audit inputs
  final Map<String, TextEditingController> _auditControllers = {};

  @override
  void initState() {
    super.initState();
    _restockRequests = [
      _BarRestockRequestItem(
        id: 'REQ-001',
        productName: 'Hennessy VS 700ml',
        requestedUnits: 6,
        requesterName: 'Baraka Peter',
        sourceDepartment: 'Oysterbay Front Bar',
      ),
      _BarRestockRequestItem(
        id: 'REQ-002',
        productName: 'Serengeti Lite 330ml',
        requestedUnits: 24,
        requesterName: 'Amina Bakari',
        sourceDepartment: 'VIP Lounge Service',
      ),
    ];
    for (var prod in widget.state.barProducts) {
      _auditControllers[prod.id] = TextEditingController();
    }
  }

  @override
  void dispose() {
    for (var ctrl in _auditControllers.values) {
      ctrl.dispose();
    }
    super.dispose();
  }

  void _approveRestock(String id) {
    setState(() {
      final req = _restockRequests.firstWhere((r) => r.id == id);
      req.status = 'Approved';
      // Restock the product in state
      final prod = widget.state.barProducts.firstWhere(
        (p) => p.name.contains(req.productName.split(' ')[0]),
        orElse: () => widget.state.barProducts.first,
      );
      if (prod.mainStoreUnits >= req.requestedUnits) {
        prod.mainStoreUnits -= req.requestedUnits;
        prod.frontBarUnits += req.requestedUnits;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final role = widget.state.currentRole;
    final isSwahili = widget.state.isSwahili;
    final products = widget.state.barProducts;
    final lowStockCount = products.where((p) => p.frontBarUnits < 5).length;
    final pendingCount = _restockRequests.where((r) => r.status == 'Pending').length;
    final totalInventoryWorth = products.fold(0.0, (sum, p) => sum + (p.priceTzs * (p.mainStoreUnits + p.frontBarUnits)));

    return SingleChildScrollView(
      padding: Responsive.pagePadding(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header with Quick Action Toolbar
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: ModulePageHeader(
                  eyebrow: _getEyebrowForRole(role),
                  title: _getTitleForRole(role),
                  subtitle: _getSubtitleForRole(role),
                ),
              ),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                alignment: WrapAlignment.end,
                children: [
                  ElevatedButton.icon(
                    onPressed: () => setState(() => _activeKpiIndex = 3),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryBlue,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    ),
                    icon: const Icon(Icons.qr_code_scanner_rounded, size: 16),
                    label: Text(
                      isSwahili ? 'Hesabu ya Chupa' : 'Physical Stock Audit',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),

          // LAYER 2: INTERACTIVE KPI METRIC STRIP (Click to switch view & filter below)
          MagiqueInteractiveKpiStrip(
            cards: [
              MagiqueInteractiveKpiCard(
                label: isSwahili ? 'Katalogi ya Vinywaji' : 'Beverage Directory',
                value: '${products.length} Products',
                subtitle: 'Worth: ${formatTzs(totalInventoryWorth)}',
                icon: Icons.inventory_2_rounded,
                iconColor: AppColors.primaryBlue,
                iconBg: AppColors.primaryBlueTint,
                isSelected: _activeKpiIndex == 0,
                onTap: () => setState(() => _activeKpiIndex = 0),
              ),
              MagiqueInteractiveKpiCard(
                label: isSwahili ? 'Maombi ya Kuidhinisha' : 'Restock Approval Queue',
                value: '$pendingCount Requests',
                subtitle: isSwahili ? 'Kutoka kaunta ya baa' : 'Front Bar requests pending',
                icon: Icons.approval_rounded,
                iconColor: AppColors.warningAmber,
                iconBg: AppColors.warningBg,
                badgeText: pendingCount > 0 ? '$pendingCount PENDING' : null,
                badgeColor: AppColors.warningAmber,
                isSelected: _activeKpiIndex == 1,
                onTap: () => setState(() => _activeKpiIndex = 1),
              ),
              MagiqueInteractiveKpiCard(
                label: isSwahili ? 'Upungufu & Variance' : 'Stock Variance & Loss',
                value: 'TZS 64,000',
                subtitle: isSwahili ? 'Upungufu wa zamu hii' : 'Shift discrepancies logged',
                icon: Icons.warning_amber_rounded,
                iconColor: AppColors.dangerRed,
                iconBg: AppColors.dangerBg,
                badgeText: 'ALERT',
                badgeColor: AppColors.dangerRed,
                isSelected: _activeKpiIndex == 2,
                onTap: () => setState(() => _activeKpiIndex = 2),
              ),
              MagiqueInteractiveKpiCard(
                label: isSwahili ? 'Ukaguzi wa Chupa' : 'Store Count & Audits',
                value: '$lowStockCount Low Stock',
                subtitle: isSwahili ? 'Chupa zilizo chini ya 5' : 'Blind stocktake verified',
                icon: Icons.fact_check_rounded,
                iconColor: AppColors.purpleAccent,
                iconBg: AppColors.purpleTint,
                isSelected: _activeKpiIndex == 3,
                onTap: () => setState(() => _activeKpiIndex = 3),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),

          // LAYER 3: ACTIVE WORKSPACE (Based on the selected KPI Card)
          _buildActiveWorkspace(_activeKpiIndex),
        ],
      ),
    );
  }

  Widget _buildActiveWorkspace(int index) {
    switch (index) {
      case 0:
        return _buildBarDashboard();
      case 1:
        return _buildApprovalInbox();
      case 2:
        return _buildVarianceReport();
      case 3:
        return _buildBlindStoreAudit();
      default:
        return _buildBarDashboard();
    }
  }

  String _getEyebrowForRole(UserRole role) {
    switch (role) {
      case UserRole.managingDirector:
      case UserRole.barOperationsManager:
        return 'BAR CONTROL & LOSS PREVENTION';
      case UserRole.inventoryAuditor:
        return 'INDEPENDENT AUDIT';
      case UserRole.waiterFloorStaff:
        return 'FLOOR SALES POS';
      case UserRole.frontBarBartender:
        return 'BAR DISPENSING';
      case UserRole.mainStoreManager:
        return 'MAIN STORE WAREHOUSE';
      default:
        return 'BAR INVENTORY';
    }
  }

  String _getTitleForRole(UserRole role) {
    switch (role) {
      case UserRole.managingDirector:
      case UserRole.barOperationsManager:
        return 'Variance & Accountability Report';
      case UserRole.inventoryAuditor:
        return 'Main Store Blind Audit';
      case UserRole.waiterFloorStaff:
        return 'Mobile Order Entry';
      case UserRole.frontBarBartender:
        return 'Bartender Display System';
      case UserRole.mainStoreManager:
        return 'Inventory & Stock Transfers';
      default:
        return 'Bar Stock Control';
    }
  }

  String _getSubtitleForRole(UserRole role) {
    switch (role) {
      case UserRole.managingDirector:
      case UserRole.barOperationsManager:
        return 'Loss exposure by shift, beverage line, and responsible employee';
      case UserRole.inventoryAuditor:
        return 'Perform a surprise physical count without seeing system balances';
      case UserRole.waiterFloorStaff:
        return 'Capture table orders and fire verified tickets to the bar display';
      case UserRole.frontBarBartender:
        return 'No Ticket, No Pour — dispense only from authorized order tickets';
      case UserRole.mainStoreManager:
        return 'Manage bulk stock and authorize Front Bar replenishment';
      default:
        return 'Strict inventory control and bottle tracking';
    }
  }

  // --- 1. Bar Dashboard (Master Table) ---
  Widget _buildBarDashboard() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadius.radiusLg,
            side: const BorderSide(color: AppColors.borderLight),
          ),
          child: Padding(
            padding: AppSpacing.paddingXl,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Live Bar Dispensing & Inventory Roster',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                    Text(
                      'Oysterbay Lounge · Bar Station 1',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textMuted),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.base),
                MagiqueDataTable<BarProduct>(
                  items: widget.state.barProducts,
                  itemId: (p) => p.id,
                  availablePageSizes: const [10, 20],
                  initialPageSize: 10,
                  searchHint: 'Search bottle name, category...',
                  searchMatcher: (p, q) => p.name.toLowerCase().contains(q) || p.category.toLowerCase().contains(q),
                  columns: [
                    MagiqueTableColumn<BarProduct>(
                      id: 'id',
                      label: 'CODE',
                      sortable: true,
                      comparator: (a, b) => a.id.compareTo(b.id),
                      cellBuilder: (ctx, p) => Text('#${p.id}', style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.primaryBlue)),
                    ),
                    MagiqueTableColumn<BarProduct>(
                      id: 'name',
                      label: 'BEVERAGE NAME',
                      sortable: true,
                      comparator: (a, b) => a.name.compareTo(b.name),
                      cellBuilder: (ctx, p) => Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    MagiqueTableColumn<BarProduct>(
                      id: 'category',
                      label: 'CATEGORY',
                      cellBuilder: (ctx, p) => Text(p.category),
                    ),
                    MagiqueTableColumn<BarProduct>(
                      id: 'frontBar',
                      label: 'BAR STOCK',
                      numeric: true,
                      cellBuilder: (ctx, p) => Text(
                        '${p.frontBarUnits} ${p.unit}',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: p.frontBarUnits < p.minReorderPoint ? AppColors.dangerRed : AppColors.textPrimary,
                        ),
                      ),
                    ),
                    MagiqueTableColumn<BarProduct>(
                      id: 'mainStore',
                      label: 'MAIN STORE',
                      numeric: true,
                      cellBuilder: (ctx, p) => Text('${p.mainStoreUnits} ${p.unit}', style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    MagiqueTableColumn<BarProduct>(
                      id: 'price',
                      label: 'UNIT PRICE',
                      numeric: true,
                      cellBuilder: (ctx, p) => Text(formatTzs(p.priceTzs), style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // --- 2. Approval Inbox ---
  Widget _buildApprovalInbox() {
    final pending = _restockRequests.where((r) => r.status == 'Pending').toList();
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.radiusLg,
        side: const BorderSide(color: AppColors.borderLight),
      ),
      child: Padding(
        padding: AppSpacing.paddingXl,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Pending Store-to-Bar Restock Authorizations', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: AppSpacing.sm),
            if (pending.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(
                  child: Column(
                    children: [
                      Icon(Icons.check_circle_outline_rounded, size: 40, color: AppColors.successGreen),
                      SizedBox(height: 8),
                      Text('All restock requests cleared and verified!', style: TextStyle(fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
              )
            else
              for (final r in pending)
                Container(
                  padding: AppSpacing.paddingBase,
                  margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: AppColors.subtleSurface,
                    borderRadius: AppRadius.radiusMd,
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${r.productName} · ${r.requestedUnits} Bottles', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
                          Text('Requested by ${r.requesterName} (${r.sourceDepartment})', style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                        ],
                      ),
                      Row(
                        children: [
                          ElevatedButton(
                            onPressed: () => _approveRestock(r.id),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.successGreen,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            ),
                            child: const Text('Approve & Issue'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }

  // --- 3. Variance Report ---
  Widget _buildVarianceReport() {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.radiusLg,
        side: const BorderSide(color: AppColors.borderLight),
      ),
      child: Padding(
        padding: AppSpacing.paddingXl,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Shift Variance & Loss Exposure Report', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: AppSpacing.sm),
            MagiqueDataTable<_ShiftVarianceEntry>(
              items: _variances,
              itemId: (v) => v.id,
              searchHint: 'Search shift, product, manager...',
              searchMatcher: (v, q) => v.productName.toLowerCase().contains(q) || v.shiftId.toLowerCase().contains(q),
              columns: [
                MagiqueTableColumn<_ShiftVarianceEntry>(
                  id: 'shift',
                  label: 'SHIFT ID',
                  cellBuilder: (ctx, v) => Text(v.shiftId, style: const TextStyle(fontWeight: FontWeight.w800)),
                ),
                MagiqueTableColumn<_ShiftVarianceEntry>(
                  id: 'product',
                  label: 'PRODUCT',
                  cellBuilder: (ctx, v) => Text(v.productName, style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
                MagiqueTableColumn<_ShiftVarianceEntry>(
                  id: 'variance',
                  label: 'DISCREPANCY',
                  numeric: true,
                  cellBuilder: (ctx, v) => Text(
                    '${v.varianceUnits > 0 ? "+" : ""}${v.varianceUnits} btl',
                    style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.dangerRed),
                  ),
                ),
                MagiqueTableColumn<_ShiftVarianceEntry>(
                  id: 'lossTzs',
                  label: 'EXPOSURE (TZS)',
                  numeric: true,
                  cellBuilder: (ctx, v) => Text(formatTzs(v.varianceTzs), style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.dangerRed)),
                ),
                MagiqueTableColumn<_ShiftVarianceEntry>(
                  id: 'staff',
                  label: 'ON-DUTY STAFF',
                  cellBuilder: (ctx, v) => Text(v.responsibleStaff),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // --- 4. Blind Store Audit ---
  Widget _buildBlindStoreAudit() {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.radiusLg,
        side: const BorderSide(color: AppColors.borderLight),
      ),
      child: Padding(
        padding: AppSpacing.paddingXl,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Physical Bottle Blind Stocktake Audit', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: AppSpacing.xxs),
            const Text('Count actual physical bottles without viewing system expected balances to ensure auditor independence.', style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
            const SizedBox(height: AppSpacing.lg),
            for (final p in widget.state.barProducts) ...[
              Container(
                padding: AppSpacing.paddingMd,
                margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.subtleSurface,
                  borderRadius: AppRadius.radiusMd,
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(p.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                          Text('Code: #${p.id} · Category: ${p.category}', style: const TextStyle(color: AppColors.textMuted, fontSize: 11)),
                        ],
                      ),
                    ),
                    Expanded(
                      flex: 1,
                      child: TextField(
                        controller: _auditControllers[p.id],
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          hintText: 'Physical Count',
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            ElevatedButton.icon(
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Blind Store Audit submitted successfully! Variance ledger updated.'),
                    backgroundColor: AppColors.successGreen,
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryBlue,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              ),
              icon: const Icon(Icons.verified_rounded, size: 16),
              label: const Text('Submit Audit to Managing Director'),
            ),
          ],
        ),
      ),
    );
  }
}
