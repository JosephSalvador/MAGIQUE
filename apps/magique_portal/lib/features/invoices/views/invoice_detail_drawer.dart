import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:magique_core/core/models/invoice_models.dart';
import 'package:magique_hardware/services/industrial_label_service.dart';
import 'package:magique_hardware/services/network_printer_service.dart';
import 'package:magique_core/core/state/invoice_state.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';
import 'package:magique_ui/shared/widgets/common_widgets.dart';
import 'package:magique_billing_ui/magique_billing_ui.dart';
import 'direct_receipt_print_dialog.dart';
import 'invoice_action_dialogs.dart';

class InvoiceDetailDrawer {
  static Future<void> show(
    BuildContext context, {
    required Invoice invoice,
    required InvoiceState state,
    required VoidCallback onRefresh,
    ValueChanged<Invoice>? onEditInvoice,
    ValueChanged<Invoice>? onDuplicateInvoice,
  }) {
    final sw = state.appState.isSwahili;

    return MagiqueDetailDrawer.show(
      context,
      title: invoice.invoiceNumber,
      subtitle: '${invoice.clientDisplayName} · ${invoice.businessUnitName}',
      icon: Icons.receipt_long_rounded,
      iconColor: invoice.status == InvoiceStatus.cancelled ? AppColors.dangerRed : AppColors.primaryBlue,
      badge: StatusBadge(status: invoice.formattedStatus),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Financial Strip: Grand Total, Paid, Balance Due
          Row(
            children: [
              Expanded(
                child: _InvoiceMetricTile(
                  label: sw ? 'JUMLA KUU' : 'GRAND TOTAL',
                  value: invoice.formatAmount(invoice.grandTotal),
                  valueColor: AppColors.textPrimary,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _InvoiceMetricTile(
                  label: sw ? 'ILIYOLIPWA' : 'AMOUNT PAID',
                  value: invoice.formatAmount(invoice.amountPaid),
                  valueColor: AppColors.successGreen,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _InvoiceMetricTile(
                  label: sw ? 'SALIO' : 'BALANCE DUE',
                  value: invoice.formatAmount(invoice.balanceDue),
                  valueColor: invoice.balanceDue > 0 && invoice.status != InvoiceStatus.cancelled
                      ? AppColors.dangerRed
                      : AppColors.successGreen,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),

          // Stripe-style Settlement Progress & Lifecycle Timeline
          _InvoiceLifecycleCard(invoice: invoice, isSwahili: sw),
          const SizedBox(height: AppSpacing.lg),

          // Invoice Metadata
          MagiqueDetailSection(
            title: sw ? 'Taarifa za Hati' : 'Invoice Details',
            children: [
              MagiqueDetailKeyValueRow(
                label: sw ? 'Mteja' : 'Client Name',
                value: invoice.clientDisplayName,
              ),
              if (invoice.clientTinDisplay != null && invoice.clientTinDisplay!.isNotEmpty)
                MagiqueDetailKeyValueRow(
                  label: 'Client TIN',
                  value: invoice.clientTinDisplay!,
                  isTabular: true,
                ),
              if (invoice.clientPoNumber != null && invoice.clientPoNumber!.isNotEmpty)
                MagiqueDetailKeyValueRow(
                  label: 'Client PO / LPO #',
                  value: invoice.clientPoNumber!,
                  isTabular: true,
                ),
              MagiqueDetailKeyValueRow(
                label: sw ? 'Tarehe ya Kutolewa' : 'Issue Date',
                value: invoice.issueDate.toString().split(' ')[0],
                isTabular: true,
              ),
              MagiqueDetailKeyValueRow(
                label: invoice.documentType == DocumentType.quotation
                    ? (sw ? 'Mwisho wa Ofa' : 'Valid Until')
                    : (sw ? 'Mwisho wa Malipo' : 'Due Date'),
                value: (invoice.documentType == DocumentType.quotation
                        ? (invoice.validUntil ?? invoice.dueDate)
                        : invoice.dueDate)
                    .toString()
                    .split(' ')[0],
                isTabular: true,
                valueColor: invoice.isOverdue ? AppColors.dangerRed : null,
              ),
              MagiqueDetailKeyValueRow(
                label: sw ? 'Aina ya Hati' : 'Document Type',
                value: invoice.documentType.label,
              ),
              MagiqueDetailKeyValueRow(
                label: sw ? 'Sarafu' : 'Currency',
                value: invoice.currencyCode == 'TZS'
                    ? 'TZS'
                    : '${invoice.currencyCode} (1 = ${formatTzs(invoice.exchangeRate)})',
              ),
              if (invoice.totalDiscount > 0)
                MagiqueDetailKeyValueRow(
                  label: sw ? 'Punguzo' : 'Discounts',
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
              title: sw ? 'Taarifa za Usafirishaji' : 'Dispatch Logistics',
              children: [
                if (invoice.gatePassNumber != null)
                  MagiqueDetailKeyValueRow(
                    label: 'Gate Pass #',
                    value: invoice.gatePassNumber!,
                    isTabular: true,
                  ),
                if (invoice.deliveredBy != null)
                  MagiqueDetailKeyValueRow(
                    label: sw ? 'Mwasilishaji' : 'Delivered By',
                    value: invoice.deliveredBy!,
                  ),
                if (invoice.vehicleReg != null)
                  MagiqueDetailKeyValueRow(
                    label: sw ? 'Gari' : 'Vehicle Reg',
                    value: invoice.vehicleReg!,
                    showDivider: false,
                  ),
              ],
            ),
          ],

          if (invoice.notes != null && invoice.notes!.trim().isNotEmpty) ...[
            const SizedBox(height: AppSpacing.lg),
            MagiqueDetailSection(
              title: sw ? 'Maelezo & Masharti' : 'Notes & Terms',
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
            title: '${sw ? "Vipengele" : "Line Items"} (${invoice.items.length})',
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
                              'Qty: ${invoice.items[i].quantity} × ${invoice.formatAmount(invoice.items[i].unitPrice)}'
                              '${invoice.items[i].discount > 0 ? " · Disc: ${invoice.formatAmount(invoice.items[i].effectiveDiscount)}" : ""}'
                              '${invoice.items[i].applyVat ? " · +18% VAT" : " · Exempt"}',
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
              title: '${sw ? "Historia ya Malipo" : "Payment Records"} (${invoice.payments.length})',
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
        if (onEditInvoice != null && invoice.isEditable)
          OutlinedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              onEditInvoice(invoice);
            },
            icon: const Icon(Icons.edit_outlined, size: 15, color: AppColors.primaryBlue),
            label: Text(sw ? 'Hariri' : 'Edit', style: const TextStyle(fontSize: 12)),
          ),
        if (onDuplicateInvoice != null)
          OutlinedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              onDuplicateInvoice(invoice);
            },
            icon: const Icon(Icons.copy_rounded, size: 15),
            label: Text(sw ? 'Nakili' : 'Duplicate', style: const TextStyle(fontSize: 12)),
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
              backgroundColor: AppColors.tealAccent,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.transform_rounded, size: 15),
            label: Text(
              sw ? 'Badilisha kuwa Ankara' : 'Convert to Tax Invoice',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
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
                  content: Text('Delivery Note / Waybill (${dn.invoiceNumber}) generated for dispatch!'),
                  backgroundColor: AppColors.successGreen,
                ),
              );
            },
            icon: const Icon(Icons.local_shipping_outlined, size: 15, color: AppColors.primaryBlue),
            label: Text(sw ? 'Delivery Note' : 'Delivery Note', style: const TextStyle(fontSize: 12)),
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
            label: Text(sw ? 'Credit Note' : 'Credit Note', style: const TextStyle(fontSize: 12)),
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
              backgroundColor: AppColors.primaryBlue,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.payments_outlined, size: 15),
            label: Text(
              sw ? 'Rekodi Malipo' : 'Register Payment',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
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

    final barColor = isCancelled
        ? AppColors.dangerRed
        : (isPaid ? AppColors.successGreen : (invoice.isOverdue ? AppColors.warningAmber : AppColors.primaryBlue));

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
                sw ? 'HATUA YA MALIPO & MFUATANO' : 'SETTLEMENT & LIFECYCLE',
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                  color: AppColors.textMuted,
                ),
              ),
              Text(
                isCancelled
                    ? (sw ? 'Imefutwa' : 'Cancelled')
                    : (isPaid ? '100% ${sw ? "Imelipwa" : "Settled"}' : '$pct% ${sw ? "Imelipwa" : "Paid"}'),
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
                color: AppColors.primaryBlue,
              ),
              _TimelineStep(
                label: sw ? 'Malipo' : 'Settled',
                date: isPaid
                    ? (sw ? 'Kamili' : 'Paid')
                    : (invoice.payments.isNotEmpty
                        ? '${invoice.payments.length}x'
                        : (sw ? 'Inasubiri' : 'Pending')),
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
