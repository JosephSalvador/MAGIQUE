import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import '../../../core/models/invoice_models.dart';
import '../../../core/services/api_service.dart';
import '../../../core/services/industrial_label_service.dart';
import '../../../core/services/network_printer_service.dart';
import '../../../core/state/invoice_state.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens/design_tokens.dart';
import '../../../shared/design_system/magique_ui_components.dart';
import '../../../shared/widgets/common_widgets.dart';
import '../services/pdf_invoice_service.dart';
import 'direct_receipt_print_dialog.dart';

class InvoiceDetailDrawer {
  static Future<void> show(
    BuildContext context, {
    required Invoice invoice,
    required InvoiceState state,
    required VoidCallback onRefresh,
  }) {
    final currency = invoice.currencyCode;

    return MagiqueDetailDrawer.show(
      context,
      title: invoice.invoiceNumber,
      subtitle: '${invoice.clientDisplayName} · ${invoice.businessUnitName}',
      icon: Icons.receipt_long_rounded,
      iconColor: AppColors.primaryBlue,
      badge: StatusBadge(status: invoice.formattedStatus),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Financial Strip: Grand Total, Paid, Balance Due
          Row(
            children: [
              Expanded(
                child: _InvoiceMetricTile(
                  label: 'GRAND TOTAL',
                  value: currency == 'TZS' ? formatTzs(invoice.grandTotal) : '$currency ${invoice.grandTotal.toStringAsFixed(2)}',
                  valueColor: AppColors.textPrimary,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _InvoiceMetricTile(
                  label: 'AMOUNT PAID',
                  value: currency == 'TZS' ? formatTzs(invoice.amountPaid) : '$currency ${invoice.amountPaid.toStringAsFixed(2)}',
                  valueColor: AppColors.successGreen,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _InvoiceMetricTile(
                  label: 'BALANCE DUE',
                  value: currency == 'TZS' ? formatTzs(invoice.balanceDue) : '$currency ${invoice.balanceDue.toStringAsFixed(2)}',
                  valueColor: invoice.balanceDue > 0 ? AppColors.dangerRed : AppColors.successGreen,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),

          // Invoice Metadata
          MagiqueDetailSection(
            title: 'Invoice Details',
            children: [
              MagiqueDetailKeyValueRow(
                label: 'Client Name',
                value: invoice.clientDisplayName,
              ),
              if ((invoice.registeredClient?.tinNumber ?? invoice.walkInClientTin) != null)
                MagiqueDetailKeyValueRow(
                  label: 'Client TIN',
                  value: (invoice.registeredClient?.tinNumber ?? invoice.walkInClientTin)!,
                  isTabular: true,
                ),
              MagiqueDetailKeyValueRow(
                label: 'Issue Date',
                value: invoice.issueDate.toString().split(' ')[0],
                isTabular: true,
              ),
              MagiqueDetailKeyValueRow(
                label: 'Due Date',
                value: invoice.dueDate.toString().split(' ')[0],
                isTabular: true,
                valueColor: invoice.isOverdue ? AppColors.dangerRed : null,
              ),
              MagiqueDetailKeyValueRow(
                label: 'Document Type',
                value: invoice.documentType.name.toUpperCase(),
              ),
              MagiqueDetailKeyValueRow(
                label: 'Currency',
                value: invoice.currencyCode,
              ),
              MagiqueDetailKeyValueRow(
                label: 'Subtotal',
                value: currency == 'TZS' ? formatTzs(invoice.subtotal) : '$currency ${invoice.subtotal.toStringAsFixed(2)}',
                isTabular: true,
              ),
              MagiqueDetailKeyValueRow(
                label: 'VAT (18%)',
                value: currency == 'TZS' ? formatTzs(invoice.totalVat) : '$currency ${invoice.totalVat.toStringAsFixed(2)}',
                isTabular: true,
                showDivider: false,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),

          // Line Items
          MagiqueDetailSection(
            title: 'Line Items (${invoice.items.length})',
            children: [
              for (int i = 0; i < invoice.items.length; i++) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 3,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              invoice.items[i].description,
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                            ),
                            Text(
                              'Qty: ${invoice.items[i].quantity} × ${currency == 'TZS' ? formatTzs(invoice.items[i].unitPrice) : "$currency ${invoice.items[i].unitPrice.toStringAsFixed(2)}"}',
                              style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        currency == 'TZS'
                            ? formatTzs(invoice.items[i].total)
                            : '$currency ${invoice.items[i].total.toStringAsFixed(2)}',
                        style: AppTypography.tabularStyle(fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
                if (i < invoice.items.length - 1)
                  const Divider(height: 1, color: AppColors.borderLight),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.lg),

          // Payment History
          if (invoice.payments.isNotEmpty) ...[
            MagiqueDetailSection(
              title: 'Payment Records (${invoice.payments.length})',
              children: [
                for (int i = 0; i < invoice.payments.length; i++) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                invoice.payments[i].date.toString().split(' ')[0],
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                              ),
                              Text(
                                '${invoice.payments[i].paymentMethod} · Ref: ${invoice.payments[i].referenceNote ?? "N/A"}',
                                style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          currency == 'TZS'
                              ? formatTzs(invoice.payments[i].amount)
                              : '$currency ${invoice.payments[i].amount.toStringAsFixed(2)}',
                          style: AppTypography.tabularStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: AppColors.successGreen,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (i < invoice.payments.length - 1)
                    const Divider(height: 1, color: AppColors.borderLight),
                ],
              ],
            ),
          ],
        ],
      ),
      footerActions: [
        OutlinedButton.icon(
          onPressed: () async {
            try {
              final pdfBytes = await PdfInvoiceService.generateInvoicePdf(invoice);
              await Printing.layoutPdf(onLayout: (format) async => pdfBytes);
            } catch (e) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error generating PDF: $e')));
              }
            }
          },
          icon: const Icon(Icons.picture_as_pdf, size: 15),
          label: const Text('PDF', style: TextStyle(fontSize: 12)),
        ),
        OutlinedButton.icon(
          onPressed: () {
            final bu = state.appState.businessUnits
                .where((b) => b.id == invoice.businessUnitId)
                .firstOrNull;
            DirectReceiptPrintDialog.show(
              context,
              invoice: invoice,
              businessUnit: bu,
              language: state.appState.currentLanguage,
            );
          },
          icon: const Icon(Icons.receipt_long_rounded, size: 15, color: AppColors.primaryBlue),
          label: const Text('Thermal', style: TextStyle(fontSize: 12)),
        ),
        OutlinedButton.icon(
          onPressed: () async {
            final tsplData = IndustrialLabelService.generateInvoiceTspl(invoice);
            await NetworkPrinterService.printDirectToNetwork(
              ipAddress: '127.0.0.1',
              port: 9100,
              rawData: tsplData,
            );
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('50mm × 50mm TSPL sticker sent to printer queue.'),
                  backgroundColor: AppColors.successGreen,
                ),
              );
            }
          },
          icon: const Icon(Icons.qr_code_2_rounded, size: 15, color: AppColors.tealAccent),
          label: const Text('TSPL', style: TextStyle(fontSize: 12)),
        ),
        if (invoice.balanceDue > 0 && invoice.documentType != DocumentType.proForma)
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              _showRegisterPaymentDialog(context, invoice, state, onRefresh);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryBlue,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.payments_outlined, size: 15),
            label: const Text('Register Payment', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
          ),
      ],
    );
  }

  static void _showRegisterPaymentDialog(
    BuildContext context,
    Invoice invoice,
    InvoiceState state,
    VoidCallback onRefresh,
  ) {
    final messenger = ScaffoldMessenger.of(context);
    final amountController = TextEditingController(text: invoice.balanceDue.toStringAsFixed(0));
    final methodController = TextEditingController(text: 'Bank Transfer');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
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
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final amt = double.tryParse(amountController.text) ?? 0.0;
              if (amt <= 0) return;
              final method = methodController.text.trim();
              Navigator.pop(ctx);

              final paid = await MagiqueStepUpPinDialog.show<bool>(
                context: context,
                title: 'Authorize Payment Receipt',
                subtitle: 'Enter your 4-digit PIN to confirm receipt of payment for ${invoice.invoiceNumber}',
                authorizerLabel: state.appState.currentPersona.name,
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
                      state.registerPayment(invoice.id, amt, method, 'Manual entry');
                      return const StepUpAuthOutcome<bool>(success: true, data: true);
                    }
                    return StepUpAuthOutcome<bool>(
                      success: false,
                      error: res['error']?.toString() ?? 'Invalid Security PIN. Payment rejected.',
                    );
                  }
                  state.registerPayment(invoice.id, amt, method, 'Manual entry');
                  return const StepUpAuthOutcome<bool>(success: true, data: true);
                },
              );

              if (paid == true) {
                onRefresh();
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

class _InvoiceMetricTile extends StatelessWidget {
  final String label;
  final String value;
  final Color valueColor;

  const _InvoiceMetricTile({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: AppSpacing.paddingMd,
      decoration: BoxDecoration(
        color: AppColors.subtleSurface,
        borderRadius: AppRadius.radiusMd,
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              color: AppColors.textMuted,
              letterSpacing: 0.6,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: AppTypography.tabularStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: valueColor,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
