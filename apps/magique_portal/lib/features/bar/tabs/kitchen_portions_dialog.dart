import 'package:flutter/material.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_core/core/services/api_service.dart';

class KitchenPortionsDialog extends StatefulWidget {
  final String venue;
  final List<BarCatalogItem> products;
  final bool isSwahili;
  const KitchenPortionsDialog({super.key, required this.venue, required this.products, required this.isSwahili});
  @override
  State<KitchenPortionsDialog> createState() => _KitchenPortionsDialogState();
}

class _KitchenPortionsDialogState extends State<KitchenPortionsDialog> {
  final _quantity = TextEditingController();
  final _unit = TextEditingController(text: 'kg');
  final _portions = TextEditingController();
  final _yield = TextEditingController();
  final _pin = TextEditingController();
  String? _product;
  String? _error;
  bool _busy = false;
  Map<String, dynamic> _data = {};
  String t(String sw, String en) => widget.isSwahili ? sw : en;
  List<BarCatalogItem> get _foods => widget.products.where((p) =>
    ['food', 'chipsi', 'kitchen'].contains(p.category.toLowerCase()) && p.businessUnitId == widget.venue).toList();

  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    final result = await ApiService.kitchenBatches(widget.venue);
    if (mounted) setState(() { _data = result; _error = result['error']?.toString(); });
  }
  @override
  void dispose() { _quantity.dispose(); _unit.dispose(); _portions.dispose(); _yield.dispose(); _pin.dispose(); super.dispose(); }

  void _calculate(String _) {
    final quantity = double.tryParse(_quantity.text);
    final yieldPerUnit = double.tryParse(_yield.text);
    if (quantity != null && yieldPerUnit != null && quantity.isFinite && yieldPerUnit.isFinite &&
        quantity > 0 && yieldPerUnit > 0 && quantity * yieldPerUnit < 2147483647) {
      _portions.text = (quantity * yieldPerUnit).round().toString();
    }
  }

  Future<void> _save() async {
    final quantity = double.tryParse(_quantity.text);
    final portions = int.tryParse(_portions.text);
    if (_product == null || quantity == null || !quantity.isFinite || quantity <= 0 ||
        portions == null || portions <= 0 || _unit.text.trim().isEmpty || _pin.text.trim().isEmpty) {
      setState(() => _error = t('Jaza bidhaa, kiasi, kipimo, sahani na PIN.', 'Enter product, quantity, unit, portions and PIN.'));
      return;
    }
    setState(() { _busy = true; _error = null; });
    final result = await ApiService.kitchenBatches(widget.venue, batch: {
      'productId': _product, 'inputQuantity': quantity, 'unit': _unit.text.trim(),
      'portions': portions, 'pin': _pin.text.trim(),
    });
    if (!mounted) return;
    setState(() { _busy = false; _error = result['error']?.toString(); });
    if (_error == null) {
      _quantity.clear(); _portions.clear(); _pin.clear();
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final balances = (_data['balances'] as List? ?? const []);
    return AlertDialog(
      title: Text(t('Stock ya Jikoni', 'Kitchen Portions')),
      content: SizedBox(width: 580, child: SingleChildScrollView(child: Column(
        mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(t('Rekodi kiasi kilichoandaliwa na sahani zilizotoka.', 'Record the input and actual portions produced.')),
          DropdownButtonFormField<String>(value: _product, isExpanded: true,
            decoration: InputDecoration(labelText: t('Chakula', 'Menu item')),
            items: _foods.map((p) => DropdownMenuItem(value: p.id, child: Text(p.name))).toList(),
            onChanged: (v) => setState(() => _product = v)),
          TextField(controller: _quantity, onChanged: _calculate, keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: t('Kiasi kilichoandaliwa', 'Input quantity'))),
          TextField(controller: _unit, decoration: InputDecoration(labelText: t('Kipimo (kg, gunia, mbuzi)', 'Unit (kg, sack, goat)'))),
          TextField(controller: _yield, onChanged: _calculate, keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: t('Sahani kwa kipimo kimoja (hiari)', 'Portions per unit (optional)'))),
          TextField(controller: _portions, keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: t('Sahani zilizotoka', 'Portions produced'))),
          TextField(controller: _pin, obscureText: true, decoration: const InputDecoration(labelText: 'PIN')),
          if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          const SizedBox(height: 12),
          FilledButton(onPressed: _busy ? null : _save, child: Text(t('Hifadhi batch', 'Save batch'))),
          const Divider(),
          Text(t('Sahani zilizobaki', 'Remaining portions'), style: const TextStyle(fontWeight: FontWeight.bold)),
          ...balances.map((b) {
            final matches = _foods.where((p) => p.id == b['productId']);
            return ListTile(title: Text(matches.isEmpty ? '${b['productId']}' : matches.first.name),
              trailing: Text('${b['remaining']}'));
          }),
          if (balances.isEmpty) Text(t('Hakuna batch iliyorekodiwa.', 'No batches recorded.')),
        ],
      ))),
      actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(t('Funga', 'Close')))],
    );
  }
}
