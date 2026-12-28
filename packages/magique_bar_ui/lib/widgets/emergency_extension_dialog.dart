import 'package:flutter/material.dart';
import 'package:magique_core/magique_core.dart';

class EmergencyExtensionDialog extends StatefulWidget {
  final String businessUnitId;
  final String sessionId;
  final String staffName;
  final bool isSwahili;
  const EmergencyExtensionDialog({super.key, required this.businessUnitId, required this.sessionId, required this.staffName, required this.isSwahili});

  @override
  State<EmergencyExtensionDialog> createState() => _EmergencyExtensionDialogState();
}

class _EmergencyExtensionDialogState extends State<EmergencyExtensionDialog> {
  final _minCtrl = TextEditingController(text: '30');
  final _reasonCtrl = TextEditingController();
  final _pinCtrl = TextEditingController();
  bool _ignoreCash = false;
  String? _error;

  Future<void> _submit() async {
    final mins = int.tryParse(_minCtrl.text.trim()) ?? 0;
    if (mins <= 0 || _reasonCtrl.text.trim().isEmpty || _pinCtrl.text.trim().length != 4) {
      setState(() => _error = widget.isSwahili ? 'Weka dakika, sababu na PIN ya meneja.' : 'Enter minutes, reason and manager PIN.');
      return;
    }
    final res = await BarV2Api.grantEmergencyExtension(widget.businessUnitId, {
      'staffDutySessionId': widget.sessionId,
      'addedMinutes': mins,
      'reason': _reasonCtrl.text.trim(),
      'ignoreCashThreshold': _ignoreCash,
      'managerPin': _pinCtrl.text.trim(),
    });
    if (!mounted) return;
    if (res['error'] != null) { setState(() => _error = res['error'].toString()); return; }
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;
    return AlertDialog(
      title: Text(sw ? 'Nyongeza ya Muda ya Dharura (${widget.staffName})' : 'Emergency Duty Extension (${widget.staffName})'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: _minCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: sw ? 'Dakika za Kuongeza' : 'Minutes to add', border: const OutlineInputBorder(), isDense: true)),
        const SizedBox(height: 8),
        TextField(controller: _reasonCtrl, decoration: InputDecoration(labelText: sw ? 'Sababu (Lazima)' : 'Reason (Required)', border: const OutlineInputBorder(), isDense: true)),
        const SizedBox(height: 8),
        CheckboxListTile(dense: true, contentPadding: EdgeInsets.zero, value: _ignoreCash, onChanged: (v) => setState(() => _ignoreCash = v ?? false), title: Text(sw ? 'Ruhusu kupuuza kikomo cha pesa kwa muda huu' : 'Temporarily waive cash threshold')),
        TextField(controller: _pinCtrl, obscureText: true, keyboardType: TextInputType.number, maxLength: 4, decoration: InputDecoration(labelText: sw ? 'PIN ya Meneja' : 'Manager PIN', border: const OutlineInputBorder(), isDense: true)),
        if (_error != null) Text(_error!, style: const TextStyle(color: Colors.red, fontSize: 12)),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: Text(sw ? 'Ghairi' : 'Cancel')),
        FilledButton(onPressed: _submit, child: Text(sw ? 'Ongeza Muda' : 'Grant Extension')),
      ],
    );
  }
}
