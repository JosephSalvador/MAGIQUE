import 'package:flutter/material.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import '../bar_ui_kit.dart';

/// Modal dialog for 1-Touch Quick Sale settlement.
class PosQuickSaleDialog extends StatefulWidget {
  final double totalAmount;
  final double? initialCashGiven;
  final bool isSwahili;

  const PosQuickSaleDialog({
    super.key,
    required this.totalAmount,
    this.initialCashGiven,
    required this.isSwahili,
  });

  static Future<Map<String, dynamic>?> show({
    required BuildContext context,
    required double totalAmount,
    double? initialCashGiven,
    required bool isSwahili,
  }) {
    return showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => PosQuickSaleDialog(
        totalAmount: totalAmount,
        initialCashGiven: initialCashGiven,
        isSwahili: isSwahili,
      ),
    );
  }

  @override
  State<PosQuickSaleDialog> createState() => _PosQuickSaleDialogState();
}

class _PosQuickSaleDialogState extends State<PosQuickSaleDialog> {
  String _method = 'Cash';
  late final TextEditingController _tenderCtrl;
  late final TextEditingController _refCtrl;
  final _referenceForm = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    _tenderCtrl = TextEditingController(
      text: widget.initialCashGiven != null
          ? widget.initialCashGiven!.toStringAsFixed(0)
          : widget.totalAmount.toStringAsFixed(0),
    );
    _refCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _tenderCtrl.dispose();
    _refCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;
    final s = BarClassic.strings(sw);
    final total = widget.totalAmount;
    final tendered = double.tryParse(_tenderCtrl.text.replaceAll(',', '').trim()) ?? double.nan;
    final shortCash = _method == 'Cash' && (!tendered.isFinite || tendered < total);
    final changeDue = tendered - total;

    return AlertDialog(
      scrollable: true,
      backgroundColor: BarClassic.surface,
      shape: RoundedRectangleBorder(borderRadius: AppRadius.radiusMd),
      title: Row(
        children: [
          const Icon(Icons.flash_on_rounded, color: AppColors.successGreen, size: 22),
          const SizedBox(width: 8),
          Text(
            sw ? 'Lipa Haraka' : 'Quick Pay',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
        ],
      ),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.successBg,
                borderRadius: AppRadius.radiusSm,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    sw ? 'JUMLA' : 'TOTAL',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.successGreen),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    BarClassic.tzs(total),
                    style: AppTypography.tabularStyle(fontSize: 24, fontWeight: FontWeight.w900, color: BarClassic.ink),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: ['Cash', 'M-Pesa', 'Mixx by Yas', 'Airtel Money', 'Card'].map((m) {
                final active = _method == m;
                return ChoiceChip(
                  label: Text(m, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: active ? Colors.white : BarClassic.ink)),
                  selected: active,
                  selectedColor: BarClassic.ink,
                  backgroundColor: BarClassic.subtleSurface,
                  onSelected: (_) => setState(() {
                  if (_method != m) _refCtrl.clear();
                  _method = m;
                }),
                );
              }).toList(),
            ),

            if (_method == 'Cash') ...[
              const SizedBox(height: 14),
              TextField(
                controller: _tenderCtrl,
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() {}),
                style: AppTypography.tabularStyle(fontSize: 15, fontWeight: FontWeight.w800),
                decoration: InputDecoration(
                  labelText: sw ? 'Pesa Iliyotolewa' : 'Cash Given',
                  prefixText: 'TZS ',
                  errorText: shortCash ? (sw ? 'Pesa haitoshi' : 'Check cash received') : null,
                  isDense: true,
                  border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
                ),
              ),
              if (changeDue.isFinite && changeDue > 0) ...[
                const SizedBox(height: 8),
                Text(
                  '${sw ? 'Chenji' : 'Change'}: ${BarClassic.tzs(changeDue)}',
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.successGreen),
                ),
              ],
            ] else ...[
              const SizedBox(height: 14),
              Form(
                key: _referenceForm,
                child: TextFormField(
                  controller: _refCtrl,
                  textCapitalization: TextCapitalization.characters,
                  validator: (value) {
                    final code = value?.trim() ?? '';
                    if (code.isEmpty) return null;
                    if (code.length > 120 || RegExp(r'\s').hasMatch(code)) {
                      return sw ? 'Weka namba bila nafasi' : 'Enter a reference without spaces';
                    }
                    return null;
                  },
                  decoration: InputDecoration(
                    labelText: sw ? 'Namba ya muamala (Hiari)' : 'Transaction reference (Optional)',
                    helperText: sw
                        ? 'Hakikisha pesa imeingia kwenye akaunti ya biashara kabla ya kuendelea.'
                        : 'Check the business account for the payment before continuing.',
                    helperMaxLines: 4,
                    border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        SizedBox(
          height: 48,
          child: TextButton(onPressed: () => Navigator.pop(context, null), child: Text(s.cancelLabel)),
        ),
        SizedBox(
          height: 48,
          child: ElevatedButton(
            onPressed: shortCash ? null : () {
              if (_method != 'Cash' && _referenceForm.currentState?.validate() != true) return;
              Navigator.pop(context, {
                'method': _method,
                'referenceCode': (_method == 'Cash' || _refCtrl.text.trim().isEmpty) ? null : _refCtrl.text.trim(),
              });
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.successGreen, foregroundColor: Colors.white, elevation: 0),
            child: Text(sw ? 'Lipa & Toa' : 'Pay & Pour'),
          ),
        ),
      ],
    );
  }
}
