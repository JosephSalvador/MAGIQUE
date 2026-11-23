import 'package:flutter/material.dart';
import '../../core/models/app_models.dart';
import '../../core/state/app_state.dart';
import '../../core/state/invoice_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens/design_tokens.dart';
import '../../core/utils/responsive.dart';
import '../../shared/design_system/magique_ui_components.dart';
import '../../shared/widgets/common_widgets.dart';

import 'views/builder_view.dart';
import 'views/client_database_view.dart';
import 'views/dashboard_view.dart';
import 'views/pipeline_view.dart';

enum InvoiceViewMode {
  pipeline,
  dashboard,
  builder,
  clients,
}

class InvoiceManagementScreen extends StatefulWidget {
  final AppState appState;

  const InvoiceManagementScreen({super.key, required this.appState});

  @override
  State<InvoiceManagementScreen> createState() => _InvoiceManagementScreenState();
}

class _InvoiceManagementScreenState extends State<InvoiceManagementScreen> {
  late final InvoiceState _invoiceState;
  InvoiceViewMode _viewMode = InvoiceViewMode.pipeline;
  String _selectedStatusCardFilter = 'ALL';

  @override
  void initState() {
    super.initState();
    _invoiceState = InvoiceState(widget.appState);
    _invoiceState.addListener(_onStateChanged);
  }

  @override
  void dispose() {
    _invoiceState.removeListener(_onStateChanged);
    _invoiceState.dispose();
    super.dispose();
  }

  void _onStateChanged() {
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final isSwahili = widget.appState.isSwahili;
    final allInvoices = _invoiceState.activeInvoices;
    final totalBilled = allInvoices.fold(0.0, (sum, i) => sum + i.grandTotal);
    final totalOutstanding = _invoiceState.totalOutstandingBalance;
    final totalPaid = _invoiceState.totalRevenuePaid;
    final overdueCount = allInvoices.where((i) => i.isOverdue).length;

    final isWorkflowActive = _viewMode == InvoiceViewMode.builder;

    return SingleChildScrollView(
      padding: Responsive.pagePadding(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header with Context Switcher & Action Toolbar
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: ModulePageHeader(
                  eyebrow: 'CENTRALIZED COMMERCIAL BILLING & AR',
                  title: isSwahili ? 'Usimamizi wa Ankara na Malipo' : 'Commercial Invoicing & Billing',
                  subtitle: isSwahili
                      ? 'Tengeneza ankara rasmi, fuatilia malipo na ankara zilizochelewa'
                      : 'Issue official commercial invoices, track aging balances, and record payments',
                  trailing: _buildContextSwitcher(),
                ),
              ),
              if (!isWorkflowActive)
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  alignment: WrapAlignment.end,
                  children: [
                    ElevatedButton.icon(
                      onPressed: () => setState(() => _viewMode = InvoiceViewMode.builder),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryBlue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      ),
                      icon: const Icon(Icons.add_rounded, size: 16),
                      label: Text(
                        isSwahili ? 'Ankara Mpya' : 'New Invoice',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => setState(() {
                        _viewMode = _viewMode == InvoiceViewMode.clients ? InvoiceViewMode.pipeline : InvoiceViewMode.clients;
                      }),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: _viewMode == InvoiceViewMode.clients ? AppColors.primaryBlueTint : Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                      icon: const Icon(Icons.people_alt_outlined, size: 16, color: AppColors.primaryBlue),
                      label: Text(
                        isSwahili ? 'Wateja' : 'Clients',
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => setState(() {
                        _viewMode = _viewMode == InvoiceViewMode.dashboard ? InvoiceViewMode.pipeline : InvoiceViewMode.dashboard;
                      }),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: _viewMode == InvoiceViewMode.dashboard ? AppColors.purpleTint : Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                      icon: const Icon(Icons.insights_rounded, size: 16, color: AppColors.purpleAccent),
                      label: Text(
                        isSwahili ? 'Uchambuzi' : 'Analytics',
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
                      ),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),

          // If inside a direct workflow (e.g. Builder), show Back affordance
          if (isWorkflowActive) ...[
            Container(
              margin: const EdgeInsets.only(bottom: AppSpacing.md),
              child: Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: () => setState(() => _viewMode = InvoiceViewMode.pipeline),
                    icon: const Icon(Icons.arrow_back_rounded, size: 16),
                    label: Text(
                      isSwahili ? 'Rudi Kwenye Orodha ya Ankara' : 'Back to Invoices',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      backgroundColor: Colors.white,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Text(
                    isSwahili ? 'Kutengeneza Ankara Mpya' : 'Create New Invoice',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                  ),
                ],
              ),
            ),
            InvoiceBuilderView(state: _invoiceState),
          ] else ...[
            // LAYER 2: INTERACTIVE KPI METRIC CARDS STRIP (Click to Filter Table Below)
            MagiqueInteractiveKpiStrip(
              cards: [
                MagiqueInteractiveKpiCard(
                  label: isSwahili ? 'Jumla ya Ankara (Zote)' : 'Total Invoiced Volume',
                  value: formatTzs(totalBilled),
                  subtitle: '${allInvoices.length} invoices registered',
                  icon: Icons.receipt_long_rounded,
                  iconColor: AppColors.primaryBlue,
                  iconBg: AppColors.primaryBlueTint,
                  isSelected: _viewMode == InvoiceViewMode.pipeline && _selectedStatusCardFilter == 'ALL',
                  onTap: () {
                    setState(() {
                      _viewMode = InvoiceViewMode.pipeline;
                      _selectedStatusCardFilter = 'ALL';
                    });
                  },
                ),
                MagiqueInteractiveKpiCard(
                  label: isSwahili ? 'Zinazosubiri Malipo' : 'Outstanding Balance (AR)',
                  value: formatTzs(totalOutstanding),
                  subtitle: isSwahili ? 'Bado hazijalipwa' : 'Sent & awaiting settlement',
                  icon: Icons.pending_actions_rounded,
                  iconColor: AppColors.warningAmber,
                  iconBg: AppColors.warningBg,
                  isSelected: _viewMode == InvoiceViewMode.pipeline && _selectedStatusCardFilter == 'SENT',
                  onTap: () {
                    setState(() {
                      _viewMode = InvoiceViewMode.pipeline;
                      _selectedStatusCardFilter = 'SENT';
                    });
                  },
                ),
                MagiqueInteractiveKpiCard(
                  label: isSwahili ? 'Zilizochelewa (Overdue)' : 'Overdue Invoices',
                  value: '$overdueCount Invoices',
                  subtitle: isSwahili ? 'Zimepitisha tarehe ya kulipa' : 'Action required past due date',
                  icon: Icons.warning_rounded,
                  iconColor: overdueCount > 0 ? AppColors.dangerRed : AppColors.successGreen,
                  iconBg: overdueCount > 0 ? AppColors.dangerBg : AppColors.successGreen.withValues(alpha: 0.1),
                  badgeText: overdueCount > 0 ? '$overdueCount CRITICAL' : null,
                  badgeColor: AppColors.dangerRed,
                  isSelected: _viewMode == InvoiceViewMode.pipeline && _selectedStatusCardFilter == 'OVERDUE',
                  onTap: () {
                    setState(() {
                      _viewMode = InvoiceViewMode.pipeline;
                      _selectedStatusCardFilter = 'OVERDUE';
                    });
                  },
                ),
                MagiqueInteractiveKpiCard(
                  label: isSwahili ? 'Mapato Yaliyopokelewa' : 'Collected Revenue',
                  value: formatTzs(totalPaid),
                  subtitle: isSwahili ? 'Malipo yaliyothibitishwa' : 'Settled & verified in bank/M-Pesa',
                  icon: Icons.verified_rounded,
                  iconColor: AppColors.successGreen,
                  iconBg: AppColors.successGreen.withValues(alpha: 0.1),
                  isSelected: _viewMode == InvoiceViewMode.pipeline && _selectedStatusCardFilter == 'PAID',
                  onTap: () {
                    setState(() {
                      _viewMode = InvoiceViewMode.pipeline;
                      _selectedStatusCardFilter = 'PAID';
                    });
                  },
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),

            // LAYER 3: ACTIVE WORKSPACE (Pipeline with filtered status or Database/Analytics)
            if (_viewMode == InvoiceViewMode.pipeline)
              InvoicePipelineView(
                key: ValueKey('pipeline-$_selectedStatusCardFilter'),
                state: _invoiceState,
                initialStatusFilter: _selectedStatusCardFilter,
              )
            else if (_viewMode == InvoiceViewMode.clients)
              ClientDatabaseView(state: _invoiceState)
            else if (_viewMode == InvoiceViewMode.dashboard)
              InvoiceDashboardView(state: _invoiceState),
          ],
        ],
      ),
    );
  }

  Widget _buildContextSwitcher() {
    if (widget.appState.currentPersona.scope != UserScope.global) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.primaryBlueTint,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.borderLight),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.business, color: AppColors.primaryBlue, size: 14),
            const SizedBox(width: 6),
            Text(
              _invoiceState.activeBusinessUnitName,
              style: const TextStyle(
                color: AppColors.primaryBlue,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String?>(
          value: widget.appState.selectedBusinessUnitId,
          icon: const Icon(Icons.keyboard_arrow_down, size: 16),
          style: const TextStyle(color: AppColors.textPrimary, fontSize: 13, fontWeight: FontWeight.w700),
          hint: const Text('All BUs (Consolidated)'),
          items: [
            ...widget.appState.businessUnits.map((bu) => DropdownMenuItem(
                  value: bu.id,
                  child: Text(bu.name),
                ))
          ],
          onChanged: (val) {
            widget.appState.selectBusinessUnit(val ?? widget.appState.businessUnits.first.id);
          },
        ),
      ),
    );
  }
}
