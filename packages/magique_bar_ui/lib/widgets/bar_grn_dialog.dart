import 'package:flutter/material.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_core/core/models/bar_models.dart';
import '../bar_ui_kit.dart';

/// Standalone or item-specific Goods Received Note (GRN) modal.
class BarGrnDialog extends StatefulWidget {
  final List<BarCatalogItem> products;
  final BarCatalogItem? initialItem;
  final bool isSwahili;
  final Future<void> Function() onSuccess;
  final void Function(String message, {bool isError}) onNotify;

  const BarGrnDialog({
    super.key,
    required this.products,
    this.initialItem,
    required this.isSwahili,
    required this.onSuccess,
    required this.onNotify,
  });

  static Future<void> show({
    required BuildContext context,
    required List<BarCatalogItem> products,
    BarCatalogItem? initialItem,
    required bool isSwahili,
    required Future<void> Function() onSuccess,
    required void Function(String message, {bool isError}) onNotify,
  }) {
    return showDialog(
      context: context,
      builder: (_) => BarGrnDialog(
        products: products,
        initialItem: initialItem,
        isSwahili: isSwahili,
        onSuccess: onSuccess,
        onNotify: onNotify,
      ),
    );
  }

  @override
  State<BarGrnDialog> createState() => _BarGrnDialogState();
}

class _BarGrnDialogState extends State<BarGrnDialog> {
  late BarCatalogItem _selected;
  final _supplierCtrl = TextEditingController(text: 'TBL / Approved Supplier');
  final _invCtrl = TextEditingController();
  late final TextEditingController _cratesCtrl;
  late final TextEditingController _looseCtrl;
  late final TextEditingController _costCtrl;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _selected = widget.initialItem ?? widget.products.first;
    _cratesCtrl = TextEditingController(text: _selected.isCrateAndUnit ? '2' : '0');
    _looseCtrl = TextEditingController(text: _selected.isCrateAndUnit ? '0' : '6');
    _costCtrl = TextEditingController(text: _selected.costPriceTzs.toStringAsFixed(0));
  }

  @override
  void dispose() {
    _supplierCtrl.dispose();
    _invCtrl.dispose();
    _cratesCtrl.dispose();
    _looseCtrl.dispose();
    _costCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() => _submitting = true);

    final res = await ApiService.submitBarGrn(
      barProductId: _selected.id,
      supplierName: _supplierCtrl.text.trim(),
      supplierInvoiceRef: _invCtrl.text.trim().isEmpty ? null : _invCtrl.text.trim(),
      cratesReceived: int.tryParse(_cratesCtrl.text.trim()) ?? 0,
      looseUnitsReceived: int.tryParse(_looseCtrl.text.trim()) ?? 0,
      unitCostTzs: double.tryParse(_costCtrl.text.trim()) ?? _selected.costPriceTzs,
    );

    if (!mounted) return;
    setState(() => _submitting = false);

    if (res['success'] == true) {
      Navigator.pop(context);
      await widget.onSuccess();
      widget.onNotify(
        widget.isSwahili
            ? 'GRN imetumwa — inasubiri PIN ya Meneja.'
            : 'GRN submitted as Pending — awaiting Manager PIN approval.',
      );
    } else {
      widget.onNotify(res['error']?.toString() ?? 'GRN submission failed', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;

    return AlertDialog(
      backgroundColor: BarClassic.surface,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.radiusMd,
        side: const BorderSide(color: BarClassic.border),
      ),
      title: Text(
        sw ? 'Pokea Mzigo Stoo Kuu (GRN)' : 'Receive Supplier Stock (GRN)',
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
      ),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              value: _selected.id,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: sw ? 'Bidhaa / Kinywaji' : 'Product / Beverage',
                isDense: true,
                border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
              ),
              items: widget.products
                  .map((p) => DropdownMenuItem(value: p.id, child: Text('${p.name} (${p.code})')))
                  .toList(),
              onChanged: (id) {
                final found = widget.products.where((p) => p.id == id).firstOrNull;
                if (found != null) {
                  setState(() {
                    _selected = found;
                    _cratesCtrl.text = found.isCrateAndUnit ? '2' : '0';
                    _looseCtrl.text = found.isCrateAndUnit ? '0' : '6';
                    _costCtrl.text = found.costPriceTzs.toStringAsFixed(0);
                  });
                }
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _supplierCtrl,
              decoration: InputDecoration(
                labelText: sw ? 'Msambazaji (Supplier)' : 'Supplier Name',
                isDense: true,
                border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _invCtrl,
              decoration: InputDecoration(
                labelText: sw ? 'Namba ya Risiti / Delivery Note' : 'Delivery Note / Invoice Ref',
                isDense: true,
                border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _cratesCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: sw ? 'Kreti (x${_selected.unitsPerCrate})' : 'Crates (x${_selected.unitsPerCrate})',
                      isDense: true,
                      border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _looseCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: sw ? 'Chupa za Ziada' : 'Loose Units',
                      isDense: true,
                      border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _costCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: sw ? 'Bei ya Kununua / Chupa (TZS)' : 'Unit Cost (TZS)',
                isDense: true,
                border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.pop(context),
          child: Text(sw ? 'Ghairi' : 'Cancel'),
        ),
        ElevatedButton(
          onPressed: _submitting ? null : _submit,
          style: ElevatedButton.styleFrom(backgroundColor: BarClassic.ink, foregroundColor: Colors.white, elevation: 0),
          child: Text(_submitting ? '...' : (sw ? 'Tuma GRN (Pending)' : 'Submit GRN (Pending)')),
        ),
      ],
    );
  }
}
