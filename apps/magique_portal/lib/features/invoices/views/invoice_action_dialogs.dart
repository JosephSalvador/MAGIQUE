import 'package:flutter/material.dart';
import 'package:magique_core/core/models/invoice_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_core/core/state/invoice_state.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/core/utils/responsive.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';
import 'package:magique_ui/shared/widgets/common_widgets.dart';

/// Shared dialogs for Payment Registration, Pro-Forma/Quotation Conversion,
/// Document Voiding, and Credit Note Issuance across Pipeline & Detail Drawer.
class InvoiceActionDialogs {
  static const List<String> paymentMethods = [
    'Bank Transfer',
    'M-Pesa / Lipa Namba',
    'Tigo Pesa',
    'Airtel Money',
    'Cash',
    'Cheque',
  ];

  static Future<void> showPaymentDialog(
    BuildContext context, {
    required Invoice invoice,
    required InvoiceState state,
    required VoidCallback onCompleted,
  }) async {
    final sw = state.appState.isSwahili;
    final messenger = ScaffoldMessenger.of(context);
    final amountController = TextEditingController(
      text: invoice.balanceDue.toStringAsFixed(invoice.currencyCode == 'TZS' ? 0 : 2),
    );
    final referenceController = TextEditingController();
    String selectedMethod = paymentMethods.first;
    String? errorText;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          insetPadding: Responsive.dialogInsetPadding(ctx),
          shape: RoundedRectangleBorder(borderRadius: AppRadius.radiusXl),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primaryBlueTint,
                  borderRadius: AppRadius.radiusMd,
                ),
                child: const Icon(Icons.payments_rounded, color: AppColors.primaryBlue, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sw ? 'Rekodi Malipo' : 'Register Payment',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                    ),
                    Text(
                      '${invoice.invoiceNumber} · ${invoice.clientDisplayName}',
                      style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: Responsive.dialogWidth(ctx, maxWidth: 440),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppColors.subtleSurface,
                      borderRadius: AppRadius.radiusMd,
                      border: Border.all(color: AppColors.borderLight),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          sw ? 'Salio Linalodaiwa:' : 'Balance Due:',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                        ),
                        Text(
                          invoice.formatAmount(invoice.balanceDue),
                          style: AppTypography.tabularStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w900,
                            color: AppColors.primaryBlue,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _quickFillChip(
                        label: sw ? 'Yote (100%)' : 'Full Balance',
                        onTap: () => setDlgState(() {
                          errorText = null;
                          amountController.text = invoice.balanceDue.toStringAsFixed(invoice.currencyCode == 'TZS' ? 0 : 2);
                        }),
                      ),
                      _quickFillChip(
                        label: '50%',
                        onTap: () => setDlgState(() {
                          errorText = null;
                          amountController.text = (invoice.balanceDue * 0.5).toStringAsFixed(invoice.currencyCode == 'TZS' ? 0 : 2);
                        }),
                      ),
                      _quickFillChip(
                        label: '25%',
                        onTap: () => setDlgState(() {
                          errorText = null;
                          amountController.text = (invoice.balanceDue * 0.25).toStringAsFixed(invoice.currencyCode == 'TZS' ? 0 : 2);
                        }),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  EnterpriseField(
                    label: '${sw ? "Kiasi Kilicholipwa" : "Amount Received"} (${invoice.currencyCode})',
                    required: true,
                    child: TextField(
                      controller: amountController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      style: AppTypography.tabularStyle(fontSize: 14, fontWeight: FontWeight.w700),
                      decoration: enterpriseInputDecoration(hintText: '0'),
                      onChanged: (_) {
                        if (errorText != null) setDlgState(() => errorText = null);
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  EnterpriseField(
                    label: sw ? 'Njia ya Malipo' : 'Payment Method',
                    required: true,
                    child: DropdownButtonFormField<String>(
                      value: selectedMethod,
                      isExpanded: true,
                      decoration: enterpriseInputDecoration(hintText: 'Select method'),
                      items: paymentMethods
                          .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                          .toList(),
                      onChanged: (val) => setDlgState(() => selectedMethod = val ?? paymentMethods.first),
                    ),
                  ),
                  const SizedBox(height: 12),
                  EnterpriseField(
                    label: sw ? 'Namba ya Muamala / Risiti (Hiari)' : 'Transaction Reference / Receipt #',
                    child: TextField(
                      controller: referenceController,
                      decoration: enterpriseInputDecoration(
                        hintText: 'e.g. CRDB-TXN-8821 or M-Pesa QK92...',
                      ),
                    ),
                  ),
                  if (errorText != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      errorText!,
                      style: const TextStyle(
                        color: AppColors.dangerRed,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(sw ? 'Ghairi' : 'Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final raw = amountController.text.trim().replaceAll(',', '');
                final amt = double.tryParse(raw) ?? 0.0;
                if (amt <= 0) {
                  setDlgState(() => errorText = sw ? 'Weka kiasi sahihi (> 0).' : 'Enter a valid amount greater than zero.');
                  return;
                }
                if (amt > invoice.balanceDue + 0.01) {
                  setDlgState(() => errorText = sw
                      ? 'Kiasi hakiwezi kuzidi salio la ${invoice.formatAmount(invoice.balanceDue)}.'
                      : 'Amount exceeds balance due (${invoice.formatAmount(invoice.balanceDue)}).');
                  return;
                }
                final refNote = referenceController.text.trim().isEmpty
                    ? 'PIN-verified $selectedMethod'
                    : referenceController.text.trim();
                Navigator.pop(ctx);

                final paid = await MagiqueStepUpPinDialog.show<bool>(
                  context: context,
                  title: sw ? 'Thibitisha Malipo' : 'Authorize Payment Receipt',
                  subtitle: sw
                      ? 'Ingiza PIN yako ya tarakimu 4 kuthibitisha malipo ya ${invoice.invoiceNumber}'
                      : 'Enter your 4-digit PIN to confirm receipt of payment for ${invoice.invoiceNumber}',
                  authorizerLabel: state.appState.currentPersona.name,
                  accentColor: AppColors.primaryBlue,
                  icon: Icons.payments_rounded,
                  summaryReceipt: {
                    'Invoice': invoice.invoiceNumber,
                    'Client': invoice.clientDisplayName,
                    'Amount': invoice.formatAmount(amt),
                    'Payment Method': selectedMethod,
                    'Reference': refNote,
                  },
                  onAuthorize: (pin) async {
                    if (ApiService.hasActiveSession) {
                      final res = await ApiService.registerInvoicePayment(
                        invoiceId: invoice.id,
                        amountTzs: amt,
                        paymentMethod: selectedMethod,
                        referenceNote: refNote,
                        pin: pin,
                      );
                      if (res['success'] == true) {
                        state.registerPayment(invoice.id, amt, selectedMethod, refNote, syncToApi: false);
                        return const StepUpAuthOutcome<bool>(success: true, data: true);
                      }
                      return StepUpAuthOutcome<bool>(
                        success: false,
                        error: res['error']?.toString() ?? 'Invalid Security PIN. Payment rejected.',
                      );
                    }
                    state.registerPayment(invoice.id, amt, selectedMethod, refNote, syncToApi: false);
                    return const StepUpAuthOutcome<bool>(success: true, data: true);
                  },
                );

                if (paid == true) {
                  onCompleted();
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text(
                        sw
                            ? 'Malipo ya ${invoice.formatAmount(amt)} yamerekodiwa!'
                            : 'Payment of ${invoice.formatAmount(amt)} recorded and signed with PIN!',
                      ),
                      backgroundColor: AppColors.successGreen,
                    ),
                  );
                }
              },
              child: Text(sw ? 'Thibitisha kwa PIN' : 'Confirm with PIN'),
            ),
          ],
        ),
      ),
    );
  }

  static Future<void> showConvertToTaxInvoiceDialog(
    BuildContext context, {
    required Invoice invoice,
    required InvoiceState state,
    required VoidCallback onCompleted,
  }) async {
    final sw = state.appState.isSwahili;
    final messenger = ScaffoldMessenger.of(context);
    final isQuotation = invoice.documentType == DocumentType.quotation;

    final converted = await MagiqueStepUpPinDialog.show<bool>(
      context: context,
      title: sw ? 'Thibitisha Kubadilisha Ankara' : 'Authorize Invoice Conversion',
      subtitle: sw
          ? 'Ingiza PIN kubadilisha ${invoice.invoiceNumber} kuwa Tax Invoice rasmi'
          : 'Enter your 4-digit PIN to convert ${invoice.invoiceNumber} to official Tax Invoice',
      authorizerLabel: state.appState.currentPersona.name,
      accentColor: AppColors.tealAccent,
      icon: Icons.transform_rounded,
      summaryReceipt: {
        isQuotation ? 'Quotation' : 'Pro-Forma': invoice.invoiceNumber,
        'Client': invoice.clientDisplayName,
        'Total Amount': invoice.formatAmount(invoice.grandTotal),
        'Currency': invoice.currencyCode,
      },
      onAuthorize: (pin) async {
        if (ApiService.hasActiveSession) {
          final res = await ApiService.convertProFormaToTaxInvoice(
            invoiceId: invoice.id,
            pin: pin,
          );
          if (res['success'] == true) {
            state.convertProFormaToTaxInvoice(invoice.id, syncToApi: false);
            return const StepUpAuthOutcome<bool>(success: true, data: true);
          }
          return StepUpAuthOutcome<bool>(
            success: false,
            error: res['error']?.toString() ?? 'Invalid Security PIN. Authorization denied.',
          );
        }
        state.convertProFormaToTaxInvoice(invoice.id, syncToApi: false);
        return const StepUpAuthOutcome<bool>(success: true, data: true);
      },
    );

    if (converted == true) {
      onCompleted();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            sw
                ? '${invoice.invoiceNumber} imebadilishwa kuwa Tax Invoice rasmi!'
                : 'Document ${invoice.invoiceNumber} converted to official Tax Invoice!',
          ),
          backgroundColor: AppColors.successGreen,
        ),
      );
    }
  }

  static Future<void> showVoidDialog(
    BuildContext context, {
    required Invoice invoice,
    required InvoiceState state,
    required VoidCallback onCompleted,
  }) async {
    final sw = state.appState.isSwahili;
    final messenger = ScaffoldMessenger.of(context);
    final reasonController = TextEditingController();
    String? errorText;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          insetPadding: Responsive.dialogInsetPadding(ctx),
          shape: RoundedRectangleBorder(borderRadius: AppRadius.radiusXl),
          title: Text(
            '${sw ? "Futa / Batilisha" : "Void"} ${invoice.invoiceNumber}',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
          content: SizedBox(
            width: Responsive.dialogWidth(ctx, maxWidth: 400),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (invoice.amountPaid > 0)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.dangerBg,
                      borderRadius: AppRadius.radiusMd,
                      border: Border.all(color: AppColors.dangerRed.withValues(alpha: 0.35)),
                    ),
                    child: Text(
                      sw
                          ? 'Ankara hii tayari ina malipo ya ${invoice.formatAmount(invoice.amountPaid)}. Tumia Credit Note badala yake.'
                          : 'This invoice already has recorded payments (${invoice.formatAmount(invoice.amountPaid)}). Issue a Credit Note instead of voiding.',
                      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.dangerRed),
                    ),
                  ),
                EnterpriseField(
                  label: sw ? 'Sababu ya Kufuta Hati' : 'Reason for Cancellation',
                  required: true,
                  child: TextField(
                    controller: reasonController,
                    maxLines: 2,
                    decoration: enterpriseInputDecoration(
                      hintText: sw ? 'Mfano: Imekosewa, mteja ameghairi...' : 'e.g. Client requested revision, duplicate entry',
                    ),
                    onChanged: (_) {
                      if (errorText != null) setDlgState(() => errorText = null);
                    },
                  ),
                ),
                if (errorText != null) ...[
                  const SizedBox(height: 8),
                  Text(errorText!, style: const TextStyle(color: AppColors.dangerRed, fontSize: 12, fontWeight: FontWeight.w600)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(sw ? 'Ghairi' : 'Cancel')),
            ElevatedButton(
              onPressed: invoice.amountPaid > 0
                  ? null
                  : () async {
                      final reason = reasonController.text.trim();
                      if (reason.isEmpty) {
                        setDlgState(() => errorText = sw ? 'Sababu inahitajika.' : 'Cancellation reason is required.');
                        return;
                      }
                      Navigator.pop(ctx);
                      await state.voidInvoice(invoice.id, reason: reason);
                      onCompleted();
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text(
                            sw
                                ? 'Hati ${invoice.invoiceNumber} imefutwa (Voided).'
                                : 'Document ${invoice.invoiceNumber} cancelled/voided.',
                          ),
                          backgroundColor: AppColors.dangerRed,
                        ),
                      );
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.dangerRed,
                foregroundColor: Colors.white,
              ),
              child: Text(sw ? 'Futa Hati' : 'Void Document'),
            ),
          ],
        ),
      ),
    );
  }

  static Future<void> showCreditNoteDialog(
    BuildContext context, {
    required Invoice invoice,
    required InvoiceState state,
    required VoidCallback onCompleted,
  }) async {
    final sw = state.appState.isSwahili;
    final messenger = ScaffoldMessenger.of(context);
    final amountController = TextEditingController(
      text: invoice.grandTotal.toStringAsFixed(invoice.currencyCode == 'TZS' ? 0 : 2),
    );
    final reasonController = TextEditingController();
    bool applyVat = invoice.totalVat > 0;
    String? errorText;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          insetPadding: Responsive.dialogInsetPadding(ctx),
          shape: RoundedRectangleBorder(borderRadius: AppRadius.radiusXl),
          title: Text(
            sw ? 'Toa Credit Note (${invoice.invoiceNumber})' : 'Issue Credit Note — ${invoice.invoiceNumber}',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
          content: SizedBox(
            width: Responsive.dialogWidth(ctx, maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                EnterpriseField(
                  label: '${sw ? "Kiasi cha Marekebisho" : "Credit Amount"} (${invoice.currencyCode})',
                  required: true,
                  child: TextField(
                    controller: amountController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    style: AppTypography.tabularStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                    decoration: enterpriseInputDecoration(hintText: '0'),
                  ),
                ),
                const SizedBox(height: 10),
                CheckboxListTile(
                  value: applyVat,
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text(
                    sw ? 'Jumuisha marekebisho ya VAT (18%)' : 'Includes 18% VAT adjustment',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  onChanged: (v) => setDlgState(() => applyVat = v ?? true),
                ),
                const SizedBox(height: 6),
                EnterpriseField(
                  label: sw ? 'Sababu ya Credit Note' : 'Reason for Credit Adjustment',
                  required: true,
                  child: TextField(
                    controller: reasonController,
                    maxLines: 2,
                    decoration: enterpriseInputDecoration(
                      hintText: sw ? 'Mfano: Vifaa vilirejeshwa mapema / punguzo' : 'e.g. Returned gear / billing adjustment',
                    ),
                  ),
                ),
                if (errorText != null) ...[
                  const SizedBox(height: 8),
                  Text(errorText!, style: const TextStyle(color: AppColors.dangerRed, fontSize: 12, fontWeight: FontWeight.w600)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(sw ? 'Ghairi' : 'Cancel')),
            ElevatedButton(
              onPressed: () {
                final amt = double.tryParse(amountController.text.trim().replaceAll(',', '')) ?? 0.0;
                final reason = reasonController.text.trim();
                if (amt <= 0) {
                  setDlgState(() => errorText = sw ? 'Weka kiasi sahihi (> 0).' : 'Enter a valid credit amount.');
                  return;
                }
                if (reason.isEmpty) {
                  setDlgState(() => errorText = sw ? 'Sababu inahitajika.' : 'Reason is required.');
                  return;
                }
                final netUnitPrice = applyVat ? (amt / 1.18) : amt;
                final cn = state.issueCreditNote(
                  originalInvoice: invoice,
                  items: [
                    InvoiceLineItem(
                      id: 'cn-${DateTime.now().millisecondsSinceEpoch}',
                      description: 'Credit Adjustment against ${invoice.invoiceNumber}: $reason',
                      quantity: 1,
                      unitPrice: netUnitPrice,
                      applyVat: applyVat,
                    ),
                  ],
                  reason: reason,
                );
                Navigator.pop(ctx);
                onCompleted();
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(
                      sw
                          ? 'Credit Note ${cn.invoiceNumber} imetolewa!'
                          : 'Credit Note ${cn.invoiceNumber} issued for ${invoice.invoiceNumber}!',
                    ),
                    backgroundColor: AppColors.successGreen,
                  ),
                );
              },
              child: Text(sw ? 'Toa Credit Note' : 'Issue Credit Note'),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _quickFillChip({required String label, required VoidCallback onTap}) {
    return ActionChip(
      label: Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 0),
      visualDensity: VisualDensity.compact,
      onPressed: onTap,
    );
  }
}
