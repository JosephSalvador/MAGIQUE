import 'package:flutter/material.dart';
import '../../core/models/app_models.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/responsive.dart';
import '../../shared/widgets/common_widgets.dart';

class InvoiceManagementScreen extends StatefulWidget {
  final AppState state;

  const InvoiceManagementScreen({super.key, required this.state});

  @override
  State<InvoiceManagementScreen> createState() => _InvoiceManagementScreenState();
}

class _InvoiceManagementScreenState extends State<InvoiceManagementScreen> {
  // Invoice Builder State
  String _selectedClient = 'Kibo Financial Services Ltd.';
  final TextEditingController _tinController = TextEditingController(text: '124-665-902');
  final TextEditingController _addressController = TextEditingController(
    text: '5th Floor, Acacia Estate, 84 Garden Avenue, Dar es Salaam, Tanzania',
  );

  final List<InvoiceLineItem> _builderItems = [
    InvoiceLineItem(
      description: 'Corporate brand film production',
      quantity: 1,
      unitPriceTzs: 8500000,
      applyVat: true,
    ),
    InvoiceLineItem(
      description: 'Post-production & color grading',
      quantity: 1,
      unitPriceTzs: 2800000,
      applyVat: true,
    ),
    InvoiceLineItem(
      description: 'Studio equipment rental — 3 days',
      quantity: 3,
      unitPriceTzs: 650000,
      applyVat: false,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final role = widget.state.currentRole;

    List<String> screenTabs = [];
    if (role == UserRole.accountantBilling) {
      screenTabs = [
        'Financial Dashboard',
        'Invoice Pipeline',
        'Invoice Builder',
        'Client Database',
        'Document Preview',
        'Register Payment',
      ];
    } else {
      screenTabs = ['Financial Dashboard', 'Invoice Pipeline', 'Document Preview'];
    }

    final currentIndex = widget.state.subScreenIndex.clamp(0, screenTabs.length - 1);

    return SingleChildScrollView(
      padding: Responsive.pagePadding(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          ModulePageHeader(
            eyebrow: 'CENTRALIZED BILLING & AR',
            title: 'Invoice Management',
            subtitle: 'Create compliant invoices, monitor aging, and register client payments',
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.lock_outline, color: AppColors.primaryBlue, size: 14),
                  SizedBox(width: 6),
                  Text(
                    'INV-2026-088 · Auto-generated & Locked',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Sub-screen Navigation Tabs
          ModuleScreensBar(
            screens: screenTabs,
            selectedIndex: currentIndex,
            onSelected: (idx) => widget.state.setSubScreen(idx),
          ),

          // Active Sub-Screen View
          _buildCurrentView(screenTabs[currentIndex]),
        ],
      ),
    );
  }

  Widget _buildCurrentView(String screenName) {
    switch (screenName) {
      case 'Financial Dashboard':
        return _buildFinancialDashboard();
      case 'Invoice Pipeline':
        return _buildInvoicePipelineKanban();
      case 'Invoice Builder':
        return _buildInvoiceBuilder();
      case 'Document Preview':
        return _buildDocumentPreview();
      default:
        return _buildFinancialDashboard();
    }
  }

  // --- 1. Financial Dashboard ---
  Widget _buildFinancialDashboard() {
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
              icon: Icons.receipt_long_outlined,
              iconColor: AppColors.primaryBlue,
              iconBg: AppColors.primaryBlueTint,
              label: 'Total Receivable',
              value: 'TZS 31.2M',
              subtitle: '8 open invoices',
            ),
            KpiMetricCard(
              icon: Icons.trending_up_rounded,
              iconColor: AppColors.tealAccent,
              iconBg: AppColors.tealTint,
              label: 'Monthly Revenue',
              value: 'TZS 86.4M',
              subtitle: '+12.6% vs February',
              subtitleColor: AppColors.successGreen,
            ),
            KpiMetricCard(
              icon: Icons.error_outline_rounded,
              iconColor: AppColors.dangerRed,
              iconBg: AppColors.dangerBg,
              label: 'Overdue Balances',
              value: 'TZS 14.8M',
              subtitle: '3 invoices overdue',
              subtitleColor: AppColors.dangerRed,
            ),
            KpiMetricCard(
              icon: Icons.edit_note_rounded,
              iconColor: AppColors.warningAmber,
              iconBg: AppColors.warningBg,
              label: 'Draft Value',
              value: 'TZS 9.6M',
              subtitle: '4 invoices not yet sent',
            ),
          ],
        ),
        const SizedBox(height: 20),

        // Accounts Receivable Aging & Largest Clients
        ResponsiveGrid(
          desktopColumns: 2,
          tabletColumns: 1,
          mobileColumns: 1,
          spacing: 16,
          runSpacing: 16,
          children: [
            // AR Aging Matrix
            Card(
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Accounts Receivable Aging',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Outstanding balances grouped by age',
                      style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                    ),
                    const SizedBox(height: 18),
                    _buildAgingBar('Current', 'TZS 12.4M', 40, AppColors.successGreen),
                    const SizedBox(height: 12),
                    _buildAgingBar('1–30 days', 'TZS 4.0M', 13, AppColors.primaryBlue),
                    const SizedBox(height: 12),
                    _buildAgingBar('31–60 days', 'TZS 6.8M', 22, AppColors.warningAmber),
                    const SizedBox(height: 12),
                    _buildAgingBar('61–90 days', 'TZS 5.1M', 16, AppColors.warningAmber),
                    const SizedBox(height: 12),
                    _buildAgingBar('90+ days', 'TZS 2.9M', 9, AppColors.dangerRed),
                  ],
                ),
              ),
            ),

            // Top Debtor Clients
            Card(
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Largest Outstanding Clients',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Immediate collection priorities',
                      style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                    ),
                    const SizedBox(height: 18),
                    _buildClientDebtorItem(
                      index: '1',
                      name: 'Kibo Financial Services Ltd.',
                      subtitle: '14 days overdue · Commercial brand film shoot',
                      amount: 'TZS 8.4M',
                      isOverdue: true,
                    ),
                    const SizedBox(height: 12),
                    _buildClientDebtorItem(
                      index: '2',
                      name: 'Bahari Logistics Ltd.',
                      subtitle: '42 days overdue · Event live streaming coverage',
                      amount: 'TZS 6.4M',
                      isOverdue: true,
                    ),
                    const SizedBox(height: 12),
                    _buildClientDebtorItem(
                      index: '3',
                      name: 'Serengeti Creative',
                      subtitle: 'Due in 5 days · Equipment dry hire rental',
                      amount: 'TZS 5.8M',
                      isOverdue: false,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 20),

        // Sequential Integrity & Invoices Register Table
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Invoice Sequence Integrity',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Automated numbering prevents deletion and hidden audit gaps',
                          style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.successBg,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.verified_outlined, color: AppColors.successGreen, size: 14),
                          SizedBox(width: 4),
                          Text(
                            'No sequence gaps detected',
                            style: TextStyle(
                              color: AppColors.successGreen,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                for (final inv in widget.state.invoices) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        Text(
                          inv.invoiceNumber,
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            inv.clientName,
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                          ),
                        ),
                        Text(
                          inv.dueDate,
                          style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                        ),
                        const SizedBox(width: 16),
                        Text(
                          formatTzs(inv.totalAmount),
                          style: const TextStyle(
                            color: AppColors.primaryBlue,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(width: 14),
                        StatusBadge(status: inv.status),
                      ],
                    ),
                  ),
                  const Divider(color: AppColors.borderLight, height: 1),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAgingBar(String label, String amount, int pct, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5)),
            Text('$amount ($pct%)', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: pct / 100,
            backgroundColor: AppColors.subtleSurface,
            valueColor: AlwaysStoppedAnimation<Color>(color),
            minHeight: 7,
          ),
        ),
      ],
    );
  }

  Widget _buildClientDebtorItem({
    required String index,
    required String name,
    required String subtitle,
    required String amount,
    required bool isOverdue,
  }) {
    return Row(
      children: [
        CircleAvatar(
          radius: 14,
          backgroundColor: isOverdue ? AppColors.dangerBg : AppColors.primaryBlueTint,
          child: Text(
            index,
            style: TextStyle(
              color: isOverdue ? AppColors.dangerRed : AppColors.primaryBlue,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              Text(subtitle, style: const TextStyle(color: AppColors.textMuted, fontSize: 11.5)),
            ],
          ),
        ),
        Text(
          amount,
          style: TextStyle(
            color: isOverdue ? AppColors.dangerRed : AppColors.textPrimary,
            fontWeight: FontWeight.w800,
            fontSize: 13,
          ),
        ),
      ],
    );
  }

  // --- 2. Invoice Pipeline (Kanban) ---
  Widget _buildInvoicePipelineKanban() {
    final stages = ['Draft', 'Sent', 'Partially Paid', 'Paid', 'Overdue'];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: stages.map((stage) {
          final stageInvoices =
              widget.state.invoices.where((inv) => inv.status.toLowerCase() == stage.toLowerCase()).toList();

          return Container(
            width: 240,
            margin: const EdgeInsets.only(right: 16),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.subtleSurface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      stage.toUpperCase(),
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.9,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${stageInvoices.length}',
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (stageInvoices.isEmpty) ...[
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: Text(
                        'No invoices in this stage',
                        style: TextStyle(color: AppColors.textMuted, fontSize: 11.5),
                      ),
                    ),
                  ),
                ] else ...[
                  for (final inv in stageInvoices) ...[
                    Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              inv.invoiceNumber,
                              style: const TextStyle(color: AppColors.primaryBlue, fontWeight: FontWeight.w800, fontSize: 12),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              inv.clientName,
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              formatTzs(inv.totalAmount),
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                            ),
                            Text(
                              'Due ${inv.dueDate}',
                              style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  // --- 3. Invoice Builder ---
  Widget _buildInvoiceBuilder() {
    double subtotal = 0;
    double vatTotal = 0;
    for (final item in _builderItems) {
      subtotal += item.subtotal;
      vatTotal += item.vatAmount;
    }
    final grandTotal = subtotal + vatTotal;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Client Details
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Text('01', style: TextStyle(color: AppColors.primaryBlue, fontWeight: FontWeight.w800, fontSize: 14)),
                    SizedBox(width: 8),
                    Text('Client Details', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  ],
                ),
                const SizedBox(height: 4),
                const Text('Select a saved corporate client or create a new profile.', style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Client Selection', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 6),
                          DropdownButtonFormField<String>(
                            value: _selectedClient,
                            decoration: const InputDecoration(),
                            items: [
                              'Kibo Financial Services Ltd.',
                              'Serengeti Creative',
                              'Bahari Logistics Ltd.',
                              'Azam Media Group',
                            ].map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                            onChanged: (val) {
                              if (val != null) setState(() => _selectedClient = val);
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      flex: 1,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Client Tax ID (TIN)', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 6),
                          TextField(controller: _tinController),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const Text('Billing Address', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                TextField(controller: _addressController),
              ],
            ),
          ),
        ),

        const SizedBox(height: 18),

        // Line Items
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Text('02', style: TextStyle(color: AppColors.primaryBlue, fontWeight: FontWeight.w800, fontSize: 14)),
                    SizedBox(width: 8),
                    Text('Line Items', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  ],
                ),
                const SizedBox(height: 4),
                const Text('Add products or services with automatic 18% Tanzania VAT computation.', style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
                const SizedBox(height: 16),
                ..._builderItems.map((item) {
                  return Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: Text(item.description, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                            ),
                            Expanded(
                              flex: 1,
                              child: Text('${item.quantity} units', style: const TextStyle(color: AppColors.textSecondary, fontSize: 12.5)),
                            ),
                            Expanded(
                              flex: 2,
                              child: Text(formatTzs(item.unitPriceTzs), style: const TextStyle(color: AppColors.textSecondary, fontSize: 12.5)),
                            ),
                            Expanded(
                              flex: 1,
                              child: Row(
                                children: [
                                  Checkbox(
                                    value: item.applyVat,
                                    activeColor: AppColors.primaryBlue,
                                    onChanged: (val) {
                                      setState(() => item.applyVat = val ?? false);
                                    },
                                  ),
                                  const Text('18% VAT', style: TextStyle(fontSize: 11.5)),
                                ],
                              ),
                            ),
                            Expanded(
                              flex: 2,
                              child: Text(
                                formatTzs(item.total),
                                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                                textAlign: TextAlign.right,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Divider(color: AppColors.borderLight, height: 1),
                    ],
                  );
                }),
                const SizedBox(height: 20),

                // Calculation Summary
                Align(
                  alignment: Alignment.centerRight,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 320),
                    child: Column(
                      children: [
                        _buildTotalRow('Subtotal', formatTzs(subtotal)),
                        const SizedBox(height: 6),
                        _buildTotalRow('VAT (18%)', formatTzs(vatTotal)),
                        const SizedBox(height: 6),
                        const Divider(color: AppColors.borderLight),
                        const SizedBox(height: 6),
                        _buildTotalRow('Grand Total Due', formatTzs(grandTotal), isBold: true),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton(
                      onPressed: () {},
                      child: const Text('Save as Draft'),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton(
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Immutable invoice INV-2026-088 generated and locked!'),
                            backgroundColor: AppColors.successGreen,
                          ),
                        );
                      },
                      child: const Row(
                        children: [
                          Icon(Icons.lock_outline, size: 16),
                          SizedBox(width: 6),
                          Text('Generate Locked PDF'),
                        ],
                      ),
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

  Widget _buildTotalRow(String label, String value, {bool isBold = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            color: isBold ? AppColors.textPrimary : AppColors.textSecondary,
            fontSize: isBold ? 14 : 12.5,
            fontWeight: isBold ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: isBold ? AppColors.primaryBlue : AppColors.textPrimary,
            fontSize: isBold ? 16 : 13,
            fontWeight: isBold ? FontWeight.w800 : FontWeight.w700,
          ),
        ),
      ],
    );
  }

  // --- 4. Document Preview (Official A4 Sheet) ---
  Widget _buildDocumentPreview() {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Card(
          elevation: 2,
          color: Colors.white,
          child: Padding(
            padding: const EdgeInsets.all(36),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Invoice Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const MagiqueLogoBadge(size: 44, isDark: false),
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'INVOICE',
                          style: TextStyle(
                            color: AppColors.primaryBlue,
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.5,
                          ),
                        ),
                        Text(
                          'INV-2026-088',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'Issue date: 18 March 2026',
                          style: TextStyle(color: AppColors.textMuted, fontSize: 11.5),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                const Divider(color: AppColors.primaryBlue, thickness: 2),
                const SizedBox(height: 20),

                // From / Bill To
                const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('FROM', style: TextStyle(color: AppColors.textMuted, fontSize: 10, fontWeight: FontWeight.w800)),
                          SizedBox(height: 4),
                          Text('Magical Network (Magique Group Ltd.)', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                          Text('Mikocheni, Industrial Way Road, Suredi Street', style: TextStyle(color: AppColors.textSecondary, fontSize: 11.5)),
                          Text('Dar es Salaam, Tanzania', style: TextStyle(color: AppColors.textSecondary, fontSize: 11.5)),
                          Text('TIN: 145-882-901 · VRN: 40-228193-X', style: TextStyle(color: AppColors.textSecondary, fontSize: 11.5)),
                          Text('info@magicalnetwork.co.tz · +255 686 430 127', style: TextStyle(color: AppColors.primaryBlue, fontSize: 11.5)),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('BILL TO', style: TextStyle(color: AppColors.textMuted, fontSize: 10, fontWeight: FontWeight.w800)),
                          SizedBox(height: 4),
                          Text('Kibo Financial Services Ltd.', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                          Text('5th Floor, Acacia Estate', style: TextStyle(color: AppColors.textSecondary, fontSize: 11.5)),
                          Text('84 Garden Avenue, Dar es Salaam', style: TextStyle(color: AppColors.textSecondary, fontSize: 11.5)),
                          Text('TIN: 124-665-902', style: TextStyle(color: AppColors.textSecondary, fontSize: 11.5)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 28),

                // Dark Navy Table Header
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  color: AppColors.sidebarBg,
                  child: const Row(
                    children: [
                      Expanded(flex: 4, child: Text('DESCRIPTION', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800))),
                      Expanded(flex: 1, child: Text('QTY', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800))),
                      Expanded(flex: 2, child: Text('UNIT PRICE', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800))),
                      Expanded(flex: 2, child: Text('TOTAL', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800), textAlign: TextAlign.right)),
                    ],
                  ),
                ),

                // Table Items
                _buildA4ItemRow('Corporate brand film production', 1, 8500000),
                _buildA4ItemRow('Post-production & color grading', 1, 2800000),
                _buildA4ItemRow('Studio equipment rental — 3 days', 3, 650000),

                const SizedBox(height: 20),

                // Summary
                Align(
                  alignment: Alignment.centerRight,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 280),
                    child: Column(
                      children: [
                        _buildTotalRow('Subtotal', 'TZS 13,250,000'),
                        const SizedBox(height: 4),
                        _buildTotalRow('VAT (18%)', 'TZS 2,034,000'),
                        const SizedBox(height: 6),
                        const Divider(color: AppColors.borderLight),
                        const SizedBox(height: 6),
                        _buildTotalRow('GRAND TOTAL', 'TZS 15,284,000', isBold: true),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 28),

                // Payment Terms & Banking
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.subtleSurface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('PAYMENT DETAILS', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 10.5, color: AppColors.textMuted)),
                            SizedBox(height: 4),
                            Text('NMB Bank · Account 20110044819', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                            Text('CRDB Bank · Account 0150293812000', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                            Text('Lipa Kwa M-Pesa Merchant: 592819', style: TextStyle(color: AppColors.textSecondary, fontSize: 11.5)),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('PAYMENT TERMS', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 10.5, color: AppColors.textMuted)),
                            SizedBox(height: 4),
                            Text('Payment due within 30 days.', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                            Text('Thank you for partnering with Magique Group.', style: TextStyle(color: AppColors.textSecondary, fontSize: 11.5)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildA4ItemRow(String desc, int qty, double price) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.borderLight, width: 1)),
      ),
      child: Row(
        children: [
          Expanded(flex: 4, child: Text(desc, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5))),
          Expanded(flex: 1, child: Text('$qty', style: const TextStyle(fontSize: 12))),
          Expanded(flex: 2, child: Text(formatTzs(price), style: const TextStyle(fontSize: 12))),
          Expanded(
            flex: 2,
            child: Text(formatTzs(qty * price), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12), textAlign: TextAlign.right),
          ),
        ],
      ),
    );
  }
}
