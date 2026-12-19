import 'dart:math';
import 'package:flutter/material.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_hardware/services/bar_bill.dart';
import 'package:magique_ui/magique_ui.dart';
import '../bar_ui_kit.dart';

/// Right-Panel payment collector for an active order, with optional frictionless
/// Guest Phone capture for automatic Hospitality CRM & Loyalty Stamps.
class PosCashierPaymentDialog extends StatefulWidget {
  final BarOrderModel order;
  final String? businessUnitId;
  final bool isSwahili;
  final VoidCallback onSuccess;
  final void Function(String message, {bool isError}) onNotify;

  const PosCashierPaymentDialog({
    super.key,
    required this.order,
    this.businessUnitId,
    required this.isSwahili,
    required this.onSuccess,
    required this.onNotify,
  });

  static Future<void> show({
    required BuildContext context,
    required BarOrderModel order,
    String? businessUnitId,
    required bool isSwahili,
    required VoidCallback onSuccess,
    required void Function(String message, {bool isError}) onNotify,
  }) {
    return MagiqueFormPanel.show<void>(
      context: context,
      width: 500,
      builder: (ctx) => PosCashierPaymentDialog(
        order: order,
        businessUnitId: businessUnitId,
        isSwahili: isSwahili,
        onSuccess: onSuccess,
        onNotify: onNotify,
      ),
    );
  }

  @override
  State<PosCashierPaymentDialog> createState() =>
      _PosCashierPaymentDialogState();
}

class _PosCashierPaymentDialogState extends State<PosCashierPaymentDialog> {
  String _method = 'Cash';
  late final TextEditingController _refCtrl;
  final _referenceForm = GlobalKey<FormState>();
  late final TextEditingController _amtCtrl;
  final _voucherCtrl = TextEditingController();
  final _guestPhoneCtrl = TextEditingController();
  final _guestNameCtrl = TextEditingController();
  bool _submitting = false;
  bool _applyingVoucher = false;
  late double _balanceDue;
  String? _appliedVoucher;
  String? _error;
  String? _paymentKey;
  String? _paymentRequestId;

  String paymentRequestId(double amount) {
    final key = '$amount|$_method|${_refCtrl.text.trim()}';
    if (_paymentKey != key) {
      _paymentKey = key;
      final random = Random.secure();
      _paymentRequestId = List.generate(
              16, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'))
          .join();
    }
    return _paymentRequestId!;
  }

  @override
  void initState() {
    super.initState();
    _refCtrl = TextEditingController();
    _balanceDue = widget.order.balanceDueTzs;
    _appliedVoucher = widget.order.appliedVoucherCode;
    _amtCtrl = TextEditingController(text: _balanceDue.toStringAsFixed(0));
  }

  @override
  void dispose() {
    _refCtrl.dispose();
    _amtCtrl.dispose();
    _voucherCtrl.dispose();
    _guestPhoneCtrl.dispose();
    _guestNameCtrl.dispose();
    super.dispose();
  }

  Future<void> _redeemVoucher() async {
    final code = _voucherCtrl.text.trim();
    if (code.isEmpty || _applyingVoucher) return;
    setState(() {
      _applyingVoucher = true;
      _error = null;
    });
    final res = await ApiService.redeemBarVoucher(
        orderId: widget.order.id, voucherCode: code);
    if (!mounted) return;
    setState(() => _applyingVoucher = false);
    if (res['success'] == true && res['data'] is Map<String, dynamic>) {
      final updated =
          BarOrderModel.fromJson(res['data'] as Map<String, dynamic>);
      setState(() {
        _balanceDue = updated.balanceDueTzs;
        _appliedVoucher = updated.appliedVoucherCode;
        _amtCtrl.text = _balanceDue.toStringAsFixed(0);
      });
      widget.onSuccess();
      widget
          .onNotify(widget.isSwahili ? 'Vocha imekubaliwa' : 'Voucher applied');
    } else {
      setState(() {
        _error = res['error']?.toString() ??
            (widget.isSwahili ? 'Vocha batili' : 'Invalid voucher');
      });
    }
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final sw = widget.isSwahili;
    final amt = double.tryParse(_amtCtrl.text.trim()) ?? double.nan;
    if (_method != 'Cash' && _referenceForm.currentState?.validate() != true) {
      return;
    }
    if (amt > _balanceDue) {
      setState(() => _error = sw
          ? 'Kiasi kimezidi deni. Salio ni ${BarClassic.tzs(_balanceDue)}.'
          : 'Enter up to ${BarClassic.tzs(_balanceDue)}.');
      return;
    }
    if (!amt.isFinite || amt <= 0) {
      setState(
          () => _error = sw ? 'Weka kiasi sahihi.' : 'Enter valid amount.');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });

    final pin = await BarClassic.promptPin(
      context,
      title: sw ? 'Thibitisha pesa ulizopokea' : 'Confirm money received',
      subtitle: '${widget.order.orderNumber}  $_method  ${BarClassic.tzs(amt)}',
      isSwahili: sw,
    );
    if (!mounted) return;
    if (pin == null) {
      setState(() => _submitting = false);
      return;
    }
    final res = await ApiService.recordBarOrderPayment(
      clientRequestId: paymentRequestId(amt),
      pin: pin,
      orderId: widget.order.id,
      amountTzs: amt,
      paymentMethod: _method,
      referenceCode: (_method == 'Cash' || _refCtrl.text.trim().isEmpty)
          ? null
          : _refCtrl.text.trim(),
    );

    // Frictionless CRM: if cashier entered optional guest phone, upsert guest profile automatically
    final guestPhone = _guestPhoneCtrl.text.trim();
    if (res['success'] == true &&
        guestPhone.length >= 9 &&
        widget.businessUnitId != null &&
        widget.businessUnitId!.isNotEmpty) {
      final guestName = _guestNameCtrl.text.trim().isNotEmpty
          ? _guestNameCtrl.text.trim()
          : (sw ? 'Mgeni $guestPhone' : 'Guest $guestPhone');
      await ApiService.upsertBarGuest(
        businessUnitId: widget.businessUnitId!,
        fullName: guestName,
        phoneNumber: guestPhone,
        marketingOptIn: true,
      );
    }

    if (!mounted) return;
    setState(() => _submitting = false);

    if (res['success'] == true) {
      Navigator.pop(context);
      widget.onSuccess();
      final local = res['data'];
      if (local is Map && local['localPending'] == true && local['paymentStatus'] == 'Paid' && BarBill.windows) {
        final waiting = widget.order.tickets.where((t) => t.status == 'AwaitingPayment').map((t) => t.id).toSet();
        for (final raw in (local['tickets'] as List? ?? []).whereType<Map>()) {
          if (!waiting.contains(raw['id'])) continue;
          try {
            final ticket = BarStationTicketModel.fromJson(Map<String, dynamic>.from(raw));
            final printer = await BarBill.stationPrinter(ticket.stationId);
            if (printer == null) throw StateError('Printer unavailable');
            await BarBill.printStationTicket(ticket, printer);
          } catch (_) {
            widget.onNotify(sw ? 'Malipo yamehifadhiwa. Kagua printa ya kaunta.'
                : 'Payment saved. Check the counter printer.', isError: true);
          }
        }
      }
      if (widget.businessUnitId != null &&
          BarBill.windows) {
        final receipt = await ApiService.barControls(widget.businessUnitId!,
            action: 'till/receipt',
            body: {
              'stationId': widget.businessUnitId,
              'ticketId': widget.order.id,
              'collectorId': ApiService.currentUserId
            });
        if (receipt['billSnapshot'] != null) {
          try {
            await BarBill.printPaymentReceipt(
                widget.businessUnitId!, receipt['billSnapshot'] as String);
          } catch (_) {
            widget.onNotify(
                sw
                    ? 'Malipo yamehifadhiwa. Chagua printa kwenye POS.'
                    : 'Payment saved. Choose the printer on POS.',
                isError: true);
          }
        }
      }
      widget.onNotify(
        sw
            ? (guestPhone.length >= 9
                ? 'Malipo sawa ($_method) · ${widget.order.orderNumber} · Mgeni ameongezwa CRM'
                : 'Malipo sawa ($_method) · ${widget.order.orderNumber}')
            : (guestPhone.length >= 9
                ? 'Paid ($_method) · ${widget.order.orderNumber} · Guest saved to CRM'
                : 'Paid ($_method) · ${widget.order.orderNumber}'),
      );
    } else {
      setState(() {
        _error = res['error']?.toString() ??
            (sw ? 'Malipo yameshindwa' : 'Payment failed');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;
    final order = widget.order;

    return MagiqueStepFormScaffold(
      title: sw
          ? 'Pokea Malipo · ${shortOrder(order.orderNumber)}'
          : 'Collect Payment · ${shortOrder(order.orderNumber)}',
      subtitle: '${order.tableOrTabLabel} · ${BarClassic.tzs(_balanceDue)}',
      icon: Icons.payments_rounded,
      iconColor: AppColors.successGreen,
      steps: [sw ? 'Malipo' : 'Payment'],
      currentStep: 0,
      hasDoneStep: false,
      errorMessage: _error,
      isSubmitting: _submitting,
      submitLabel: sw ? 'Thibitisha Malipo' : 'Confirm Payment',
      onClose: () => Navigator.pop(context),
      onSubmit: _submit,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.successBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                  color: AppColors.successGreen.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                Text(
                  sw ? 'Jumla ya Kulipa:' : 'Balance Due:',
                  style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textSecondary),
                ),
                const Spacer(),
                Text(
                  BarClassic.tzs(_balanceDue),
                  style: AppTypography.tabularStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: AppColors.successGreen),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (_appliedVoucher != null)
            Align(
              alignment: Alignment.centerLeft,
              child: Chip(
                backgroundColor: AppColors.successBg,
                label: Text('🎟️ $_appliedVoucher',
                    style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.successGreen)),
              ),
            )
          else
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _voucherCtrl,
                    decoration: InputDecoration(
                      labelText: sw
                          ? 'Vocha ya Punguzo (Hiari)'
                          : 'Voucher (Optional)',
                      hintText: 'VIP-4821',
                      isDense: true,
                      border:
                          OutlineInputBorder(borderRadius: AppRadius.radiusSm),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  height: 46,
                  child: OutlinedButton(
                    onPressed: _applyingVoucher ? null : _redeemVoucher,
                    child: Text(
                        _applyingVoucher ? '...' : (sw ? 'Tumia' : 'Apply')),
                  ),
                ),
              ],
            ),
          const SizedBox(height: 16),
          Text(
            sw ? 'Njia ya Malipo' : 'Payment Method',
            style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: ['Cash', 'M-Pesa', 'Mixx by Yas', 'Airtel Money', 'Card']
                .map((m) {
              final active = _method == m;
              return ChoiceChip(
                label: Text(
                  m == 'Cash' ? (sw ? 'Taslimu (Cash)' : 'Cash') : m,
                  style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: active ? Colors.white : BarClassic.ink),
                ),
                selected: active,
                selectedColor: AppColors.primaryBlue,
                backgroundColor: BarClassic.subtleSurface,
                onSelected: (_) => setState(() {
                  if (_method != m) _refCtrl.clear();
                  _method = m;
                }),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _amtCtrl,
            keyboardType: TextInputType.number,
            style: AppTypography.tabularStyle(
                fontSize: 16, fontWeight: FontWeight.w800),
            decoration: InputDecoration(
              labelText:
                  sw ? 'Kiasi Kilichopokelewa (TZS)' : 'Amount Received (TZS)',
              prefixText: 'TZS ',
              border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
            ),
          ),
          if (_method != 'Cash') ...[
            const SizedBox(height: 12),
            Form(
              key: _referenceForm,
              child: TextFormField(
                controller: _refCtrl,
                textCapitalization: TextCapitalization.characters,
                validator: (value) {
                  final code = value?.trim() ?? '';
                  if (code.isEmpty) return null;
                  if (code.length > 120 || RegExp(r'\s').hasMatch(code)) {
                    return sw
                        ? 'Weka namba bila nafasi'
                        : 'Enter a reference without spaces';
                  }
                  return null;
                },
                decoration: InputDecoration(
                  labelText: sw
                      ? 'Namba ya muamala (Hiari)'
                      : 'Transaction reference (Optional)',
                  helperText: sw
                      ? 'Hakikisha pesa imeingia kwenye akaunti ya biashara kabla ya kuendelea.'
                      : 'Check the business account for the payment before continuing.',
                  helperMaxLines: 4,
                  border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(Icons.loyalty_outlined,
                        size: 16, color: AppColors.primaryBlue),
                    const SizedBox(width: 6),
                    Text(
                      sw
                          ? 'Stempu & Ufuatiliaji wa Mteja (Hiari)'
                          : 'Guest Loyalty & CRM (Optional)',
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primaryBlue),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _guestPhoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: InputDecoration(
                          labelText: sw ? 'Simu ya Mteja' : 'Guest Phone',
                          hintText: '07XX XXX XXX',
                          isDense: true,
                          border: OutlineInputBorder(
                              borderRadius: AppRadius.radiusSm),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _guestNameCtrl,
                        decoration: InputDecoration(
                          labelText: sw ? 'Jina (Hiari)' : 'Name (Optional)',
                          isDense: true,
                          border: OutlineInputBorder(
                              borderRadius: AppRadius.radiusSm),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
