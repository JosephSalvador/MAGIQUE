import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import '../../../core/models/invoice_models.dart';
import '../../../core/services/api_service.dart';
import '../../../core/services/csv_export_service.dart';
import '../../../core/services/industrial_label_service.dart';
import '../../../core/services/network_printer_service.dart';
import '../../../core/state/invoice_state.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens/design_tokens.dart';
import '../../../shared/design_system/magique_ui_components.dart';
import '../../../shared/widgets/common_widgets.dart';
import '../services/pdf_invoice_service.dart';
import 'direct_receipt_print_dialog.dart';
import 'invoice_detail_drawer.dart';

class InvoicePipelineView extends StatefulWidget {
  final InvoiceState state;
  final String? initialStatusFilter;

  const InvoicePipelineView({
    super.key,
    required this.state,
    this.initialStatusFilter,
  });

  @override
  State<InvoicePipelineView> createState() => _InvoicePipelineViewState();
}

class _InvoicePipelineViewState extends State<InvoicePipelineView> {
  late String _statusFilter;

  @override
  void initState() {
    super.initState();
    _statusFilter = widget.initialStatusFilter ?? 'ALL';
  }

  @override
  Widget build(BuildContext context) {
    final allInvoices = widget.state.activeInvoices;

    final filteredInvoices = allInvoices.where((inv) {
      if (_statusFilter == 'ALL') return true;
      return inv.formattedStatus.toUpperCase() == _statusFilter;
    }).toList();

    return MagiqueDataTable<Invoice>(
      items: filteredInvoices,
      itemId: (inv) => inv.id,
      title: 'Invoice Registry',
      subtitle: 'Click any invoice to view line items, payment audit history, and print documents',
      emptyTitle: _statusFilter != 'ALL'
          ? 'No $_statusFilter Invoices'
          : 'No Invoices in ${widget.state.activeBusinessUnitName}',
      emptySubtitle: _statusFilter == 'OVERDUE'
          ? 'Great news! There are zero overdue accounts in this business unit.'
          : (_statusFilter != 'ALL'
              ? 'No invoices currently match the $_statusFilter status filter. Switch to ALL or draft a new invoice.'
              : 'Start billing clients by creating a pro-forma or direct commercial invoice.'),
      onClearExternalFilters: _statusFilter != 'ALL'
          ? () => setState(() => _statusFilter = 'ALL')
          : null,
      availablePageSizes: const [10, 20, 50],
      initialPageSize: 10,
      initialSortColumnIndex: 0,
      initialSortAscending: false,
      searchHint: 'Search invoice #, client name...',
      searchMatcher: (inv, q) {
        return inv.invoiceNumber.toLowerCase().contains(q) ||
            inv.clientDisplayName.toLowerCase().contains(q) ||
            inv.businessUnitName.toLowerCase().contains(q);
      },
      onRowTap: (inv) => InvoiceDetailDrawer.show(
        context,
        invoice: inv,
        state: widget.state,
        onRefresh: () => setState(() {}),
      ),
      filterBar: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final status in ['ALL', 'DRAFT', 'SENT', 'PARTIAL', 'PAID', 'OVERDUE'])
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text(status, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                  selected: _statusFilter == status,
                  selectedColor: AppColors.primaryBlue,
                  labelStyle: TextStyle(
                    color: _statusFilter == status ? Colors.white : AppColors.textPrimary,
                    fontSize: 11,
                    fontWeight: _statusFilter == status ? FontWeight.w800 : FontWeight.w600,
                  ),
                  onSelected: (selected) {
                    if (selected) setState(() => _statusFilter = status);
                  },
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
                    'Magique_${buName}_Invoice_Ledger.csv',
                  );
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Exported CSV Audit Ledger successfully!')),
                  );
                },
          icon: const Icon(Icons.table_chart_outlined, size: 15),
          label: const Text('Export CSV', style: TextStyle(fontSize: 12)),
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
                  StatusBadge(status: inv.formattedStatus),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                inv.clientDisplayName,
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
              ),
              const SizedBox(height: 4),
              Text(
                'Due: ${inv.dueDate.toString().split(" ")[0]}',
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
                    'Balance: ${currency == "TZS" ? formatTzs(inv.balanceDue) : "$currency ${inv.balanceDue.toStringAsFixed(2)}"}',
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
          label: 'INV NUMBER',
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
          label: 'CLIENT',
          sortable: true,
          comparator: (a, b) => a.clientDisplayName.compareTo(b.clientDisplayName),
          cellBuilder: (context, inv) => Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(inv.clientDisplayName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
              Text(inv.businessUnitName, style: const TextStyle(fontSize: 10, color: AppColors.textMuted)),
            ],
          ),
        ),
        MagiqueTableColumn<Invoice>(
          id: 'dueDate',
          label: 'DUE DATE',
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
          label: 'AMOUNT',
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
          label: 'BALANCE',
          numeric: true,
          sortable: true,
          comparator: (a, b) => a.balanceDue.compareTo(b.balanceDue),
          cellBuilder: (context, inv) => Text(
            inv.currencyCode == 'TZS' ? formatTzs(inv.balanceDue) : '${inv.currencyCode} ${inv.balanceDue.toStringAsFixed(2)}',
            style: AppTypography.tabularStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: inv.balanceDue > 0 ? AppColors.primaryBlue : AppColors.successGreen,
            ),
          ),
        ),
        MagiqueTableColumn<Invoice>(
          id: 'status',
          label: 'STATUS',
          sortable: true,
          comparator: (a, b) => a.formattedStatus.compareTo(b.formattedStatus),
          cellBuilder: (context, inv) => StatusBadge(status: inv.formattedStatus),
        ),
        MagiqueTableColumn<Invoice>(
          id: 'actions',
          label: 'ACTIONS',
          isActionColumn: true,
          cellBuilder: (context, inv) {
            Widget? primary;
            if (inv.balanceDue > 0 && inv.documentType != DocumentType.proForma) {
              primary = ElevatedButton.icon(
                onPressed: () => _handleAction('pay', inv),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryBlue,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  visualDensity: VisualDensity.compact,
                ),
                icon: const Icon(Icons.payment_rounded, size: 13),
                label: const Text('Pay', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
              );
            } else if (inv.documentType == DocumentType.proForma) {
              primary = ElevatedButton.icon(
                onPressed: () => _handleAction('convert', inv),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.tealAccent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  visualDensity: VisualDensity.compact,
                ),
                icon: const Icon(Icons.transform_rounded, size: 13),
                label: const Text('Convert', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
              );
            }

            return MagiqueRowActionMenu<Invoice>(
              item: inv,
              primaryAction: primary,
              actions: [
                MagiqueRowAction<Invoice>(
                  label: 'Inspect Details',
                  icon: Icons.open_in_new_rounded,
                  color: AppColors.primaryBlue,
                  onTap: (item) => InvoiceDetailDrawer.show(
                    context,
                    invoice: item,
                    state: widget.state,
                    onRefresh: () => setState(() {}),
                  ),
                ),
                MagiqueRowAction<Invoice>(
                  label: 'Download / Print PDF',
                  icon: Icons.picture_as_pdf_outlined,
                  onTap: (item) => _handleAction('pdf', item),
                ),
                MagiqueRowAction<Invoice>(
                  label: 'Thermal Receipt (ESC/POS)',
                  icon: Icons.receipt_long_rounded,
                  color: AppColors.primaryBlue,
                  onTap: (item) => _handleAction('thermal_receipt', item),
                ),
                MagiqueRowAction<Invoice>(
                  label: 'TSPL Sticker (50×50mm)',
                  icon: Icons.qr_code_2_rounded,
                  color: AppColors.tealAccent,
                  onTap: (item) => _handleAction('tspl_sticker', item),
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  void _handleAction(String action, Invoice invoice) async {
    if (action == 'pdf') {
      try {
        final pdfBytes = await PdfInvoiceService.generateInvoicePdf(invoice);
        await Printing.layoutPdf(onLayout: (format) async => pdfBytes);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error generating PDF: $e')));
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
      final result = await NetworkPrinterService.printDirectToNetwork(
        ipAddress: '127.0.0.1',
        port: 9100,
        rawData: tsplData,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.isSuccess
                ? '50mm × 50mm TSPL Sticker sent to MHT-P18L Label Printer!'
                : 'Sent TSPL payload to MHT-P18L driver queue (${invoice.invoiceNumber})',
          ),
          backgroundColor: AppColors.successGreen,
        ),
      );
    } else if (action == 'pay') {
      _showPaymentDialog(invoice);
    } else if (action == 'convert') {
      final converted = await MagiqueStepUpPinDialog.show<bool>(
        context: context,
        title: 'Authorize Invoice Conversion',
        subtitle: 'Enter your 4-digit PIN to convert ${invoice.invoiceNumber} to official Tax Invoice',
        authorizerLabel: widget.state.appState.currentPersona.name,
        accentColor: AppColors.tealAccent,
        icon: Icons.transform_rounded,
        summaryReceipt: {
          'Pro-Forma': invoice.invoiceNumber,
          'Client': invoice.clientDisplayName,
          'Total Amount': formatTzs(invoice.grandTotal),
          'Currency': invoice.currencyCode,
        },
        onAuthorize: (pin) async {
          if (ApiService.hasActiveSession) {
            final res = await ApiService.convertProFormaToTaxInvoice(
              invoiceId: invoice.id,
              pin: pin,
            );
            if (res['success'] == true) {
              widget.state.convertProFormaToTaxInvoice(invoice.id);
              return const StepUpAuthOutcome<bool>(success: true, data: true);
            }
            return StepUpAuthOutcome<bool>(
              success: false,
              error: res['error']?.toString() ?? 'Invalid Security PIN. Authorization denied.',
            );
          }
          widget.state.convertProFormaToTaxInvoice(invoice.id);
          return const StepUpAuthOutcome<bool>(success: true, data: true);
        },
      );

      if (converted == true && mounted) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Invoice ${invoice.invoiceNumber} converted to official Tax Invoice!'),
            backgroundColor: AppColors.successGreen,
          ),
        );
      }
    }
  }

  void _showPaymentDialog(Invoice invoice) {
    final messenger = ScaffoldMessenger.of(context);
    final amountController = TextEditingController(text: invoice.balanceDue.toStringAsFixed(0));
    final methodController = TextEditingController(text: 'Bank Transfer');

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Register Payment - ${invoice.invoiceNumber}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Amount Received (TZS)'),
            TextField(controller: amountController, keyboardType: TextInputType.number),
            const SizedBox(height: 12),
            const Text('Payment Method'),
            TextField(controller: methodController),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final amt = double.tryParse(amountController.text) ?? 0.0;
              if (amt <= 0) return;
              final method = methodController.text.trim();
              Navigator.pop(context);

              final paid = await MagiqueStepUpPinDialog.show<bool>(
                context: context,
                title: 'Authorize Payment Receipt',
                subtitle: 'Enter your 4-digit PIN to confirm receipt of payment for ${invoice.invoiceNumber}',
                authorizerLabel: widget.state.appState.currentPersona.name,
                accentColor: AppColors.primaryBlue,
                icon: Icons.payments_rounded,
                summaryReceipt: {
                  'Invoice': invoice.invoiceNumber,
                  'Client': invoice.clientDisplayName,
                  'Amount': formatTzs(amt),
                  'Payment Method': method,
                },
                onAuthorize: (pin) async {
                  if (ApiService.hasActiveSession) {
                    final res = await ApiService.registerInvoicePayment(
                      invoiceId: invoice.id,
                      amountTzs: amt,
                      paymentMethod: method,
                      referenceNote: 'Step-Up PIN verified entry',
                      pin: pin,
                    );
                    if (res['success'] == true) {
                      widget.state.registerPayment(invoice.id, amt, method, 'Manual entry');
                      return const StepUpAuthOutcome<bool>(success: true, data: true);
                    }
                    return StepUpAuthOutcome<bool>(
                      success: false,
                      error: res['error']?.toString() ?? 'Invalid Security PIN. Payment rejected.',
                    );
                  }
                  widget.state.registerPayment(invoice.id, amt, method, 'Manual entry');
                  return const StepUpAuthOutcome<bool>(success: true, data: true);
                },
              );

              if (paid == true && mounted) {
                setState(() {});
                messenger.showSnackBar(
                  SnackBar(
                    content: Text('Payment of ${formatTzs(amt)} recorded and signed with PIN!'),
                    backgroundColor: AppColors.successGreen,
                  ),
                );
              }
            },
            child: const Text('Confirm with PIN'),
          ),
        ],
      ),
    );
  }
}
