import 'package:flutter/material.dart';
import 'package:magique_core/magique_core.dart';

/// Manager Account Support dialog (Unlock Account, Reset Password, Reset PIN).
/// Explicitly clarifies that unlocking an account does NOT clear cash-handover or duty-cutoff restrictions.
class ManagerAccountSupportDialog extends StatefulWidget {
  final AppState state;
  const ManagerAccountSupportDialog({super.key, required this.state});

  static Future<void> show(BuildContext context, AppState state) =>
      showDialog<void>(context: context, builder: (_) => ManagerAccountSupportDialog(state: state));

  @override
  State<ManagerAccountSupportDialog> createState() => _ManagerAccountSupportDialogState();
}

class _ManagerAccountSupportDialogState extends State<ManagerAccountSupportDialog> {
  final _pinCtrl = TextEditingController();
  final _searchCtrl = TextEditingController();
  String? _statusMsg;
  bool _busy = false;

  Future<void> _unlock(EmployeeAccount emp) async {
    if (_pinCtrl.text.trim().length != 4) {
      setState(() => _statusMsg = widget.state.isSwahili
          ? 'Weka PIN yako ya tarakimu 4 kwanza.'
          : 'Enter your 4-digit manager PIN first.');
      return;
    }
    setState(() { _busy = true; _statusMsg = null; });
    final res = await ApiService.unlockUser(
      userId: emp.id,
      adminPin: _pinCtrl.text.trim(),
      reason: 'Unlocked by manager from POS',
    );
    if (!mounted) return;
    final ok = res['success'] == true || res['error'] == null;
    if (ok) widget.state.unlockEmployee(emp.id);
    setState(() {
      _busy = false;
      _statusMsg = ok
          ? (widget.state.isSwahili
              ? '${emp.name} amefunguliwa akaunti. KUMBUKA: vizuizi vya cash handover / muda wa duty HAVIJAONDOSHWA.'
              : '${emp.name} account unlocked. NOTE: cash-handover and duty-cutoff restrictions remain enforced.')
          : (res['message']?.toString() ?? res['error']?.toString() ?? 'Failed to unlock account.');
    });
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.state.isSwahili;
    final q = _searchCtrl.text.trim().toLowerCase();
    final staff = widget.state.employees
        .where((e) => q.isEmpty || e.name.toLowerCase().contains(q) || e.code.toLowerCase().contains(q))
        .toList();

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680, maxHeight: 560),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Text(sw ? 'Msaada wa Akaunti (Account Support)' : 'Manager Account Support',
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              const Spacer(),
              IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
            ]),
            Container(
              padding: const EdgeInsets.all(8),
              color: const Color(0xFFFEF3C7),
              child: Text(
                sw
                    ? 'Muhimu: Kufungua akaunti (Unlock) hakufuti deni la cash handover wala muda wa duty ulioisha.'
                    : 'Important: Unlocking an account does NOT remove cash-handover requirements or expired duty cutoffs.',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF92400E)),
              ),
            ),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: TextField(controller: _searchCtrl, onChanged: (_) => setState(() {}), decoration: InputDecoration(labelText: sw ? 'Tafuta mfanyakazi' : 'Search staff', border: const OutlineInputBorder(), isDense: true))),
              const SizedBox(width: 8),
              SizedBox(width: 150, child: TextField(controller: _pinCtrl, obscureText: true, keyboardType: TextInputType.number, maxLength: 4, decoration: InputDecoration(labelText: sw ? 'PIN ya Meneja' : 'Manager PIN', counterText: '', border: const OutlineInputBorder(), isDense: true))),
            ]),
            if (_statusMsg != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_statusMsg!, style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF1E3A8A), fontSize: 12.5))),
            const Divider(height: 16),
            Expanded(
              child: ListView.builder(
                itemCount: staff.length,
                itemBuilder: (_, i) {
                  final e = staff[i];
                  final locked = e.status.toLowerCase() == 'locked';
                  return ListTile(
                    dense: true,
                    leading: Icon(locked ? Icons.lock : Icons.person, color: locked ? Colors.red : Colors.green),
                    title: Text('${e.name} (${e.code})', style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text('${e.roleTitle} • ${locked ? 'LOCKED' : 'Active'}'),
                    trailing: Wrap(spacing: 4, children: [
                      if (locked)
                        FilledButton.tonal(
                          onPressed: _busy ? null : () => _unlock(e),
                          child: const Text('Unlock'),
                        ),
                    ]),
                  );
                },
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
