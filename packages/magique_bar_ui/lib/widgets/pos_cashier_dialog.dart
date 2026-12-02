import 'package:flutter/material.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_core/core/models/bar_models.dart';
import '../bar_ui_kit.dart';

/// Modal dialog for confirming and recording payment for an active order.
class PosCashierPaymentDialog extends StatefulWidget {
  final BarOrderModel order;
  final bool isSwahili;
  final VoidCallback onSuccess;
  final void Function(String message, {bool isError}) onNotify;

  const PosCashierPaymentDialog({
    super.key,
    required this.order,
    required this.isSwahili,
    required this.onSuccess,
    required this.onNotify,
  });

  static Future<void> show({
    required BuildContext context,
    required BarOrderModel order,
    required bool isSwahili,
    required VoidCallback onSuccess,
    required void Function(String message, {bool isError}) onNotify,
  }) {
    return showDialog(
      context: context,
      builder: (ctx) => PosCashierPaymentDialog(
        order: order,
        isSwahili: isSwahili,
        onSuccess: onSuccess,
        onNotify: onNotify,
      ),
    );
  }

  @override
  State<PosCashierPaymentDialog> createState() => _PosCashierPaymentDialogState();
}

class _PosCashierPaymentDialogState extends State<PosCashierPaymentDialog> {
  String _method = 'Cash';
  late final TextEditingController _refCtrl;
  late final TextEditingController _amtCtrl;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _refCtrl = TextEditingController();
    _amtCtrl = TextEditingController(text: widget.order.balanceDueTzs.toStringAsFixed(0));
  }

  @override
  void dispose() {
    _refCtrl.dispose();
    _amtCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final amt = double.tryParse(_amtCtrl.text.trim()) ?? widget.order.balanceDueTzs;
    setState(() => _submitting = true);

    final res = await ApiService.recordBarOrderPayment(
      orderId: widget.order.id,
      amountTzs: amt,
      paymentMethod: _method,
      referenceCode: _refCtrl.text.trim().isEmpty ? null : _refCtrl.text.trim(),
    );

    if (!mounted) return;
    setState(() => _submitting = false);

    if (res['success'] == true) {
      Navigator.pop(context);
      widget.onSuccess();
      widget.onNotify(
        widget.isSwahili ? 'Malipo yamethibitishwa ($_method).' : 'Payment confirmed ($_method).',
      );
    } else {
      widget.onNotify(res['error']?.toString() ?? 'Payment failed', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;
    final order = widget.order;

    return AlertDialog(
      backgroundColor: BarClassic.surface,
      shape: RoundedRectangleBorder(borderRadius: AppRadius.radiusMd),
      title: Text(
        sw ? 'Thibitisha Malipo · ${order.orderNumber}' : 'Confirm Payment · ${order.orderNumber}',
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
      ),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${order.tableOrTabLabel} · ${BarClassic.tzs(order.balanceDueTzs)}',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: BarClassic.muted),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: ['Cash', 'M-Pesa', 'Mixx by Yas', 'Airtel Money', 'Card'].map((m) {
                final active = _method == m;
                return ChoiceChip(
                  label: Text(m, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: active ? Colors.white : BarClassic.ink)),
                  selected: active,
                  selectedColor: BarClassic.ink,
                  backgroundColor: BarClassic.subtleSurface,
                  onSelected: (_) => setState(() => _method = m),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _amtCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: sw ? 'Kiasi (TZS)' : 'Amount (TZS)',
                isDense: true,
                border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
              ),
            ),
            if (_method != 'Cash') ...[
              const SizedBox(height: 10),
              TextField(
                controller: _refCtrl,
                decoration: InputDecoration(
                  labelText: sw ? 'Namba ya Muamala (Ref)' : 'Transaction Reference',
                  isDense: true,
                  border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: _submitting ? null : () => Navigator.pop(context), child: Text(sw ? 'Ghairi' : 'Cancel')),
        ElevatedButton(
          onPressed: _submitting ? null : _submit,
          style: ElevatedButton.styleFrom(backgroundColor: BarClassic.ink, foregroundColor: Colors.white, elevation: 0),
          child: Text(sw ? 'Thibitisha & Fungua' : 'Confirm & Release'),
        ),
      ],
    );
  }
}
