import 'package:flutter/material.dart';
import 'package:magique_core/core/models/invoice_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_core/core/state/invoice_state.dart';
import 'package:magique_ui/magique_ui.dart';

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

    int step = 0;

    await MagiqueFormPanel.show<void>(
      context: context,
      width: 520,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => MagiqueStepFormScaffold(
          title: sw ? 'Rekodi Malipo' : 'Record Payment',
          subtitle: '${invoice.invoiceNumber} · ${invoice.clientDisplayName}',
          icon: Icons.payments_rounded,
          iconColor: AppColors.successGreen,
          steps: sw ? const ['Kiasi & Njia', 'Risiti & Thibitisha', 'Tayari'] : const ['Amount & Method', 'Reference & PIN', 'Done'],
          currentStep: step,
          errorMessage: errorText,
          submitLabel: sw ? 'Thibitisha & Rekodi' : 'Authorize & Record',
          onClose: () => Navigator.pop(ctx),
          onBack: () => setDlgState(() {
            errorText = null;
            step = (step - 1).clamp(0, 2);
          }),
          onStepTap: (i) => setDlgState(() {
            errorText = null;
            step = i;
          }),
          onNext: () {
            final raw = amountController.text.trim().replaceAll(',', '');
            final amt = double.tryParse(raw) ?? 0.0;
            if (amt <= 0) {
              setDlgState(() => errorText = sw ? 'Weka kiasi sahihi' : 'Enter valid amount');
              return;
            }
            if (amt > invoice.balanceDue + 0.01) {
              setDlgState(() => errorText = sw
                  ? 'Kinazidi salio (${invoice.formatAmount(invoice.balanceDue)})'
                  : 'Exceeds balance (${invoice.formatAmount(invoice.balanceDue)})');
              return;
            }
            setDlgState(() {
              errorText = null;
              step = 1;
            });
          },
          onSubmit: () async {
            final raw = amountController.text.trim().replaceAll(',', '');
            final amt = double.tryParse(raw) ?? 0.0;
            final refNote = referenceController.text.trim().isEmpty
                ? selectedMethod
                : referenceController.text.trim();

            final paid = await MagiqueStepUpPinDialog.show<bool>(
              context: ctx,
              title: sw ? 'Thibitisha Malipo' : 'Confirm Payment',
              subtitle: invoice.invoiceNumber,
              isSwahili: sw,
              authorizerLabel: state.appState.currentPersona.name,
              accentColor: AppColors.successGreen,
              icon: Icons.payments_rounded,
              summaryReceipt: {
                sw ? 'Ankara' : 'Invoice': invoice.invoiceNumber,
                sw ? 'Mteja' : 'Client': invoice.clientDisplayName,
                sw ? 'Kiasi' : 'Amount': invoice.formatAmount(amt),
                sw ? 'Njia' : 'Method': selectedMethod,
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
                    error: res['error']?.toString() ?? (sw ? 'PIN si sahihi' : 'Wrong PIN'),
                  );
                }
                state.registerPayment(invoice.id, amt, selectedMethod, refNote, syncToApi: false);
                return const StepUpAuthOutcome<bool>(success: true, data: true);
              },
            );

            if (paid == true) {
              onCompleted();
              setDlgState(() => step = 2);
              messenger.showSnackBar(
                SnackBar(
                  content: Text(
                    sw
                        ? 'Malipo Yamerekodiwa (${invoice.formatAmount(amt)})'
                        : 'Payment Recorded (${invoice.formatAmount(amt)})',
                  ),
                  backgroundColor: AppColors.successGreen,
                ),
              );
            }
          },
          child: step == 0
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: AppColors.subtleSurface,
                        borderRadius: AppRadius.radiusMd,
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            sw ? 'Salio:' : 'Balance Due:',
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                          ),
                          Text(
                            invoice.formatAmount(invoice.balanceDue),
                            style: AppTypography.tabularStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w900,
                              color: AppColors.dangerRed,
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
                          label: sw ? 'Yote (100%)' : '100%',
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
                      label: '${sw ? "Kiasi" : "Amount"} (${invoice.currencyCode})',
                      required: true,
                      child: TextField(
                        controller: amountController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        style: AppTypography.tabularStyle(fontSize: 14, fontWeight: FontWeight.w700),
                        decoration: enterpriseInputDecoration(hintText: '0'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    EnterpriseField(
                      label: sw ? 'Njia ya Malipo' : 'Payment Method',
                      required: true,
                      child: DropdownButtonFormField<String>(
                        value: selectedMethod,
                        isExpanded: true,
                        decoration: enterpriseInputDecoration(hintText: sw ? 'Chagua' : 'Select'),
                        items: paymentMethods
                            .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                            .toList(),
                        onChanged: (val) => setDlgState(() => selectedMethod = val ?? paymentMethods.first),
                      ),
                    ),
                  ],
                )
              : step == 1
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        EnterpriseField(
                          label: sw ? 'Namba ya Risiti / Kumbukumbu' : 'Reference #',
                          child: TextField(
                            controller: referenceController,
                            decoration: enterpriseInputDecoration(
                              hintText: sw ? 'mf. MPESA-9932 (Hiari)' : 'Optional',
                            ),
                          ),
                        ),
                      ],
                    )
                  : MagiqueStepDoneView(
                      title: sw ? 'Malipo Yamerekodiwa!' : 'Payment Recorded!',
                      summaryItems: [
                        MapEntry(sw ? 'Ankara' : 'Invoice', invoice.invoiceNumber),
                        MapEntry(sw ? 'Njia' : 'Method', selectedMethod),
                        MapEntry(sw ? 'Kiasi' : 'Amount', '${invoice.currencyCode} ${amountController.text.trim()}'),
                      ],
                    ),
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
      title: sw ? 'Badili Ankara' : 'Convert Invoice',
      subtitle: invoice.invoiceNumber,
      isSwahili: sw,
      authorizerLabel: state.appState.currentPersona.name,
      accentColor: AppColors.warningAmber,
      icon: Icons.transform_rounded,
      summaryReceipt: {
        isQuotation ? (sw ? 'Nukuu' : 'Quote') : 'Pro-Forma': invoice.invoiceNumber,
        sw ? 'Mteja' : 'Client': invoice.clientDisplayName,
        sw ? 'Jumla' : 'Total': invoice.formatAmount(invoice.grandTotal),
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
            error: res['error']?.toString() ?? (sw ? 'PIN si sahihi' : 'Wrong PIN'),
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
                ? 'Imebadilishwa (${invoice.invoiceNumber})'
                : 'Converted (${invoice.invoiceNumber})',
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

    int step = 0;

    await MagiqueFormPanel.show<void>(
      context: context,
      width: 480,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => MagiqueStepFormScaffold(
          title: '${sw ? "Futa Ankara" : "Void Invoice"} · ${invoice.invoiceNumber}',
          icon: Icons.cancel_outlined,
          iconColor: AppColors.dangerRed,
          steps: sw ? const ['Sababu', 'Thibitisha', 'Tayari'] : const ['Reason', 'Confirm', 'Done'],
          currentStep: step,
          errorMessage: errorText,
          canProceed: invoice.amountPaid <= 0,
          submitLabel: sw ? 'Futa Ankara' : 'Void Invoice',
          onClose: () => Navigator.pop(ctx),
          onBack: () => setDlgState(() => step = (step - 1).clamp(0, 2)),
          onStepTap: (i) => setDlgState(() => step = i),
          onNext: () {
            if (reasonController.text.trim().isEmpty) {
              setDlgState(() => errorText = sw ? 'Weka sababu' : 'Reason required');
              return;
            }
            setDlgState(() {
              errorText = null;
              step = 1;
            });
          },
          onSubmit: () async {
            final reason = reasonController.text.trim();
            await state.voidInvoice(invoice.id, reason: reason);
            onCompleted();
            setDlgState(() => step = 2);
            messenger.showSnackBar(
              SnackBar(
                content: Text(
                  sw ? 'Imefutwa (${invoice.invoiceNumber})' : 'Voided (${invoice.invoiceNumber})',
                ),
                backgroundColor: AppColors.dangerRed,
              ),
            );
          },
          child: step == 0
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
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
                              ? 'Ina malipo (${invoice.formatAmount(invoice.amountPaid)}). Tumia Credit Note.'
                              : 'Has payments (${invoice.formatAmount(invoice.amountPaid)}). Use Credit Note.',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.dangerRed),
                        ),
                      ),
                    EnterpriseField(
                      label: sw ? 'Sababu ya Kufuta' : 'Reason',
                      required: true,
                      child: TextField(
                        controller: reasonController,
                        maxLines: 3,
                        decoration: enterpriseInputDecoration(hintText: sw ? 'mf. Imekosewa' : 'e.g. Cancelled'),
                      ),
                    ),
                  ],
                )
              : step == 1
                  ? Text(
                      sw
                          ? 'Unathibitisha kufuta ankara ${invoice.invoiceNumber}? Kitendo hiki kitarekodiwa kwenye Audit Trail.'
                          : 'Confirm voiding invoice ${invoice.invoiceNumber}? This action is logged in the Audit Trail.',
                      style: const TextStyle(fontSize: 13.5, color: AppColors.textPrimary),
                    )
                  : MagiqueStepDoneView(
                      title: sw ? 'Ankara Imefutwa!' : 'Invoice Voided!',
                      summaryItems: [
                        MapEntry(sw ? 'Ankara' : 'Invoice', invoice.invoiceNumber),
                        MapEntry(sw ? 'Sababu' : 'Reason', reasonController.text.trim()),
                      ],
                    ),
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

    int step = 0;
    String issuedCnNumber = '';

    await MagiqueFormPanel.show<void>(
      context: context,
      width: 500,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => MagiqueStepFormScaffold(
          title: 'Credit Note · ${invoice.invoiceNumber}',
          icon: Icons.note_alt_outlined,
          iconColor: AppColors.warningAmber,
          steps: sw ? const ['Kiasi & VAT', 'Sababu', 'Tayari'] : const ['Amount & VAT', 'Reason', 'Done'],
          currentStep: step,
          errorMessage: errorText,
          submitLabel: sw ? 'Toa Credit Note' : 'Issue Credit Note',
          onClose: () => Navigator.pop(ctx),
          onBack: () => setDlgState(() => step = (step - 1).clamp(0, 2)),
          onStepTap: (i) => setDlgState(() => step = i),
          onNext: () {
            final amt = double.tryParse(amountController.text.trim().replaceAll(',', '')) ?? 0.0;
            if (amt <= 0) {
              setDlgState(() => errorText = sw ? 'Weka kiasi sahihi' : 'Enter valid amount');
              return;
            }
            setDlgState(() {
              errorText = null;
              step = 1;
            });
          },
          onSubmit: () {
            final amt = double.tryParse(amountController.text.trim().replaceAll(',', '')) ?? 0.0;
            final reason = reasonController.text.trim();
            if (reason.isEmpty) {
              setDlgState(() => errorText = sw ? 'Weka sababu' : 'Reason required');
              return;
            }
            final netUnitPrice = applyVat ? (amt / 1.18) : amt;
            final cn = state.issueCreditNote(
              originalInvoice: invoice,
              items: [
                InvoiceLineItem(
                  id: 'cn-${DateTime.now().millisecondsSinceEpoch}',
                  description: 'Credit ${invoice.invoiceNumber}: $reason',
                  quantity: 1,
                  unitPrice: netUnitPrice,
                  applyVat: applyVat,
                ),
              ],
              reason: reason,
            );
            issuedCnNumber = cn.invoiceNumber;
            onCompleted();
            setDlgState(() => step = 2);
            messenger.showSnackBar(
              SnackBar(
                content: Text(
                  sw
                      ? 'Risiti ya Mkopo: ${cn.invoiceNumber}'
                      : 'Credit Note: ${cn.invoiceNumber}',
                ),
                backgroundColor: AppColors.successGreen,
              ),
            );
          },
          child: step == 0
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    EnterpriseField(
                      label: '${sw ? "Kiasi" : "Amount"} (${invoice.currencyCode})',
                      required: true,
                      child: TextField(
                        controller: amountController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        style: AppTypography.tabularStyle(fontSize: 14, fontWeight: FontWeight.w700),
                        decoration: enterpriseInputDecoration(hintText: '0'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    CheckboxListTile(
                      value: applyVat,
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      title: Text(
                        sw ? 'Inajumuisha VAT (18%)' : 'Includes 18% VAT',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                      onChanged: (v) => setDlgState(() => applyVat = v ?? true),
                    ),
                  ],
                )
              : step == 1
                  ? EnterpriseField(
                      label: sw ? 'Sababu ya Credit Note' : 'Reason',
                      required: true,
                      child: TextField(
                        controller: reasonController,
                        maxLines: 3,
                        decoration: enterpriseInputDecoration(hintText: sw ? 'mf. Punguzo la bei' : 'e.g. Adjustment'),
                      ),
                    )
                  : MagiqueStepDoneView(
                      title: sw ? 'Credit Note Imetolewa!' : 'Credit Note Issued!',
                      summaryItems: [
                        MapEntry('Credit Note', issuedCnNumber),
                        MapEntry(sw ? 'Ankara' : 'Invoice', invoice.invoiceNumber),
                        MapEntry(sw ? 'Kiasi' : 'Amount', '${invoice.currencyCode} ${amountController.text.trim()}'),
                      ],
                    ),
        ),
      ),
    );
  }

  static Widget _quickFillChip({required String label, required VoidCallback onTap}) {
    return ActionChip(
      label: Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      onPressed: onTap,
    );
  }
}
