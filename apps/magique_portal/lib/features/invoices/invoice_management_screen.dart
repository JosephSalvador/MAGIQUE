import 'package:flutter/material.dart';
import 'package:magique_core/core/models/invoice_models.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_core/core/state/invoice_state.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/core/utils/responsive.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';
import 'package:magique_ui/shared/widgets/common_widgets.dart';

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

/// Commercial Invoicing, Corporate KYC & Accounts Receivable (AR) Workspace.
/// Follows the standardized Magique App Layout (identical to Asset Management):
///   Layer 1: ModulePageHeader (Eyebrow, Title, Sync Badge & Primary Action CTA)
///   Layer 2: Interactive 4-Card KPI Status Filter Strip on the Pipeline Registry
///   Layer 3: High-Density MagiqueDataTable / Card Workspace & Dedicated Sub-Screens
///   Layer 4: Slide-Over MagiqueDetailDrawer / Mobile Bottom Sheet Inspector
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
  Invoice? _editingInvoice;
  Invoice? _duplicateFromInvoice;
  ClientProfile? _preselectedClient;

  @override
  void initState() {
    super.initState();
    _invoiceState = InvoiceState(widget.appState);
    _invoiceState.addListener(_onStateChanged);
    _applySubScreenFromState();
  }

  @override
  void didUpdateWidget(covariant InvoiceManagementScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    _applySubScreenFromState();
  }

  void _applySubScreenFromState() {
    switch (widget.appState.subScreenIndex) {
      case 0:
        _viewMode = InvoiceViewMode.pipeline;
        _selectedStatusCardFilter = 'ALL';
        break;
      case 1:
        _viewMode = InvoiceViewMode.pipeline;
        _selectedStatusCardFilter = 'SENT';
        break;
      case 2:
        _viewMode = InvoiceViewMode.pipeline;
        _selectedStatusCardFilter = 'OVERDUE';
        break;
      case 3:
        _viewMode = InvoiceViewMode.pipeline;
        _selectedStatusCardFilter = 'PAID';
        break;
      case 4:
        _viewMode = InvoiceViewMode.clients;
        break;
      case 5:
        _viewMode = InvoiceViewMode.dashboard;
        break;
      case 6:
        _viewMode = InvoiceViewMode.builder;
        break;
      default:
        _viewMode = InvoiceViewMode.pipeline;
        _selectedStatusCardFilter = 'ALL';
        break;
    }
  }

  @override
  void dispose() {
    _invoiceState.removeListener(_onStateChanged);
    _invoiceState.dispose();
    super.dispose();
  }

  void _onStateChanged() {
    if (mounted) setState(() {});
  }

  void _selectPipelineFilter(String statusFilter, int sidebarSubIndex) {
    if (widget.appState.subScreenIndex != sidebarSubIndex) {
      widget.appState.setSubScreen(sidebarSubIndex);
    }
    setState(() {
      _viewMode = InvoiceViewMode.pipeline;
      _selectedStatusCardFilter = statusFilter;
      _editingInvoice = null;
      _duplicateFromInvoice = null;
      _preselectedClient = null;
    });
  }

  void _openBuilderForEdit(Invoice invoice) {
    widget.appState.setSubScreen(6);
    setState(() {
      _viewMode = InvoiceViewMode.builder;
      _editingInvoice = invoice;
      _duplicateFromInvoice = null;
      _preselectedClient = null;
    });
  }

  void _openBuilderForDuplicate(Invoice invoice) {
    widget.appState.setSubScreen(6);
    setState(() {
      _viewMode = InvoiceViewMode.builder;
      _editingInvoice = null;
      _duplicateFromInvoice = invoice;
      _preselectedClient = null;
    });
  }

  void _openBuilderForClient(ClientProfile client) {
    widget.appState.setSubScreen(6);
    setState(() {
      _viewMode = InvoiceViewMode.builder;
      _editingInvoice = null;
      _duplicateFromInvoice = null;
      _preselectedClient = client;
    });
  }

  Widget _buildStatusSyncPill(bool sw) {
    final syncing = _invoiceState.isSyncing;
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
              color: syncing ? AppColors.warningAmber : AppColors.successGreen,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            syncing
                ? (sw ? 'Inasawazisha...' : 'Syncing...')
                : (sw ? 'Mkondoni' : 'Live Sync'),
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

  Widget _buildPipelineKpiStrip(bool sw) {
    final invoices = _invoiceState.activeInvoices.where((i) => i.status != InvoiceStatus.cancelled).toList();
    final totalBilled = invoices
        .where((i) => i.isReceivable)
        .fold<double>(0.0, (s, i) => s + i.grandTotal);
    final awaiting = invoices.where((i) =>
        i.status == InvoiceStatus.sent ||
        i.status == InvoiceStatus.partiallyPaid ||
        i.status == InvoiceStatus.proForma ||
        i.formattedStatus.toUpperCase() == 'SENT').toList();
    final overdue = invoices.where((i) =>
        i.isOverdue ||
        (i.status == InvoiceStatus.overdue && i.isReceivable) ||
        i.formattedStatus.toUpperCase() == 'OVERDUE').toList();
    final paid = invoices.where((i) => i.status == InvoiceStatus.paid).toList();

    final overdueBalance = overdue.fold<double>(0.0, (s, i) => s + i.balanceDue);

    return MagiqueInteractiveKpiStrip(
      cards: [
        MagiqueInteractiveKpiCard(
          label: sw ? 'Jumla ya Ankara' : 'All Invoices',
          value: '${invoices.length}',
          subtitle: formatTzs(totalBilled),
          icon: Icons.receipt_long_rounded,
          iconColor: AppColors.primaryBlue,
          iconBg: AppColors.primaryBlueTint,
          isSelected: _selectedStatusCardFilter == 'ALL',
          onTap: () => _selectPipelineFilter('ALL', 0),
        ),
        MagiqueInteractiveKpiCard(
          label: sw ? 'Zinasubiri Malipo' : 'Awaiting Payment',
          value: '${awaiting.length}',
          subtitle: formatTzs(_invoiceState.totalOutstandingBalance),
          icon: Icons.schedule_send_outlined,
          iconColor: AppColors.warningAmber,
          iconBg: AppColors.warningBg,
          isSelected: _selectedStatusCardFilter == 'SENT',
          onTap: () => _selectPipelineFilter(
            _selectedStatusCardFilter == 'SENT' ? 'ALL' : 'SENT',
            _selectedStatusCardFilter == 'SENT' ? 0 : 1,
          ),
        ),
        MagiqueInteractiveKpiCard(
          label: sw ? 'Zilizochelewa (Overdue)' : 'Overdue Alerts',
          value: '${overdue.length}',
          subtitle: formatTzs(overdueBalance),
          badgeText: overdue.isNotEmpty ? (sw ? 'FUATILIA' : 'ACTION') : null,
          badgeColor: AppColors.dangerRed,
          icon: Icons.warning_amber_rounded,
          iconColor: AppColors.dangerRed,
          iconBg: AppColors.dangerBg,
          isSelected: _selectedStatusCardFilter == 'OVERDUE',
          onTap: () => _selectPipelineFilter(
            _selectedStatusCardFilter == 'OVERDUE' ? 'ALL' : 'OVERDUE',
            _selectedStatusCardFilter == 'OVERDUE' ? 0 : 2,
          ),
        ),
        MagiqueInteractiveKpiCard(
          label: sw ? 'Zilizolipwa (Paid)' : 'Collected & Settled',
          value: '${paid.length}',
          subtitle: formatTzs(_invoiceState.totalRevenuePaid),
          icon: Icons.verified_rounded,
          iconColor: AppColors.successGreen,
          iconBg: AppColors.successBg,
          isSelected: _selectedStatusCardFilter == 'PAID',
          onTap: () => _selectPipelineFilter(
            _selectedStatusCardFilter == 'PAID' ? 'ALL' : 'PAID',
            _selectedStatusCardFilter == 'PAID' ? 0 : 3,
          ),
        ),
      ],
    );
  }

  String _activeTitle(bool sw) {
    switch (_viewMode) {
      case InvoiceViewMode.pipeline:
        switch (_selectedStatusCardFilter) {
          case 'SENT':
            return sw ? 'Ankara Zinazosubiri Malipo' : 'Awaiting Payment Pipeline';
          case 'OVERDUE':
            return sw ? 'Ankara Zilizochelewa (Overdue)' : 'Overdue Receivables Alert Queue';
          case 'PAID':
            return sw ? 'Mapato Yaliyokusanywa (Paid)' : 'Collected Revenue & Settled Ledger';
          default:
            return sw ? 'Daftari Kuu la Ankara & Malipo' : 'Commercial Invoices & AR Pipeline';
        }
      case InvoiceViewMode.clients:
        return sw ? 'Daftari la Wateja wa Kampuni (KYC)' : 'Corporate Client KYC Directory';
      case InvoiceViewMode.dashboard:
        return sw ? 'Uchambuzi wa Mapato & Madeni (AR Aging)' : 'Accounts Receivable Aging & Analytics';
      case InvoiceViewMode.builder:
        return sw ? 'Muundaji wa Ankara Mpya (Hatua kwa Hatua)' : 'Commercial Invoice & Pro-Forma Builder';
    }
  }

  String _activeSubtitle(bool sw) {
    switch (_viewMode) {
      case InvoiceViewMode.pipeline:
        return sw
            ? 'Bofya ankara yoyote kufungua Paneli ya Kulia ya ukaguzi, kurekodi malipo, au kuchapa PDF / ESC-POS.'
            : 'Click any invoice row to inspect line items in the Right Panel, record payments, or print PDF / ESC-POS.';
      case InvoiceViewMode.clients:
        return sw
            ? 'Taarifa za TIN/VRN za wateja, anwani za malipo, na taarifa za akaunti za siku 90 (Statement of Account).'
            : 'Corporate TIN/VRN profiles, billing addresses, and 90-day Statement of Account (SOA) generation.';
      case InvoiceViewMode.dashboard:
        return sw
            ? 'Mchanganuo wa umri wa madeni (0–90+ siku) na wateja wenye salio kubwa linalodaiwa.'
            : 'Receivables aging distribution (Current to 90+ days) and top collection priorities.';
      case InvoiceViewMode.builder:
        return sw
            ? 'Tengeneza Pro-Forma au Tax Invoice rasmi katika hatua 3 safi pamoja na msomaji wa Barcode.'
            : 'Draft a Pro-Forma quote or issue a locked Tax Invoice in 3 minimalist classic steps.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.appState.isSwahili;
    final isBuilderActive = _viewMode == InvoiceViewMode.builder;

    return SingleChildScrollView(
      padding: Responsive.pagePadding(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // LAYER 1: STANDARDIZED MODULE PAGE HEADER (Matches Asset Management Shell)
          ModulePageHeader(
            eyebrow: sw
                ? 'ANKARA & MALIPO · ${_invoiceState.activeBusinessUnitName}'
                : 'CORPORATE BILLING & AR · ${_invoiceState.activeBusinessUnitName}',
            title: _activeTitle(sw),
            subtitle: _activeSubtitle(sw),
            trailing: _buildStatusSyncPill(sw),
            actions: [
              OutlinedButton.icon(
                onPressed: _invoiceState.isSyncing ? null : () => _invoiceState.syncLiveInvoicesFromApi(),
                icon: const Icon(Icons.sync_rounded, size: 16),
                label: Text(
                  sw ? 'Sasisha' : 'Refresh',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                ),
                style: OutlinedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppColors.textPrimary,
                  side: const BorderSide(color: AppColors.borderLight),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
              ),
              if (isBuilderActive)
                OutlinedButton.icon(
                  onPressed: () => _selectPipelineFilter('ALL', 0),
                  icon: const Icon(Icons.arrow_back_rounded, size: 16),
                  label: Text(
                    sw ? 'Rudi Kwenye Ankara' : 'Back to Invoices',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                  ),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: AppColors.textPrimary,
                    side: const BorderSide(color: AppColors.borderLight),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  ),
                )
              else
                ElevatedButton.icon(
                  onPressed: () {
                    widget.appState.setSubScreen(6);
                    setState(() {
                      _viewMode = InvoiceViewMode.builder;
                      _editingInvoice = null;
                      _duplicateFromInvoice = null;
                      _preselectedClient = null;
                    });
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryBlue,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                    shape: RoundedRectangleBorder(borderRadius: AppRadius.radiusMd),
                  ),
                  icon: const Icon(Icons.add_rounded, size: 17),
                  label: Text(
                    sw ? 'Ankara Mpya' : 'New Invoice',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                  ),
                ),
            ],
          ),

          // LAYER 2: INTERACTIVE 4-CARD STATUS KPI STRIP (Only on Pipeline Directory — Click to filter table)
          if (_viewMode == InvoiceViewMode.pipeline) ...[
            _buildPipelineKpiStrip(sw),
            const SizedBox(height: AppSpacing.base),
          ],

          // LAYER 3: STANDALONE ACTIVE WORKSPACE
          if (isBuilderActive)
            InvoiceBuilderView(
              state: _invoiceState,
              editingInvoice: _editingInvoice,
              duplicateFromInvoice: _duplicateFromInvoice,
              preselectedClient: _preselectedClient,
              onInvoiceCreated: () => _selectPipelineFilter('ALL', 0),
            )
          else if (_viewMode == InvoiceViewMode.pipeline)
            InvoicePipelineView(
              key: ValueKey('pipeline-$_selectedStatusCardFilter'),
              state: _invoiceState,
              initialStatusFilter: _selectedStatusCardFilter,
              onFilterChanged: (newStatus) {
                setState(() => _selectedStatusCardFilter = newStatus);
              },
              onEditInvoice: _openBuilderForEdit,
              onDuplicateInvoice: _openBuilderForDuplicate,
            )
          else if (_viewMode == InvoiceViewMode.clients)
            ClientDatabaseView(
              state: _invoiceState,
              onCreateInvoiceForClient: _openBuilderForClient,
            )
          else if (_viewMode == InvoiceViewMode.dashboard)
            InvoiceDashboardView(state: _invoiceState),
        ],
      ),
    );
  }
}
