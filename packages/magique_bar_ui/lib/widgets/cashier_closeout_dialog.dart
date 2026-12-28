import 'package:flutter/material.dart';
import 'package:magique_core/magique_core.dart';
import 'package:magique_hardware/magique_hardware.dart';
import '../bar_ui_kit.dart';

/// Close Shift & Sign Out vs Lock/Switch User dialog.
/// Produces an immutable saved closeout snapshot and compact printable slip.
class CashierCloseoutDialog extends StatefulWidget {
  final String businessUnitId;
  final bool isSwahili;
  final VoidCallback onLockSwitchUser;
  final VoidCallback onCompleteSignOut;

  const CashierCloseoutDialog({
    super.key,
    required this.businessUnitId,
    required this.isSwahili,
    required this.onLockSwitchUser,
    required this.onCompleteSignOut,
  });

  static Future<void> show(
    BuildContext context, {
    required String businessUnitId,
    required bool isSwahili,
    required VoidCallback onLockSwitchUser,
    required VoidCallback onCompleteSignOut,
  }) =>
      showDialog<void>(
        context: context,
        builder: (_) => CashierCloseoutDialog(
          businessUnitId: businessUnitId,
          isSwahili: isSwahili,
          onLockSwitchUser: onLockSwitchUser,
          onCompleteSignOut: onCompleteSignOut,
        ),
      );

  @override
  State<CashierCloseoutDialog> createState() => _CashierCloseoutDialogState();
}

class _CashierCloseoutDialogState extends State<CashierCloseoutDialog> {
  final _countedCtrl = TextEditingController();
  String _disposition = 'CarryForward';
  Map<String, dynamic>? _preview;
  Map<String, dynamic>? _saved;
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadPreview();
  }

  Future<void> _loadPreview() async {
    final res = await BarV2Api.previewCloseout(widget.businessUnitId);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (res['error'] != null) {
        _error = res['error'].toString();
      } else {
        _preview = res;
        final exp = (res['expectedCashInDrawerTzs'] as num?)?.toDouble() ?? 0;
        _countedCtrl.text = exp.toStringAsFixed(0);
      }
    });
  }

  Future<void> _closeShift() async {
    final counted = double.tryParse(_countedCtrl.text.trim().replaceAll(',', '')) ?? -1;
    if (counted < 0) {
      setState(() => _error = widget.isSwahili ? 'Weka kiasi sahihi cha pesa.' : 'Enter valid counted cash.');
      return;
    }
    setState(() { _busy = true; _error = null; });
    final res = await BarV2Api.closeCashierShift(widget.businessUnitId, {
      'countedCashTzs': counted,
      'pendingBillsDisposition': _disposition,
      'clientRequestId': 'cls-${DateTime.now().millisecondsSinceEpoch}',
    });
    if (!mounted) return;
    setState(() => _busy = false);
    if (res['error'] != null) {
      setState(() => _error = res['error'].toString());
      return;
    }
    setState(() => _saved = res);
    await _printSlip(res);
  }

  Future<void> _printSlip(Map<String, dynamic> data) async {
    try {
      await BarBill.printCloseoutSlip(data);
    } catch (e) {
      if (mounted) {
        setState(() => _error = widget.isSwahili
            ? 'Closeout IMEHIFADHIWA (${data['closeoutNumber']}), ila print imeshindwa: $e'
            : 'Closeout SAVED (${data['closeoutNumber']}), print failed: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;
    final p = _preview;
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 620),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Text(sw ? 'Funga Shift & Sign Out / Badili Mtumiaji' : 'Close Shift & Sign Out',
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                const Spacer(),
                IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
              ]),
              const Divider(),
              if (_loading)
                const Expanded(child: Center(child: CircularProgressIndicator()))
              else if (_saved != null)
                Expanded(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const Icon(Icons.check_circle, size: 52, color: Colors.green),
                    const SizedBox(height: 8),
                    Text('${sw ? 'Ripoti imehifadhiwa:' : 'Closeout Saved:'} ${_saved!['closeoutNumber']}',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                    Text('Business Date: ${_saved!['businessDate']} • ${_saved!['reportingShiftName']}'),
                    const SizedBox(height: 12),
                    if (_error != null) Text(_error!, style: const TextStyle(color: Colors.orange), textAlign: TextAlign.center),
                    Wrap(spacing: 10, children: [
                      OutlinedButton.icon(onPressed: () => _printSlip(_saved!), icon: const Icon(Icons.print), label: Text(sw ? 'Print Tena' : 'Retry Print')),
                      FilledButton(onPressed: () { Navigator.pop(context); widget.onCompleteSignOut(); }, child: Text(sw ? 'Ondoka / Sign Out' : 'Finish Sign Out')),
                    ]),
                  ]),
                )
              else
                Expanded(
                  child: ListView(children: [
                    OutlinedButton.icon(
                      onPressed: () { Navigator.pop(context); widget.onLockSwitchUser(); },
                      icon: const Icon(Icons.switch_account_rounded),
                      label: Text(sw ? 'Funga Skrini / Badili Mtumiaji (Bila Kufunga Shift)' : 'Lock / Switch User (Do NOT Close Shift)'),
                    ),
                    const SizedBox(height: 12),
                    if (p != null) ...[
                      _kv(sw ? 'Business Date / Shift' : 'Business Date / Shift', '${p['businessDate']} (${p['reportingShiftName']})'),
                      _kv(sw ? 'Jumla ya Mauzo' : 'Total Sales', BarClassic.tzs((p['salesTotalTzs'] as num?)?.toDouble() ?? 0)),
                      _kv('Cash / Mobile / Card / Prepaid',
                          '${BarClassic.tzs((p['cashPaymentsTzs'] as num?)?.toDouble() ?? 0)} / ${BarClassic.tzs((p['mobilePaymentsTzs'] as num?)?.toDouble() ?? 0)} / ${BarClassic.tzs((p['cardPaymentsTzs'] as num?)?.toDouble() ?? 0)} / ${BarClassic.tzs((p['prepaidAppliedTzs'] as num?)?.toDouble() ?? 0)}'),
                      _kv(sw ? 'Matumizi / Expenses' : 'Expenses', BarClassic.tzs((p['expensesTotalTzs'] as num?)?.toDouble() ?? 0)),
                      _kv(sw ? 'Discounts / Cancellations' : 'Discounts / Cancellations',
                          '${BarClassic.tzs((p['discountsTotalTzs'] as num?)?.toDouble() ?? 0)} / ${BarClassic.tzs((p['cancellationsTotalTzs'] as num?)?.toDouble() ?? 0)}'),
                      _kv(sw ? 'Pending Bills' : 'Outstanding Pending Bills',
                          '${p['outstandingPendingBillsCount']} (${BarClassic.tzs((p['outstandingPendingBillsTotalTzs'] as num?)?.toDouble() ?? 0)})'),
                      _kv(sw ? 'Pesa Inayotarajiwa (Expected Drawer)' : 'Expected Cash in Drawer',
                          BarClassic.tzs((p['expectedCashInDrawerTzs'] as num?)?.toDouble() ?? 0), bold: true),
                    ],
                    const SizedBox(height: 10),
                    TextField(controller: _countedCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: sw ? 'Pesa Iliyohesabiwa (Counted Cash TZS)' : 'Counted Cash (TZS)', border: const OutlineInputBorder(), isDense: true)),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      initialValue: _disposition,
                      decoration: InputDecoration(labelText: sw ? 'Pending Bills' : 'Pending Bills Disposition', border: const OutlineInputBorder(), isDense: true),
                      items: const [
                        DropdownMenuItem(value: 'CarryForward', child: Text('Carry Forward to Next Shift')),
                        DropdownMenuItem(value: 'HandoverToManager', child: Text('Handover to Manager')),
                      ],
                      onChanged: (v) => setState(() => _disposition = v ?? 'CarryForward'),
                    ),
                    if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, style: const TextStyle(color: Colors.red))),
                  ]),
                ),
              if (!_loading && _saved == null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFF1D4F7A)),
                    onPressed: _busy ? null : _closeShift,
                    icon: const Icon(Icons.lock_clock_rounded),
                    label: Text(sw ? 'Funga Shift, Hifadhi Ripoti & Sign Out' : 'Close Shift, Save Snapshot & Sign Out'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _kv(String k, String v, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(child: Text(k, style: TextStyle(fontSize: 12.5, fontWeight: bold ? FontWeight.w800 : FontWeight.w500))),
          Text(v, style: TextStyle(fontSize: 12.5, fontWeight: bold ? FontWeight.w900 : FontWeight.w700)),
        ]),
      );
}
