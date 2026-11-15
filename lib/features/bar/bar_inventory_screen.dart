import 'package:flutter/material.dart';
import '../../core/models/app_models.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/responsive.dart';
import '../../shared/widgets/common_widgets.dart';

class BarInventoryScreen extends StatefulWidget {
  final AppState state;

  const BarInventoryScreen({super.key, required this.state});

  @override
  State<BarInventoryScreen> createState() => _BarInventoryScreenState();
}

class _BarInventoryScreenState extends State<BarInventoryScreen> {
  // Waiter Order Entry
  String _selectedTable = 'Table 4';
  final List<String> _currentOrderItems = [];

  // Blind Audit inputs
  final Map<String, TextEditingController> _auditControllers = {};

  @override
  void initState() {
    super.initState();
    for (var prod in widget.state.barProducts) {
      _auditControllers[prod.id] = TextEditingController();
    }
  }

  @override
  Widget build(BuildContext context) {
    final role = widget.state.currentRole;

    List<String> screenTabs = [];
    if (role == UserRole.managingDirector || role == UserRole.barOperationsManager) {
      screenTabs = ['Bar Dashboard', 'Approval Inbox', 'Variance Report', 'Store Audit'];
    } else if (role == UserRole.inventoryAuditor) {
      screenTabs = ['Main Store Audit'];
    } else if (role == UserRole.waiterFloorStaff) {
      screenTabs = ['Take Order', 'Close Bill'];
    } else if (role == UserRole.frontBarBartender) {
      screenTabs = ['Bar Ticket Display', 'Request Restock', 'Report Breakage', 'Shift Handover'];
    } else if (role == UserRole.mainStoreManager) {
      screenTabs = ['Main Store', 'New GRN', 'Restock Fulfillment'];
    } else {
      screenTabs = ['Bar Dashboard', 'Variance Report'];
    }

    final currentIndex = widget.state.subScreenIndex.clamp(0, screenTabs.length - 1);

    return SingleChildScrollView(
      padding: Responsive.pagePadding(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          ModulePageHeader(
            eyebrow: _getEyebrowForRole(role),
            title: _getTitleForRole(role),
            subtitle: _getSubtitleForRole(role),
          ),

          // Sub-screen Navigation Tabs
          ModuleScreensBar(
            screens: screenTabs,
            selectedIndex: currentIndex,
            onSelected: (idx) => widget.state.setSubScreen(idx),
          ),

          // Active Sub-Screen View
          _buildCurrentView(role, screenTabs[currentIndex]),
        ],
      ),
    );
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

  Widget _buildCurrentView(UserRole role, String screenName) {
    switch (screenName) {
      case 'Bar Dashboard':
        return _buildBarDashboard();
      case 'Approval Inbox':
        return _buildApprovalInbox();
      case 'Variance Report':
        return _buildVarianceReport();
      case 'Store Audit':
      case 'Main Store Audit':
        return _buildBlindStoreAudit();
      case 'Take Order':
        return _buildWaiterMobilePos();
      case 'Bar Ticket Display':
        return _buildBartenderDisplayQueue();
      case 'Main Store':
        return _buildMainStoreOverview();
      default:
        return _buildBarDashboard();
    }
  }

  // --- 1. Bar Dashboard ---
  Widget _buildBarDashboard() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ResponsiveGrid(
          desktopColumns: 4,
          tabletColumns: 2,
          mobileColumns: 1,
          spacing: 16,
          runSpacing: 16,
          children: [
            KpiMetricCard(
              icon: Icons.payments_outlined,
              iconColor: AppColors.tealAccent,
              iconBg: AppColors.tealTint,
              label: 'Bar Sales Today',
              value: 'TZS 8.64M',
              subtitle: '+14.2% vs last Wednesday',
              subtitleColor: AppColors.successGreen,
            ),
            KpiMetricCard(
              icon: Icons.warehouse_outlined,
              iconColor: AppColors.primaryBlue,
              iconBg: AppColors.primaryBlueTint,
              label: 'Main Store Value',
              value: 'TZS 74.2M',
              subtitle: '2,846 total units',
            ),
            KpiMetricCard(
              icon: Icons.local_bar_outlined,
              iconColor: AppColors.purpleAccent,
              iconBg: AppColors.purpleTint,
              label: 'Front Bar Value',
              value: 'TZS 12.8M',
              subtitle: '184 sellable units',
            ),
            KpiMetricCard(
              icon: Icons.warning_amber_rounded,
              iconColor: AppColors.dangerRed,
              iconBg: AppColors.dangerBg,
              label: 'Monthly Variance',
              value: 'TZS 1.48M',
              subtitle: '6 flagged shifts',
              subtitleColor: AppColors.dangerRed,
            ),
          ],
        ),
        const SizedBox(height: 20),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Sales Performance',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Daily POS revenue for the current week',
                      style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                SizedBox(
                  height: 140,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      _buildWeeklyBar('Mon', 4.8, 0.55),
                      _buildWeeklyBar('Tue', 6.2, 0.72),
                      _buildWeeklyBar('Wed', 5.4, 0.62),
                      _buildWeeklyBar('Thu', 7.1, 0.82),
                      _buildWeeklyBar('Fri', 5.9, 0.68),
                      _buildWeeklyBar('Sat', 8.6, 1.0, isHighest: true),
                      _buildWeeklyBar('Sun', 6.7, 0.77),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildWeeklyBar(String day, double amountM, double ratio, {bool isHighest = false}) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Text(
          '${amountM}M',
          style: TextStyle(
            color: isHighest ? AppColors.tealAccent : AppColors.textSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          width: 34,
          height: 90 * ratio,
          decoration: BoxDecoration(
            color: isHighest ? AppColors.tealAccent : AppColors.primaryBlue.withOpacity(0.8),
            borderRadius: BorderRadius.circular(6),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          day,
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  // --- 2. Approval Inbox (GRN & Variance Debts) ---
  Widget _buildApprovalInbox() {
    final grns = widget.state.grns;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Director & Manager Approval Inbox',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        const Text(
          'Stock receipts (GRNs) and shift loss debts remain pending until authorized.',
          style: TextStyle(color: AppColors.textMuted, fontSize: 12.5),
        ),
        const SizedBox(height: 16),
        for (final grn in grns) ...[
          Card(
            margin: const EdgeInsets.only(bottom: 14),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: AppColors.primaryBlueTint,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.receipt_outlined, color: AppColors.primaryBlue, size: 20),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              grn.grnCode,
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                            ),
                            const SizedBox(width: 8),
                            StatusBadge(status: grn.status),
                          ],
                        ),
                        Text(
                          'Supplier: ${grn.supplier} · ${grn.units} units',
                          style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                        ),
                        Text(
                          'Value: ${formatTzs(grn.totalValueTzs)}',
                          style: const TextStyle(
                            color: AppColors.primaryBlue,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (grn.status == 'Pending') ...[
                    ElevatedButton(
                      onPressed: () => widget.state.approveGrn(grn.id),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.successGreen,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      ),
                      child: const Text('Approve', style: TextStyle(fontSize: 12)),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: () => widget.state.rejectGrn(grn.id),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.dangerRed,
                        side: const BorderSide(color: AppColors.dangerRed),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      ),
                      child: const Text('Reject', style: TextStyle(fontSize: 12)),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  // --- 3. Blind Store Audit (Auditor Persona) ---
  Widget _buildBlindStoreAudit() {
    return ResponsiveGrid(
      desktopColumns: 3,
      tabletColumns: 1,
      mobileColumns: 1,
      spacing: 20,
      runSpacing: 20,
      children: [
        // Left 2 cols (or main column): Blind item count list
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.tealTint,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.tealAccent.withOpacity(0.3)),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.lock_clock_outlined, color: AppColors.tealAccent, size: 20),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Surprise Main Store Audit: System balances are hidden until your independent count is locked.',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Independent Physical Count',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Count sealed bottles without Store Keeper assistance. AUDIT: AUD-2026-009',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                ),
                const SizedBox(height: 16),
                ...widget.state.barProducts.asMap().entries.map((entry) {
                  final i = entry.key;
                  final prod = entry.value;
                  return Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          children: [
                            Text(
                              '0${i + 1}',
                              style: const TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Icon(Icons.wine_bar_outlined, color: AppColors.warningAmber, size: 18),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    prod.name,
                                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                                  ),
                                  Text(
                                    '${prod.category} · ${prod.unit}',
                                    style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(
                              width: 90,
                              child: TextField(
                                controller: _auditControllers[prod.id],
                                keyboardType: TextInputType.number,
                                textAlign: TextAlign.center,
                                decoration: const InputDecoration(
                                  hintText: 'Count',
                                  isDense: true,
                                  contentPadding: EdgeInsets.symmetric(vertical: 8),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Divider(color: AppColors.borderLight, height: 1),
                    ],
                  );
                }),
              ],
            ),
          ),
        ),

        // Right 1 col: Auditor Control Panel
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'AUDITOR CONTROL',
                  style: TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Expected balances hidden',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Submit only after physically counting every listed product.',
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                ),
                const SizedBox(height: 24),

                _buildMaskedAuditRow(
                  label: 'System Main Store Value',
                  revealedText: 'TZS 74,200,000',
                  isRevealed: widget.state.isBlindAuditRevealed,
                ),
                const SizedBox(height: 14),
                _buildMaskedAuditRow(
                  label: 'Audit Variance',
                  revealedText: '− TZS 140,000 (2 BTL)',
                  isRevealed: widget.state.isBlindAuditRevealed,
                  color: AppColors.dangerRed,
                ),
                const SizedBox(height: 24),

                ElevatedButton(
                  onPressed: () {
                    widget.state.revealBlindAudit();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Audit locked! System balances and variance revealed.'),
                        backgroundColor: AppColors.successGreen,
                      ),
                    );
                  },
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.lock_rounded, size: 16),
                      SizedBox(width: 8),
                      Text('Lock & Reconcile Audit'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMaskedAuditRow({
    required String label,
    required String revealedText,
    required bool isRevealed,
    Color? color,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: AppColors.textMuted, fontSize: 11, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(
          isRevealed ? revealedText : 'TZS •••••••••',
          style: TextStyle(
            color: color ?? AppColors.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }

  // --- 4. Waiter Mobile POS (Take Order) ---
  Widget _buildWaiterMobilePos() {
    return ResponsiveGrid(
      desktopColumns: 3,
      tabletColumns: 1,
      mobileColumns: 1,
      spacing: 20,
      runSpacing: 20,
      children: [
        // Menu Catalog (2 cols on desktop)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Waiter Mobile POS',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                    Text(
                      'Floor shift · ${widget.state.currentPersona.name}',
                      style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Table Selector
                Row(
                  children: [
                    const Text('Serving Table:', style: TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(width: 12),
                    DropdownButton<String>(
                      value: _selectedTable,
                      items: ['Table 1', 'Table 2', 'Table 4', 'Table 9 (VIP)'].map((t) {
                        return DropdownMenuItem(value: t, child: Text(t));
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) setState(() => _selectedTable = val);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Drink Item List
                for (final prod in widget.state.barProducts) ...[
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AppColors.primaryBlueTint,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.local_bar, color: AppColors.primaryBlue, size: 18),
                    ),
                    title: Text(prod.name, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                    subtitle: Text('${prod.category} · ${formatTzs(prod.priceTzs)}'),
                    trailing: ElevatedButton(
                      onPressed: () {
                        setState(() {
                          _currentOrderItems.add('1x ${prod.name}');
                        });
                      },
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        minimumSize: Size.zero,
                      ),
                      child: const Text('Add +', style: TextStyle(fontSize: 12)),
                    ),
                  ),
                  const Divider(color: AppColors.borderLight, height: 1),
                ],
              ],
            ),
          ),
        ),

        // Active Order Cart (1 col)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Order Cart ($_selectedTable)',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Fires directly to bartender display queue.',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                ),
                const SizedBox(height: 16),
                if (_currentOrderItems.isEmpty) ...[
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: Text(
                        'No items added yet. Click "Add +" on items to the left.',
                        style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ] else ...[
                  for (final item in _currentOrderItems) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          const Icon(Icons.check, size: 14, color: AppColors.successGreen),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              item,
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: _currentOrderItems.isEmpty
                      ? null
                      : () {
                          widget.state.addOrderTicket(_selectedTable, List.from(_currentOrderItems));
                          setState(() {
                            _currentOrderItems.clear();
                          });
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Order ticket fired to the Front Bar queue!'),
                              backgroundColor: AppColors.successGreen,
                            ),
                          );
                        },
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.send_rounded, size: 16),
                      SizedBox(width: 8),
                      Text('Send Ticket to Bar'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // --- 5. Bartender Display Queue (No Ticket No Pour) ---
  Widget _buildBartenderDisplayQueue() {
    final tickets = widget.state.orderTickets;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.primaryBlueTint,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.primaryBlue.withOpacity(0.3)),
          ),
          child: const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: AppColors.primaryBlue, size: 20),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'NO TICKET, NO POUR: Every drink poured must correspond strictly to an authorized waiter ticket below.',
                  style: TextStyle(
                    color: AppColors.primaryBlue,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        ResponsiveGrid(
          desktopColumns: 3,
          tabletColumns: 2,
          mobileColumns: 1,
          spacing: 16,
          runSpacing: 16,
          children: tickets.map((t) {
            return Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          t.tableNumber,
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                        ),
                        Text(
                          t.timeAgo,
                          style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${t.orderCode} · Waiter: ${t.waiterName}',
                      style: const TextStyle(color: AppColors.textSecondary, fontSize: 11.5),
                    ),
                    const SizedBox(height: 12),
                    for (final item in t.items) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Text(
                          '• $item',
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: t.isCompleted ? null : () => widget.state.completeOrderTicket(t.id),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: t.isCompleted ? AppColors.subtleSurface : AppColors.successGreen,
                        foregroundColor: t.isCompleted ? AppColors.textMuted : Colors.white,
                      ),
                      child: Text(t.isCompleted ? 'Dispensed' : 'Mark Dispensed'),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  // --- Fallback screens ---
  Widget _buildVarianceReport() {
    return const Card(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Center(
          child: Column(
            children: [
              Icon(Icons.assessment_outlined, size: 48, color: AppColors.dangerRed),
              SizedBox(height: 12),
              Text(
                'Shift Variance & Loss Exposure',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              SizedBox(height: 6),
              Text(
                'TZS 1.48M total shrinkage tracked across 6 shifts. Individual staff liability records active.',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMainStoreOverview() {
    return const Card(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Center(
          child: Column(
            children: [
              Icon(Icons.warehouse_outlined, size: 48, color: AppColors.primaryBlue),
              SizedBox(height: 12),
              Text(
                'Main Store Warehouse Fulfillment',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              SizedBox(height: 6),
              Text(
                'Validate empty-bottle returns before authorizing liquor transfers to the Front Bar.',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
