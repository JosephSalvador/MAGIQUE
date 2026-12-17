import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:magique_core/core/models/invoice_models.dart';
import 'package:magique_core/core/models/paged_response.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_core/core/services/csv_export_service.dart';
import 'package:magique_hardware/services/industrial_label_service.dart';
import 'package:magique_hardware/services/network_printer_service.dart';
import 'package:magique_core/core/state/invoice_state.dart';
import 'package:magique_core/core/state/server_paged_controller.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';
import 'package:magique_billing_ui/magique_billing_ui.dart';
import 'direct_receipt_print_dialog.dart';
import 'invoice_action_dialogs.dart';
import 'invoice_detail_drawer.dart';

class InvoicePipelineView extends StatefulWidget {
  final InvoiceState state;
  final String? initialStatusFilter;
  final ValueChanged<String>? onFilterChanged;
  final ValueChanged<Invoice>? onEditInvoice;
  final ValueChanged<Invoice>? onDuplicateInvoice;

  const InvoicePipelineView({
    super.key,
    required this.state,
    this.initialStatusFilter,
    this.onFilterChanged,
    this.onEditInvoice,
    this.onDuplicateInvoice,
  });

  @override
  State<InvoicePipelineView> createState() => _InvoicePipelineViewState();
}

class _InvoicePipelineViewState extends State<InvoicePipelineView> {
  late String _statusFilter;
  DocumentType? _docTypeFilter;
  late final ServerPagedController<Invoice> _pagedController;

  bool get _hasLiveAuth =>
      ApiService.authToken != null && ApiService.authToken!.isNotEmpty;

  String? _backendStatusParam() {
    switch (_statusFilter) {
      case 'DRAFT':
        return 'Draft';
      case 'SENT':
        return 'Sent';
      case 'PARTIAL':
        return 'PartiallyPaid';
      case 'PAID':
        return 'Paid';
      case 'OVERDUE':
        return 'Overdue';
      case 'CANCELLED':
        return 'Cancelled';
      default:
        return null;
    }
  }

  String? _backendDocTypeParam() {
    switch (_docTypeFilter) {
      case DocumentType.taxInvoice:
        return 'TaxInvoice';
      case DocumentType.proForma:
        return 'ProForma';
      case DocumentType.quotation:
        return 'Quotation';
      case DocumentType.creditNote:
        return 'CreditNote';
      case DocumentType.deliveryNote:
        return 'DeliveryNote';
      case DocumentType.receipt:
        return 'Receipt';
      default:
        return null;
    }
  }

  @override
  void initState() {
    super.initState();
    _statusFilter = widget.initialStatusFilter ?? 'ALL';
    _pagedController = ServerPagedController<Invoice>(
      initialPageSize: 10,
      initialSortBy: 'createdat',
      initialSortAscending: false,
      fetcher: ({
        required int page,
        required int pageSize,
        required String search,
        String? sortBy,
        required String sortDir,
      }) async {
        final raw = await ApiService.fetchPagedInvoices(
          page: page,
          pageSize: pageSize,
          businessUnitId: widget.state.selectedFilterBusinessUnitId,
          status: _backendStatusParam(),
          documentType: _backendDocTypeParam(),
          search: search,
          sortBy: sortBy,
          sortDir: sortDir,
        );
        if (raw == null) return null;
        return PagedResponse<Invoice>.fromJson(raw, widget.state.invoiceFromApiJson);
      },
    )..addListener(_onPagedUpdated);

    if (_hasLiveAuth) {
      _pagedController.loadPage(page: 1);
    }
  }

  void _onPagedUpdated() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _pagedController.removeListener(_onPagedUpdated);
    _pagedController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant InvoicePipelineView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialStatusFilter != null &&
        widget.initialStatusFilter != oldWidget.initialStatusFilter &&
        widget.initialStatusFilter != _statusFilter) {
      _statusFilter = widget.initialStatusFilter!;
      if (_hasLiveAuth) {
        _pagedController.loadPage(page: 1);
      }
    }
  }

  void _setFilter(String next) {
    setState(() => _statusFilter = next);
    widget.onFilterChanged?.call(next);
    if (_hasLiveAuth) {
      _pagedController.loadPage(page: 1);
    }
  }

  TrafficLightTone _toneForInvoice(Invoice inv) {
    if (inv.status == InvoiceStatus.cancelled ||
        inv.isOverdue ||
        inv.status == InvoiceStatus.overdue) {
      return TrafficLightTone.red;
    }
    if (inv.status == InvoiceStatus.paid ||
        inv.documentType == DocumentType.receipt ||
        inv.documentType == DocumentType.deliveryNote) {
      return TrafficLightTone.green;
    }
    return TrafficLightTone.amber;
  }

  String _statusLabel(Invoice inv, bool sw) {
    switch (inv.formattedStatus) {
      case 'PAID':
        return sw ? 'Imelipwa' : 'Paid';
      case 'OVERDUE':
        return sw ? 'Imechelewa' : 'Overdue';
      case 'PARTIAL':
        return sw ? 'Nusu' : 'Partial';
      case 'SENT':
        return sw ? 'Inasubiri' : 'Waiting';
      case 'DRAFT':
        return sw ? 'Rasimu' : 'Draft';
      case 'CANCELLED':
        return sw ? 'Imefutwa' : 'Void';
      case 'PRO-FORMA':
        return 'Pro-Forma';
      case 'QUOTATION':
        return sw ? 'Nukuu' : 'Quote';
      case 'DISPATCHED':
        return sw ? 'Imetumwa' : 'Sent';
      case 'CREDIT NOTE':
        return 'Credit Note';
      case 'RECEIPT':
        return sw ? 'Risiti' : 'Receipt';
      default:
        return inv.formattedStatus;
    }
  }

  String _filterLabel(String status, bool sw) {
    switch (status) {
      case 'ALL':
        return sw ? 'Zote' : 'All';
      case 'DRAFT':
        return sw ? 'Rasimu' : 'Draft';
      case 'SENT':
        return sw ? 'Zinasubiri' : 'Waiting';
      case 'PARTIAL':
        return sw ? 'Nusu' : 'Partial';
      case 'PAID':
        return sw ? 'Imelipwa' : 'Paid';
      case 'OVERDUE':
        return sw ? 'Imechelewa' : 'Overdue';
      case 'CANCELLED':
        return sw ? 'Imefutwa' : 'Void';
      default:
        return status;
    }
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.state.appState.isSwahili;
    final allInvoices = widget.state.activeInvoices;

    final filteredInvoices = allInvoices.where((inv) {
      if (_docTypeFilter != null && inv.documentType != _docTypeFilter) return false;
      if (_statusFilter == 'ALL') return true;
      if (_statusFilter == 'CANCELLED') {
        return inv.status == InvoiceStatus.cancelled;
      }
      if (inv.status == InvoiceStatus.cancelled) return false;
      if (_statusFilter == 'SENT') {
        return inv.status == InvoiceStatus.sent ||
            inv.status == InvoiceStatus.partiallyPaid ||
            inv.status == InvoiceStatus.proForma ||
            inv.formattedStatus.toUpperCase() == 'SENT';
      }
      if (_statusFilter == 'OVERDUE') {
        return inv.status == InvoiceStatus.overdue ||
            inv.isOverdue ||
            inv.formattedStatus.toUpperCase() == 'OVERDUE';
      }
      return inv.formattedStatus.toUpperCase() == _statusFilter;
    }).toList();

    final useServer = _hasLiveAuth && _pagedController.hasServerData;

    return MagiqueDataTable<Invoice>(
      items: useServer ? _pagedController.items : filteredInvoices,
      itemId: (inv) => inv.id,
      title: sw ? 'Ankara Zote' : 'All Invoices',
      subtitle: null,
      isSwahili: sw,
      isLoading: _pagedController.isLoading,
      serverPagination: useServer
          ? MagiqueServerPaginationConfig.fromController(_pagedController)
          : null,
      selectable: true,
      bulkActionsBuilder: (ctx, selected, clearSelection) => [
        OutlinedButton.icon(
          onPressed: () {
            final buName = widget.state.activeBusinessUnitName.replaceAll(' ', '_');
            CsvExportService.downloadInvoiceCsv(
              selected,
              'Magique_${buName}_Invoices_${selected.length}.csv',
            );
            clearSelection();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  sw ? 'CSV Imepakuliwa (${selected.length})' : 'CSV Exported (${selected.length})',
                ),
                backgroundColor: AppColors.successGreen,
              ),
            );
          },
          icon: const Icon(Icons.download_rounded, size: 15),
          label: Text(
            sw ? 'Pakua CSV (${selected.length})' : 'Export CSV (${selected.length})',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
          style: OutlinedButton.styleFrom(
            backgroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            visualDensity: VisualDensity.compact,
          ),
        ),
      ],
      emptyTitle: sw ? 'Hakuna Ankara' : 'No Invoices',
      emptySubtitle: (_statusFilter != 'ALL' || _docTypeFilter != null)
          ? (sw ? 'Hakuna zinazolingana' : 'No matching invoices')
          : (sw ? 'Bonyeza Ankara Mpya kuanza' : 'Tap New Invoice to start'),
      onClearExternalFilters: (_statusFilter != 'ALL' || _docTypeFilter != null)
          ? () {
              _setFilter('ALL');
              setState(() => _docTypeFilter = null);
            }
          : null,
      availablePageSizes: const [10, 20, 50],
      initialPageSize: 10,
      initialSortColumnIndex: 0,
      initialSortAscending: false,
      searchHint: sw ? 'Tafuta ankara au mteja...' : 'Search invoice or client...',
      searchMatcher: (inv, q) {
        return inv.invoiceNumber.toLowerCase().contains(q) ||
            inv.clientDisplayName.toLowerCase().contains(q) ||
            inv.businessUnitName.toLowerCase().contains(q) ||
            (inv.clientPoNumber?.toLowerCase().contains(q) ?? false) ||
            (inv.clientTinDisplay?.toLowerCase().contains(q) ?? false) ||
            inv.documentType.label.toLowerCase().contains(q);
      },
      onRowTap: (inv) => InvoiceDetailDrawer.show(
        context,
        invoice: inv,
        state: widget.state,
        onRefresh: () => setState(() {}),
        onEditInvoice: widget.onEditInvoice,
        onDuplicateInvoice: widget.onDuplicateInvoice,
      ),
      filterBar: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final status in ['ALL', 'DRAFT', 'SENT', 'PARTIAL', 'PAID', 'OVERDUE', 'CANCELLED'])
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  showCheckmark: false,
                  label: Text(
                    _filterLabel(status, sw),
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                  ),
                  selected: _statusFilter == status,
                  selectedColor: status == 'CANCELLED' || status == 'OVERDUE'
                      ? AppColors.dangerRed
                      : (status == 'PAID' ? AppColors.successGreen : AppColors.primaryBlue),
                  labelStyle: TextStyle(
                    color: _statusFilter == status ? Colors.white : AppColors.textPrimary,
                    fontSize: 11.5,
                    fontWeight: _statusFilter == status ? FontWeight.w800 : FontWeight.w600,
                  ),
                  onSelected: (selected) {
                    if (selected) _setFilter(status);
                  },
                ),
              ),
            const SizedBox(width: 6),
            Container(
              height: 32,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: AppRadius.radiusPill,
                border: Border.all(color: AppColors.borderLight),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<DocumentType?>(
                  value: _docTypeFilter,
                  isDense: true,
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                  hint: Text(sw ? 'Aina Zote' : 'All Types', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                  items: [
                    DropdownMenuItem<DocumentType?>(
                      value: null,
                      child: Text(sw ? 'Aina Zote' : 'All Types'),
                    ),
                    for (final dt in DocumentType.values)
                      DropdownMenuItem<DocumentType?>(
                        value: dt,
                        child: Text(dt.prefix),
                      ),
                  ],
                  onChanged: (val) => setState(() => _docTypeFilter = val),
                ),
              ),
            ),
          ],
        ),
      ),
      toolbarActions: [
        OutlinedButton.icon(
          onPressed: allInvoices.isEmpty
              ? null
              : () {
                  final buName = widget.state.activeBusinessUnitName.replaceAll(' ', '_');
                  CsvExportService.downloadInvoiceCsv(
                    allInvoices,
                    'Magique_${buName}_Invoices.csv',
                  );
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(sw ? 'CSV Imepakuliwa' : 'CSV Exported'),
                      backgroundColor: AppColors.successGreen,
                    ),
                  );
                },
          icon: const Icon(Icons.table_chart_outlined, size: 15),
          label: Text(sw ? 'Pakua CSV' : 'Export CSV', style: const TextStyle(fontSize: 12)),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            visualDensity: VisualDensity.compact,
          ),
        ),
      ],
      mobileCardBuilder: (context, inv) {
        final currency = inv.currencyCode;
        return Container(
          padding: AppSpacing.paddingBase,
          decoration: BoxDecoration(
            color: AppColors.cardSurface,
            borderRadius: AppRadius.radiusLg,
            border: Border.all(color: AppColors.borderLight),
            boxShadow: AppShadows.card,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    inv.invoiceNumber,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                  ),
                  MagiqueStatusBadge.trafficLight(
                    status: _statusLabel(inv, sw),
                    tone: _toneForInvoice(inv),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                inv.clientDisplayName,
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
              ),
              const SizedBox(height: 4),
              Text(
                '${sw ? "Mwisho" : "Due"}: ${inv.dueDate.toString().split(" ")[0]}',
                style: const TextStyle(color: AppColors.textMuted, fontSize: 11.5),
              ),
              const Divider(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    currency == 'TZS' ? formatTzs(inv.grandTotal) : '$currency ${inv.grandTotal.toStringAsFixed(2)}',
                    style: AppTypography.tabularStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  Text(
                    '${sw ? "Salio" : "Balance"}: ${currency == "TZS" ? formatTzs(inv.balanceDue) : "$currency ${inv.balanceDue.toStringAsFixed(2)}"}',
                    style: AppTypography.tabularStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: inv.balanceDue > 0 ? AppColors.dangerRed : AppColors.successGreen,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
      columns: [
        MagiqueTableColumn<Invoice>(
          id: 'invoiceNumber',
          label: sw ? 'ANKARA #' : 'INVOICE #',
          sortable: true,
          comparator: (a, b) => a.invoiceNumber.compareTo(b.invoiceNumber),
          cellBuilder: (context, inv) => Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: AppColors.primaryBlueTint,
              borderRadius: AppRadius.radiusXs,
            ),
            child: Text(
              inv.invoiceNumber,
              style: AppTypography.tabularStyle(
                fontWeight: FontWeight.w800,
                color: AppColors.primaryBlue,
                fontSize: 11.5,
              ),
            ),
          ),
        ),
        MagiqueTableColumn<Invoice>(
          id: 'client',
          label: sw ? 'MTEJA' : 'CLIENT',
          sortable: true,
          comparator: (a, b) => a.clientDisplayName.compareTo(b.clientDisplayName),
          cellBuilder: (context, inv) => Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(inv.clientDisplayName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
              Text(
                inv.clientPoNumber != null && inv.clientPoNumber!.isNotEmpty
                    ? '${inv.businessUnitName} · PO: ${inv.clientPoNumber}'
                    : inv.businessUnitName,
                style: const TextStyle(fontSize: 10, color: AppColors.textMuted),
              ),
            ],
          ),
        ),
        MagiqueTableColumn<Invoice>(
          id: 'dueDate',
          label: sw ? 'MWISHO' : 'DUE DATE',
          sortable: true,
          comparator: (a, b) => a.dueDate.compareTo(b.dueDate),
          cellBuilder: (context, inv) => Text(
            inv.dueDate.toString().split(' ')[0],
            style: AppTypography.tabularStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: inv.isOverdue ? AppColors.dangerRed : AppColors.textSecondary,
            ),
          ),
        ),
        MagiqueTableColumn<Invoice>(
          id: 'amount',
          label: sw ? 'JUMLA' : 'TOTAL',
          numeric: true,
          sortable: true,
          comparator: (a, b) => a.grandTotal.compareTo(b.grandTotal),
          cellBuilder: (context, inv) => Text(
            inv.currencyCode == 'TZS' ? formatTzs(inv.grandTotal) : '${inv.currencyCode} ${inv.grandTotal.toStringAsFixed(2)}',
            style: AppTypography.tabularStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
        ),
        MagiqueTableColumn<Invoice>(
          id: 'balance',
          label: sw ? 'SALIO' : 'BALANCE',
          numeric: true,
          sortable: true,
          comparator: (a, b) => a.balanceDue.compareTo(b.balanceDue),
          cellBuilder: (context, inv) => Text(
            inv.status == InvoiceStatus.cancelled ? '—' : inv.formatAmount(inv.balanceDue),
            style: AppTypography.tabularStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: inv.status == InvoiceStatus.cancelled
                  ? AppColors.textMuted
                  : (inv.balanceDue > 0 ? AppColors.dangerRed : AppColors.successGreen),
            ),
          ),
        ),
        MagiqueTableColumn<Invoice>(
          id: 'status',
          label: sw ? 'HALI' : 'STATUS',
          sortable: true,
          comparator: (a, b) => a.formattedStatus.compareTo(b.formattedStatus),
          cellBuilder: (context, inv) => MagiqueStatusBadge.trafficLight(
            status: _statusLabel(inv, sw),
            tone: _toneForInvoice(inv),
          ),
        ),
        MagiqueTableColumn<Invoice>(
          id: 'actions',
          label: sw ? 'VITENDO' : 'ACTIONS',
          isActionColumn: true,
          cellBuilder: (context, inv) {
            Widget? primary;
            if (inv.canRegisterPayment) {
              primary = ElevatedButton.icon(
                onPressed: () => _handleAction('pay', inv),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.successGreen,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  visualDensity: VisualDensity.compact,
                ),
                icon: const Icon(Icons.payment_rounded, size: 13),
                label: Text(sw ? 'Lipa' : 'Pay', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
              );
            } else if ((inv.documentType == DocumentType.proForma || inv.documentType == DocumentType.quotation) &&
                inv.status != InvoiceStatus.cancelled) {
              primary = ElevatedButton.icon(
                onPressed: () => _handleAction('convert', inv),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.warningAmber,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  visualDensity: VisualDensity.compact,
                ),
                icon: const Icon(Icons.transform_rounded, size: 13),
                label: Text(sw ? 'Badili' : 'Convert', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
              );
            }

            return MagiqueRowActionMenu<Invoice>(
              item: inv,
              primaryAction: primary,
              actions: [
                MagiqueRowAction<Invoice>(
                  label: sw ? 'Angalia' : 'View Details',
                  icon: Icons.open_in_new_rounded,
                  color: AppColors.primaryBlue,
                  onTap: (item) => InvoiceDetailDrawer.show(
                    context,
                    invoice: item,
                    state: widget.state,
                    onRefresh: () => setState(() {}),
                    onEditInvoice: widget.onEditInvoice,
                    onDuplicateInvoice: widget.onDuplicateInvoice,
                  ),
                ),
                if (widget.onEditInvoice != null && inv.isEditable)
                  MagiqueRowAction<Invoice>(
                    label: sw ? 'Hariri' : 'Edit',
                    icon: Icons.edit_outlined,
                    color: AppColors.primaryBlue,
                    onTap: (item) => widget.onEditInvoice!(item),
                  ),
                if (widget.onDuplicateInvoice != null)
                  MagiqueRowAction<Invoice>(
                    label: sw ? 'Nakili' : 'Duplicate',
                    icon: Icons.copy_rounded,
                    onTap: (item) => widget.onDuplicateInvoice!(item),
                  ),
                if (inv.documentType == DocumentType.taxInvoice && inv.status != InvoiceStatus.cancelled)
                  MagiqueRowAction<Invoice>(
                    label: 'Credit Note',
                    icon: Icons.assignment_return_outlined,
                    color: AppColors.warningAmber,
                    onTap: (item) => InvoiceActionDialogs.showCreditNoteDialog(
                      context,
                      invoice: item,
                      state: widget.state,
                      onCompleted: () => setState(() {}),
                    ),
                  ),
                MagiqueRowAction<Invoice>(
                  label: sw ? 'Pakua PDF' : 'Print PDF',
                  icon: Icons.picture_as_pdf_outlined,
                  onTap: (item) => _handleAction('pdf', item),
                ),
                MagiqueRowAction<Invoice>(
                  label: sw ? 'Risiti ya Joto' : 'Thermal Receipt',
                  icon: Icons.receipt_long_rounded,
                  color: AppColors.primaryBlue,
                  onTap: (item) => _handleAction('thermal_receipt', item),
                ),
                MagiqueRowAction<Invoice>(
                  label: sw ? 'Chapa Stika' : 'Print Tag',
                  icon: Icons.qr_code_2_rounded,
                  color: AppColors.tealAccent,
                  onTap: (item) => _handleAction('tspl_sticker', item),
                ),
                if (inv.status != InvoiceStatus.cancelled && inv.status != InvoiceStatus.paid)
                  MagiqueRowAction<Invoice>(
                    label: sw ? 'Futa' : 'Void',
                    icon: Icons.cancel_outlined,
                    color: AppColors.dangerRed,
                    onTap: (item) => InvoiceActionDialogs.showVoidDialog(
                      context,
                      invoice: item,
                      state: widget.state,
                      onCompleted: () => setState(() {}),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  void _handleAction(String action, Invoice invoice) async {
    final sw = widget.state.appState.isSwahili;
    if (action == 'pdf') {
      try {
        final bu = widget.state.appState.businessUnits
            .where((b) => b.id == invoice.businessUnitId)
            .firstOrNull;
        final pdfBytes = await PdfInvoiceService.generateInvoicePdf(invoice, businessUnit: bu);
        await Printing.layoutPdf(onLayout: (format) async => pdfBytes);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(sw ? 'Hitilafu ya PDF: $e' : 'PDF Error: $e')),
          );
        }
      }
    } else if (action == 'thermal_receipt') {
      final bu = widget.state.appState.businessUnits
          .where((b) => b.id == invoice.businessUnitId)
          .firstOrNull;
      DirectReceiptPrintDialog.show(
        context,
        invoice: invoice,
        businessUnit: bu,
        language: widget.state.appState.currentLanguage,
      );
    } else if (action == 'tspl_sticker') {
      final tsplData = IndustrialLabelService.generateInvoiceTspl(invoice);
      await NetworkPrinterService.printDirectToNetwork(
        ipAddress: '127.0.0.1',
        port: 9100,
        rawData: tsplData,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(sw ? 'Stika Imetumwa (${invoice.invoiceNumber})' : 'Tag Sent (${invoice.invoiceNumber})'),
          backgroundColor: AppColors.successGreen,
        ),
      );
    } else if (action == 'pay') {
      await InvoiceActionDialogs.showPaymentDialog(
        context,
        invoice: invoice,
        state: widget.state,
        onCompleted: () {
          if (mounted) setState(() {});
        },
      );
    } else if (action == 'convert') {
      await InvoiceActionDialogs.showConvertToTaxInvoiceDialog(
        context,
        invoice: invoice,
        state: widget.state,
        onCompleted: () {
          if (mounted) setState(() {});
        },
      );
    }
  }
}
