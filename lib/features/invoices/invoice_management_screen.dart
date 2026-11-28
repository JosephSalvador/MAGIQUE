import 'package:flutter/material.dart';
import '../../core/models/app_models.dart';
import '../../core/state/app_state.dart';
import '../../core/state/invoice_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/tokens/design_tokens.dart';
import '../../core/utils/responsive.dart';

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
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final isSwahili = widget.appState.isSwahili;
    final isWorkflowActive = _viewMode == InvoiceViewMode.builder;

    return SingleChildScrollView(
      padding: Responsive.pagePadding(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header Actions & Context Switcher
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              _buildContextSwitcher(),
              if (!isWorkflowActive)
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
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
                      onPressed: () {
                        widget.appState.setSubScreen(4);
                        setState(() => _viewMode = _viewMode == InvoiceViewMode.clients ? InvoiceViewMode.pipeline : InvoiceViewMode.clients);
                      },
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
                      onPressed: () {
                        widget.appState.setSubScreen(5);
                        setState(() => _viewMode = _viewMode == InvoiceViewMode.dashboard ? InvoiceViewMode.pipeline : InvoiceViewMode.dashboard);
                      },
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
          const SizedBox(height: AppSpacing.md),

          // If inside a direct workflow (e.g. Builder), show Back affordance
          if (isWorkflowActive) ...[
            Container(
              margin: const EdgeInsets.only(bottom: AppSpacing.md),
              child: Wrap(
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.sm,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  OutlinedButton.icon(
                    onPressed: () {
                      widget.appState.setSubScreen(0);
                      setState(() => _viewMode = InvoiceViewMode.pipeline);
                    },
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
                  Text(
                    isSwahili ? 'Kutengeneza Ankara Mpya' : 'Create New Invoice',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                  ),
                ],
              ),
            ),
            InvoiceBuilderView(state: _invoiceState),
          ] else ...[
            // ACTIVE WORKSPACE (Pipeline with filtered status or Database/Analytics)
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
