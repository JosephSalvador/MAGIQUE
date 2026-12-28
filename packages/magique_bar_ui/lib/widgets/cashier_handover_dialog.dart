import 'package:flutter/material.dart';
import 'package:magique_core/magique_core.dart';
import 'package:magique_hardware/magique_hardware.dart';
import '../bar_ui_kit.dart';

/// Cashier Cash Handover dialog (Section 4 of Automatic Shifts & Cash Handover spec).
/// Shows staff exposure, unpaid bills, expected vs received, difference reason, partial handover note,
/// continuation vs departure, and prints a compact handover slip.
class CashierHandoverDialog extends StatefulWidget {
  final String businessUnitId;
  final bool isSwahili;
  final bool canApproveExtension;

  const CashierHandoverDialog({
    super.key,
    required this.businessUnitId,
    required this.isSwahili,
    required this.canApproveExtension,
  });

  static Future<void> show(BuildContext context, {required String businessUnitId, required bool isSwahili, bool canApproveExtension = false}) =>
      showDialog<void>(
        context: context,
        builder: (_) => CashierHandoverDialog(
          businessUnitId: businessUnitId,
          isSwahili: isSwahili,
          canApproveExtension: canApproveExtension,
        ),
      );

  @override
  State<CashierHandoverDialog> createState() => _CashierHandoverDialogState();
}

class _CashierHandoverDialogState extends State<CashierHandoverDialog> {
  final _actualCtrl = TextEditingController();
  final _reasonCtrl = TextEditingController();
  final _remarksCtrl = TextEditingController();
  final _pinCtrl = TextEditingController();
  List<Map<String, dynamic>> _roster = [];
  String? _selectedStaffId;
  Map<String, dynamic>? _status;
  bool _continueWorking = true;
  bool _loading = true;
  bool _busy = false;
  String? _msg;
  Map<String, dynamic>? _savedHandover;

  @override
  void initState() {
    super.initState();
    _loadRoster();
  }

  Future<void> _loadRoster() async {
    setState(() => _loading = true);
    final res = await BarV2Api.getDutyStaffRoster(widget.businessUnitId);
    if (!mounted) return;
    final list = (res['data'] as List?)?.whereType<Map<String, dynamic>>().toList() ?? [];
    setState(() {
      _roster = list;
      _selectedStaffId ??= list.firstOrNull?['id']?.toString();
      _loading = false;
    });
    if (_selectedStaffId != null) await _loadStatus(_selectedStaffId!);
  }

  Future<void> _loadStatus(String staffId) async {
    final res = await BarV2Api.getDutyStatus(widget.businessUnitId, staffUserId: staffId);
    if (!mounted || res['error'] != null) return;
    final exp = (res['exposure'] as Map<String, dynamic>?)?['netCashExposureTzs'] ?? 0;
    setState(() {
      _status = res;
      _actualCtrl.text = (exp is num ? exp.toStringAsFixed(0) : '0');
    });
  }

  Future<void> _printSavedHandover() async {
    final saved = _savedHandover;
    if (saved == null) return;
    setState(() => _busy = true);
    try {
      await BarBill.printHandoverSlip(saved);
      if (mounted) setState(() => _msg = 'Handover IMEHIFADHIWA / SAVED. Print imetumwa.');
    } catch (error) {
      if (mounted) setState(() => _msg = 'Handover IMEHIFADHIWA / SAVED. Print failed: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmHandover() async {
    if (_savedHandover != null) { await _printSavedHandover(); return; }
    final staffId = _selectedStaffId;
    if (staffId == null) return;
    final actual = double.tryParse(_actualCtrl.text.trim().replaceAll(',', '')) ?? 0;
    setState(() { _busy = true; _msg = null; });
    final res = await BarV2Api.recordCashHandover(widget.businessUnitId, {
      'staffUserId': staffId,
      'actualReceivedTzs': actual,
      'handoverType': 'Threshold',
      'continueWorking': _continueWorking,
      'remarks': _remarksCtrl.text.trim(),
      'differenceReason': _reasonCtrl.text.trim(),
      'cashierPin': _pinCtrl.text.trim(),
      'clientRequestId': 'hov-${DateTime.now().microsecondsSinceEpoch}',
    });
    if (!mounted) return;
    setState(() => _busy = false);
    if (res['error'] != null) { setState(() => _msg = res['error'].toString()); return; }

    _savedHandover = res['handover'] as Map<String, dynamic>?;
    _pinCtrl.clear();
    if (_savedHandover != null) await _printSavedHandover();
    await _loadRoster();
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;
    final exp = _status?['exposure'] as Map<String, dynamic>?;
    final session = _status?['activeSession'] as Map<String, dynamic>?;
    final expected = (exp?['netCashExposureTzs'] as num?)?.toDouble() ?? 0;
    final actual = double.tryParse(_actualCtrl.text.trim().replaceAll(',', '')) ?? 0;
    final diff = actual - expected;

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640, maxHeight: 620),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Text(sw ? 'Cash Handover (Makabidhiano ya Pesa)' : 'Cashier Cash Handover',
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                const Spacer(),
                IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
              ]),
              const Divider(),
              if (_loading)
                const Expanded(child: Center(child: CircularProgressIndicator()))
              else
                Expanded(
                  child: ListView(children: [
                    DropdownButtonFormField<String>(
                      initialValue: _roster.any((r) => r['id'].toString() == _selectedStaffId) ? _selectedStaffId : null,
                      decoration: InputDecoration(labelText: sw ? 'Chagua Mfanyakazi' : 'Select Staff', border: const OutlineInputBorder(), isDense: true),
                      items: [
                        for (final r in _roster)
                          DropdownMenuItem(value: r['id'].toString(), child: Text('${r['fullName']} (${r['employeeCode']}) — ${r['sessionStatus']}')),
                      ],
                      onChanged: (v) {
                        setState(() => _selectedStaffId = v);
                        if (v != null) _loadStatus(v);
                      },
                    ),
                    const SizedBox(height: 10),
                    if (exp != null)
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        _stat(sw ? 'Cash Exposure' : 'Cash Exposure', BarClassic.tzs(expected), Colors.red.shade50),
                        _stat(sw ? 'Pending Bills (Unpaid)' : 'Unpaid Bills', BarClassic.tzs((exp['unpaidBillsTzs'] as num?)?.toDouble() ?? 0), Colors.blue.shade50),
                        _stat(sw ? 'Mobile / Card' : 'Mobile / Card', BarClassic.tzs((exp['cardAndMobileTzs'] as num?)?.toDouble() ?? 0), Colors.teal.shade50),
                        _stat(sw ? 'Cashier Collected' : 'Cashier Collected', BarClassic.tzs((exp['cashierCollectedPaymentsTzs'] as num?)?.toDouble() ?? 0), Colors.green.shade50),
                      ]),
                    if (session != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          'Session: ${session['status']} • ${sw ? 'Oda ya Kwanza' : 'First Order'}: ${session['firstAcceptedOrderAtUtc']} • Cutoff: ${session['effectiveCutoffAtUtc'] ?? 'Unscheduled'}',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(child: TextField(controller: _actualCtrl, keyboardType: TextInputType.number, onChanged: (_) => setState(() {}), decoration: InputDecoration(labelText: sw ? 'Kiasi Kilichopokelewa (Actual TZS)' : 'Actual Received (TZS)', border: const OutlineInputBorder(), isDense: true))),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(color: diff == 0 ? Colors.green.shade50 : Colors.orange.shade50, borderRadius: BorderRadius.circular(6)),
                        child: Text('${sw ? 'Tofauti' : 'Diff'}: ${BarClassic.tzs(diff)}', style: const TextStyle(fontWeight: FontWeight.w800)),
                      ),
                    ]),
                    const SizedBox(height: 8),
                    if (diff != 0) ...[
                      TextField(controller: _reasonCtrl, decoration: InputDecoration(labelText: sw ? 'Sababu ya Tofauti (Lazima)' : 'Difference Reason (Required)', border: const OutlineInputBorder(), isDense: true)),
                      const SizedBox(height: 8),
                    ],
                    TextField(controller: _remarksCtrl, decoration: InputDecoration(labelText: sw ? 'Maelezo (Remarks)' : 'Remarks', border: const OutlineInputBorder(), isDense: true)),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(sw ? 'Aendelee kufanya kazi (kama ratiba inaruhusu)' : 'Continue working after handover (if schedule allows)'),
                      value: _continueWorking,
                      onChanged: (v) => setState(() => _continueWorking = v),
                    ),
                    TextField(controller: _pinCtrl, obscureText: true, keyboardType: TextInputType.number, maxLength: 4, decoration: InputDecoration(labelText: sw ? 'PIN ya Cashier Kuthibitisha' : 'Cashier Confirmation PIN', border: const OutlineInputBorder(), isDense: true)),
                    if (_msg != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_msg!, style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF0F172A)))),
                  ]),
                ),
              const SizedBox(height: 8),
              Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                TextButton(onPressed: () => Navigator.pop(context), child: Text(sw ? 'Funga' : 'Close')),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: _busy ? null : _confirmHandover,
                  icon: const Icon(Icons.check_circle_outline),
                  label: Text(_savedHandover != null ? 'Reprint Receipt' : (sw ? 'Thibitisha & Print Receipt' : 'Confirm & Print Receipt')),
                ),
              ]),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stat(String label, String val, Color bg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(6)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(fontSize: 10.5)),
          Text(val, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13)),
        ]),
      );
}
