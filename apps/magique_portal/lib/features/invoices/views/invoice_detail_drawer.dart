import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:magique_core/core/models/invoice_models.dart';
import 'package:magique_hardware/services/industrial_label_service.dart';
import 'package:magique_hardware/services/network_printer_service.dart';
import 'package:magique_core/core/state/invoice_state.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';
import 'package:magique_billing_ui/magique_billing_ui.dart';
import 'direct_receipt_print_dialog.dart';
import 'invoice_action_dialogs.dart';

class InvoiceDetailDrawer {
  static TrafficLightTone _toneFor(Invoice invoice) {
    if (invoice.status == InvoiceStatus.cancelled ||
        invoice.isOverdue ||
        invoice.status == InvoiceStatus.overdue) {
      return TrafficLightTone.red;
    }
    if (invoice.status == InvoiceStatus.paid ||
        invoice.documentType == DocumentType.receipt ||
        invoice.documentType == DocumentType.deliveryNote) {
      return TrafficLightTone.green;
    }
    return TrafficLightTone.amber;
  }

  static String _statusLabel(Invoice invoice, bool sw) {
    switch (invoice.formattedStatus) {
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
        return invoice.formattedStatus;
    }
  }

  static Future<void> show(
    BuildContext context, {
    required Invoice invoice,
    required InvoiceState state,
    required VoidCallback onRefresh,
    ValueChanged<Invoice>? onEditInvoice,
    ValueChanged<Invoice>? onDuplicateInvoice,
  }) {
    final sw = state.appState.isSwahili;
    final tone = _toneFor(invoice);

    return MagiqueDetailDrawer.show(
      context,
      title: invoice.invoiceNumber,
      subtitle: '${invoice.clientDisplayName} · ${invoice.businessUnitName}',
      icon: Icons.receipt_long_rounded,
      iconColor: tone.foreground,
      badge: MagiqueStatusBadge.trafficLight(
        status: _statusLabel(invoice, sw),
        tone: tone,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Financial Strip: Total, Paid, Balance
          Row(
            children: [
              Expanded(
                child: _InvoiceMetricTile(
                  label: sw ? 'JUMLA' : 'TOTAL',
                  value: invoice.formatAmount(invoice.grandTotal),
                  valueColor: AppColors.textPrimary,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _InvoiceMetricTile(
                  label: sw ? 'IMELIPWA' : 'PAID',
                  value: invoice.formatAmount(invoice.amountPaid),
                  valueColor: AppColors.successGreen,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _InvoiceMetricTile(
                  label: sw ? 'SALIO' : 'BALANCE',
                  value: invoice.formatAmount(invoice.balanceDue),
                  valueColor: invoice.balanceDue > 0 && invoice.status != InvoiceStatus.cancelled
                      ? AppColors.dangerRed
                      : AppColors.successGreen,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),

          // Settlement Progress
          _InvoiceLifecycleCard(invoice: invoice, isSwahili: sw),
          const SizedBox(height: AppSpacing.lg),

          // Details
          MagiqueDetailSection(
            title: sw ? 'Maelezo' : 'Details',
            children: [
              MagiqueDetailKeyValueRow(
                label: sw ? 'Mteja' : 'Client',
                value: invoice.clientDisplayName,
              ),
              if (invoice.clientTinDisplay != null && invoice.clientTinDisplay!.isNotEmpty)
                MagiqueDetailKeyValueRow(
                  label: 'TIN',
                  value: invoice.clientTinDisplay!,
                  isTabular: true,
                ),
              if (invoice.clientPoNumber != null && invoice.clientPoNumber!.isNotEmpty)
                MagiqueDetailKeyValueRow(
                  label: 'PO #',
                  value: invoice.clientPoNumber!,
                  isTabular: true,
                ),
              MagiqueDetailKeyValueRow(
                label: sw ? 'Imetolewa' : 'Issued',
                value: invoice.issueDate.toString().split(' ')[0],
                isTabular: true,
              ),
              MagiqueDetailKeyValueRow(
                label: invoice.documentType == DocumentType.quotation
                    ? (sw ? 'Mwisho' : 'Valid Until')
                    : (sw ? 'Mwisho' : 'Due Date'),
                value: (invoice.documentType == DocumentType.quotation
                        ? (invoice.validUntil ?? invoice.dueDate)
                        : invoice.dueDate)
                    .toString()
                    .split(' ')[0],
                isTabular: true,
                valueColor: invoice.isOverdue ? AppColors.dangerRed : null,
              ),
              MagiqueDetailKeyValueRow(
                label: sw ? 'Aina' : 'Type',
                value: invoice.documentType.prefix,
              ),
              MagiqueDetailKeyValueRow(
                label: sw ? 'Sarafu' : 'Currency',
                value: invoice.currencyCode == 'TZS'
                    ? 'TZS'
                    : '${invoice.currencyCode} (1 = ${formatTzs(invoice.exchangeRate)})',
              ),
              if (invoice.totalDiscount > 0)
                MagiqueDetailKeyValueRow(
                  label: sw ? 'Punguzo' : 'Discount',
                  value: '-${invoice.formatAmount(invoice.totalDiscount)}',
                  isTabular: true,
                ),
              MagiqueDetailKeyValueRow(
                label: sw ? 'Jumla Ndogo' : 'Subtotal',
                value: invoice.formatAmount(invoice.subtotal),
                isTabular: true,
              ),
              MagiqueDetailKeyValueRow(
                label: 'VAT (18%)',
                value: invoice.formatAmount(invoice.totalVat),
                isTabular: true,
                showDivider: false,
              ),
            ],
          ),

          if (invoice.documentType == DocumentType.deliveryNote) ...[
            const SizedBox(height: AppSpacing.lg),
            MagiqueDetailSection(
              title: sw ? 'Usafirishaji' : 'Dispatch',
              children: [
                if (invoice.gatePassNumber != null)
                  MagiqueDetailKeyValueRow(
                    label: 'Gate Pass #',
                    value: invoice.gatePassNumber!,
                    isTabular: true,
                  ),
                if (invoice.deliveredBy != null)
                  MagiqueDetailKeyValueRow(
                    label: sw ? 'Mwasilishaji' : 'Driver',
                    value: invoice.deliveredBy!,
                  ),
                if (invoice.vehicleReg != null)
                  MagiqueDetailKeyValueRow(
                    label: sw ? 'Gari' : 'Vehicle',
                    value: invoice.vehicleReg!,
                    showDivider: false,
                  ),
              ],
            ),
          ],

          if (invoice.notes != null && invoice.notes!.trim().isNotEmpty) ...[
            const SizedBox(height: AppSpacing.lg),
            MagiqueDetailSection(
              title: sw ? 'Maelezo' : 'Notes',
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    invoice.notes!.trim(),
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.4),
                  ),
                ),
              ],
            ),
          ],

          const SizedBox(height: AppSpacing.lg),

          // Line Items
          MagiqueDetailSection(
            title: '${sw ? "Bidhaa" : "Items"} (${invoice.items.length})',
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
                              '${invoice.items[i].quantity} × ${invoice.formatAmount(invoice.items[i].unitPrice)}'
                              '${invoice.items[i].discount > 0 ? " · -${invoice.formatAmount(invoice.items[i].effectiveDiscount)}" : ""}'
                              '${invoice.items[i].applyVat ? " · VAT" : ""}',
                              style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        invoice.formatAmount(invoice.items[i].total),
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
              title: '${sw ? "Malipo" : "Payments"} (${invoice.payments.length})',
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
                                '${invoice.payments[i].paymentMethod}${invoice.payments[i].referenceNote != null ? " · ${invoice.payments[i].referenceNote}" : ""}',
                                style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          invoice.formatAmount(invoice.payments[i].amount),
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
              final bu = state.appState.businessUnits
                  .where((b) => b.id == invoice.businessUnitId)
                  .firstOrNull;
              final pdfBytes = await PdfInvoiceService.generateInvoicePdf(invoice, businessUnit: bu);
              await Printing.layoutPdf(onLayout: (format) async => pdfBytes);
            } catch (e) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(sw ? 'Hitilafu ya PDF: $e' : 'PDF Error: $e')),
                );
              }
            }
          },
          icon: const Icon(Icons.picture_as_pdf, size: 15),
          label: const Text('PDF', style: TextStyle(fontSize: 12)),
          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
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
          label: Text(sw ? 'Risiti' : 'Receipt', style: const TextStyle(fontSize: 12)),
          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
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
                SnackBar(
                  content: Text(sw ? 'Stika Imetumwa' : 'Tag Sent'),
                  backgroundColor: AppColors.successGreen,
                ),
              );
            }
          },
          icon: const Icon(Icons.qr_code_2_rounded, size: 15, color: AppColors.tealAccent),
          label: Text(sw ? 'Stika' : 'Print Tag', style: const TextStyle(fontSize: 12)),
          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
        ),
        if (onEditInvoice != null && invoice.isEditable)
          OutlinedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              onEditInvoice(invoice);
            },
            icon: const Icon(Icons.edit_outlined, size: 15, color: AppColors.primaryBlue),
            label: Text(sw ? 'Hariri' : 'Edit', style: const TextStyle(fontSize: 12)),
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
          ),
        if (onDuplicateInvoice != null)
          OutlinedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              onDuplicateInvoice(invoice);
            },
            icon: const Icon(Icons.copy_rounded, size: 15),
            label: Text(sw ? 'Nakili' : 'Copy', style: const TextStyle(fontSize: 12)),
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
          ),
        if ((invoice.documentType == DocumentType.proForma || invoice.documentType == DocumentType.quotation) &&
            invoice.status != InvoiceStatus.cancelled)
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              InvoiceActionDialogs.showConvertToTaxInvoiceDialog(
                context,
                invoice: invoice,
                state: state,
                onCompleted: onRefresh,
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.warningAmber,
              foregroundColor: Colors.white,
              minimumSize: const Size(0, 48),
            ),
            icon: const Icon(Icons.transform_rounded, size: 15),
            label: Text(
              sw ? 'Badili Ankara' : 'Convert',
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
          ),
        if (invoice.documentType == DocumentType.taxInvoice && invoice.status != InvoiceStatus.cancelled) ...[
          OutlinedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              final dn = state.generateDeliveryNoteFromInvoice(invoice.id);
              onRefresh();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(sw ? 'Imeundwa: ${dn.invoiceNumber}' : 'Created: ${dn.invoiceNumber}'),
                  backgroundColor: AppColors.successGreen,
                ),
              );
            },
            icon: const Icon(Icons.local_shipping_outlined, size: 15, color: AppColors.primaryBlue),
            label: Text(sw ? 'Risiti ya Safari' : 'Delivery Note', style: const TextStyle(fontSize: 12)),
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
          ),
          OutlinedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              InvoiceActionDialogs.showCreditNoteDialog(
                context,
                invoice: invoice,
                state: state,
                onCompleted: onRefresh,
              );
            },
            icon: const Icon(Icons.assignment_return_outlined, size: 15, color: AppColors.warningAmber),
            label: const Text('Credit Note', style: TextStyle(fontSize: 12)),
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
          ),
        ],
        if (invoice.canRegisterPayment)
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              InvoiceActionDialogs.showPaymentDialog(
                context,
                invoice: invoice,
                state: state,
                onCompleted: onRefresh,
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.successGreen,
              foregroundColor: Colors.white,
              minimumSize: const Size(0, 48),
            ),
            icon: const Icon(Icons.payments_outlined, size: 15),
            label: Text(
              sw ? 'Lipa' : 'Pay',
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
          ),
        if (invoice.status != InvoiceStatus.cancelled && invoice.status != InvoiceStatus.paid)
          OutlinedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              InvoiceActionDialogs.showVoidDialog(
                context,
                invoice: invoice,
                state: state,
                onCompleted: onRefresh,
              );
            },
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: AppColors.dangerRed.withValues(alpha: 0.5)),
              foregroundColor: AppColors.dangerRed,
              minimumSize: const Size(0, 44),
            ),
            icon: const Icon(Icons.cancel_outlined, size: 14),
            label: Text(sw ? 'Futa' : 'Void', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          ),
      ],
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

class _InvoiceLifecycleCard extends StatelessWidget {
  final Invoice invoice;
  final bool isSwahili;

  const _InvoiceLifecycleCard({
    required this.invoice,
    required this.isSwahili,
  });

  @override
  Widget build(BuildContext context) {
    final sw = isSwahili;
    final total = invoice.grandTotal;
    final paid = invoice.amountPaid;
    final ratio = total > 0 ? (paid / total).clamp(0.0, 1.0) : (invoice.status == InvoiceStatus.paid ? 1.0 : 0.0);
    final pct = (ratio * 100).round();

    final isDraft = invoice.status == InvoiceStatus.draft;
    final isCancelled = invoice.status == InvoiceStatus.cancelled;
    final isPaid = invoice.status == InvoiceStatus.paid || (total > 0 && invoice.balanceDue <= 0.01);

    final barColor = (isCancelled || invoice.isOverdue || invoice.status == InvoiceStatus.overdue)
        ? AppColors.dangerRed
        : (isPaid ? AppColors.successGreen : AppColors.warningAmber);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.subtleSurface,
        borderRadius: AppRadius.radiusMd,
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                sw ? 'MAENDELEO' : 'PROGRESS',
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                  color: AppColors.textMuted,
                ),
              ),
              Text(
                isCancelled
                    ? (sw ? 'Imefutwa' : 'Void')
                    : (isPaid ? '100% ${sw ? "Imelipwa" : "Paid"}' : '$pct% ${sw ? "Imelipwa" : "Paid"}'),
                style: AppTypography.tabularStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: barColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: isCancelled ? 0 : ratio,
              minHeight: 7,
              backgroundColor: AppColors.borderLight,
              color: barColor,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _TimelineStep(
                label: sw ? 'Imetolewa' : 'Issued',
                date: invoice.issueDate.toString().split(' ')[0],
                done: !isDraft,
                color: AppColors.successGreen,
              ),
              _TimelineStep(
                label: sw ? 'Imetumwa' : 'Sent',
                date: isDraft ? (sw ? 'Rasimu' : 'Draft') : (sw ? 'Mteja' : 'Client'),
                done: !isDraft && !isCancelled,
                color: AppColors.warningAmber,
              ),
              _TimelineStep(
                label: sw ? 'Malipo' : 'Paid',
                date: isPaid
                    ? (sw ? 'Kamili' : 'Paid')
                    : (invoice.payments.isNotEmpty
                        ? '${invoice.payments.length}x'
                        : (sw ? 'Inasubiri' : 'Waiting')),
                done: isPaid,
                color: isPaid ? AppColors.successGreen : barColor,
                isLast: true,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TimelineStep extends StatelessWidget {
  final String label;
  final String date;
  final bool done;
  final Color color;
  final bool isLast;

  const _TimelineStep({
    required this.label,
    required this.date,
    required this.done,
    required this.color,
    this.isLast = false,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Row(
        children: [
          Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: done ? color : Colors.white,
              border: Border.all(color: done ? color : AppColors.borderMedium, width: 2),
            ),
            child: done ? const Icon(Icons.check, size: 11, color: Colors.white) : null,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                Text(date, style: const TextStyle(fontSize: 10, color: AppColors.textMuted)),
              ],
            ),
          ),
          if (!isLast)
            Container(
              width: 12,
              height: 1.5,
              margin: const EdgeInsets.only(right: 6),
              color: done ? color.withValues(alpha: 0.5) : AppColors.borderLight,
            ),
        ],
      ),
    );
  }
}
