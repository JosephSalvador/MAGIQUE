import 'package:flutter/material.dart';
import 'package:magique_core/magique_core.dart';
import '../bar_ui_kit.dart';

class PosExpensesDialog extends StatefulWidget {
  final String businessUnitId;
  final bool isSwahili;
  const PosExpensesDialog({super.key, required this.businessUnitId, required this.isSwahili});

  static Future<void> show(BuildContext context, {required String businessUnitId, required bool isSwahili}) =>
      showDialog<void>(context: context, builder: (_) => PosExpensesDialog(businessUnitId: businessUnitId, isSwahili: isSwahili));

  @override
  State<PosExpensesDialog> createState() => _PosExpensesDialogState();
}

class _PosExpensesDialogState extends State<PosExpensesDialog> {
  final _descCtrl = TextEditingController();
  final _amtCtrl = TextEditingController();
  String _category = 'General';
  String _method = 'Cash';
  List<Map<String, dynamic>> _rows = [];
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final res = await BarV2Api.getExpenses(widget.businessUnitId);
    if (!mounted) return;
    final data = res['data'];
    if (data is List) setState(() => _rows = data.whereType<Map<String, dynamic>>().toList());
  }

  Future<void> _save() async {
    final amt = double.tryParse(_amtCtrl.text.trim().replaceAll(',', '')) ?? 0;
    if (_descCtrl.text.trim().isEmpty || amt <= 0) {
      setState(() => _error = widget.isSwahili ? 'Weka maelezo na kiasi sahihi.' : 'Enter description and valid amount.');
      return;
    }
    setState(() { _saving = true; _error = null; });
    final res = await BarV2Api.createExpense(widget.businessUnitId, {
      'category': _category,
      'description': _descCtrl.text.trim(),
      'amountTzs': amt,
      'paymentMethod': _method,
      'clientRequestId': 'exp-${DateTime.now().microsecondsSinceEpoch}',
    });
    if (!mounted) return;
    setState(() => _saving = false);
    if (res['error'] != null) { setState(() => _error = res['error'].toString()); return; }
    _descCtrl.clear();
    _amtCtrl.clear();
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 540),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Text(sw ? 'Matumizi (Add Expenses)' : 'Add Expenses', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                const Spacer(),
                IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
              ]),
              Row(children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _category,
                    decoration: InputDecoration(labelText: sw ? 'Kundi' : 'Category', border: const OutlineInputBorder(), isDense: true),
                    items: const [
                      DropdownMenuItem(value: 'General', child: Text('General')),
                      DropdownMenuItem(value: 'Gas/Fuel', child: Text('Gas / Fuel')),
                      DropdownMenuItem(value: 'Ice/Water', child: Text('Ice / Water')),
                      DropdownMenuItem(value: 'Transport', child: Text('Transport')),
                      DropdownMenuItem(value: 'Supplies', child: Text('Supplies')),
                    ],
                    onChanged: (v) => setState(() => _category = v ?? 'General'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _method,
                    decoration: InputDecoration(labelText: sw ? 'Njia' : 'Method', border: const OutlineInputBorder(), isDense: true),
                    items: const [
                      DropdownMenuItem(value: 'Cash', child: Text('Cash')),
                      DropdownMenuItem(value: 'M-Pesa', child: Text('M-Pesa')),
                    ],
                    onChanged: (v) => setState(() => _method = v ?? 'Cash'),
                  ),
                ),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(flex: 2, child: TextField(controller: _descCtrl, decoration: InputDecoration(labelText: sw ? 'Maelezo' : 'Description', border: const OutlineInputBorder(), isDense: true))),
                const SizedBox(width: 8),
                Expanded(child: TextField(controller: _amtCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'TZS', border: OutlineInputBorder(), isDense: true))),
                const SizedBox(width: 8),
                FilledButton(onPressed: _saving ? null : _save, child: Text(sw ? 'Hifadhi' : 'Save')),
              ]),
              if (_error != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_error!, style: const TextStyle(color: Colors.red))),
              const Divider(height: 20),
              Expanded(
                child: ListView.builder(
                  itemCount: _rows.length,
                  itemBuilder: (_, i) {
                    final r = _rows[i];
                    return ListTile(
                      dense: true,
                      title: Text('${r['category']} — ${r['description']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text('${r['recordedByName'] ?? ''} • ${r['paymentMethod'] ?? ''}'),
                      trailing: Text('TZS ${BarClassic.tzs((r['amountTzs'] as num?)?.toDouble() ?? 0)}', style: const TextStyle(fontWeight: FontWeight.w800)),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
