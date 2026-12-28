import 'package:flutter/material.dart';
import 'package:magique_core/magique_core.dart';
import '../bar_ui_kit.dart';

/// Customer Prepaids / Advance Payments dialog matching reference screenshots 02-03.png.
/// Customer selector, balance w/ currency & source, memo, amount, ADD NEW, REFUND, DEPOSIT, and ledger.
class CustomerPrepaidsDialog extends StatefulWidget {
  final String businessUnitId;
  final bool isSwahili;

  const CustomerPrepaidsDialog({
    super.key,
    required this.businessUnitId,
    required this.isSwahili,
  });

  static Future<void> show(BuildContext context, {required String businessUnitId, required bool isSwahili}) =>
      showDialog<void>(
        context: context,
        builder: (_) => CustomerPrepaidsDialog(businessUnitId: businessUnitId, isSwahili: isSwahili),
      );

  @override
  State<CustomerPrepaidsDialog> createState() => _CustomerPrepaidsDialogState();
}

class _CustomerPrepaidsDialogState extends State<CustomerPrepaidsDialog> {
  final _memoCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  List<CustomerPrepaidModel> _customers = [];
  List<Map<String, dynamic>> _ledger = [];
  String? _selectedId;
  String _method = 'Cash';
  bool _loading = true;
  bool _busy = false;
  String? _error;

  CustomerPrepaidModel? get _selected => _customers.where((c) => c.id == _selectedId).firstOrNull;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _memoCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final res = await BarV2Api.getCustomerPrepaids(widget.businessUnitId, guestId: _selectedId);
    if (!mounted) return;
    if (res['error'] != null) {
      setState(() {
        _loading = false;
        _error = res['error'].toString();
      });
      return;
    }
    final list = ((res['customers'] as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(CustomerPrepaidModel.fromJson)
        .toList();
    final ledger = ((res['ledger'] as List?) ?? const []).whereType<Map<String, dynamic>>().toList();
    setState(() {
      _customers = list;
      _ledger = ledger;
      _selectedId ??= list.firstOrNull?.id;
      _loading = false;
    });
  }

  Future<void> _addNewCustomer() async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(widget.isSwahili ? 'Ongeza Mteja Mpya' : 'Add New Customer'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: nameCtrl, decoration: InputDecoration(labelText: widget.isSwahili ? 'Jina kamili' : 'Full name')),
          const SizedBox(height: 8),
          TextField(controller: phoneCtrl, decoration: InputDecoration(labelText: widget.isSwahili ? 'Simu' : 'Phone')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(widget.isSwahili ? 'Ghairi' : 'Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(widget.isSwahili ? 'Hifadhi' : 'Save')),
        ],
      ),
    );
    if (ok != true || nameCtrl.text.trim().isEmpty) return;
    final res = await BarV2Api.createPrepaidCustomer(widget.businessUnitId, nameCtrl.text.trim(), phoneCtrl.text.trim());
    if (res['error'] != null) {
      setState(() => _error = res['error'].toString());
      return;
    }
    _selectedId = res['id']?.toString();
    await _load();
  }

  Future<void> _submit({required bool isDeposit}) async {
    final customer = _selected;
    final amt = double.tryParse(_amountCtrl.text.trim().replaceAll(',', '')) ?? 0;
    if (customer == null || amt <= 0) {
      setState(() => _error = widget.isSwahili ? 'Chagua mteja na weka kiasi sahihi.' : 'Select a customer and enter a valid amount.');
      return;
    }
    String? pin;
    if (!isDeposit) {
      if (_memoCtrl.text.trim().isEmpty) {
        setState(() => _error = widget.isSwahili ? 'Weka sababu/memo ya refund.' : 'Enter a refund memo/reason.');
        return;
      }
      pin = await _askPin(context, widget.isSwahili ? 'PIN ya Kuthibitisha Refund' : 'Confirm Refund PIN');
      if (pin == null || pin.isEmpty) return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final reqId = 'prep-${DateTime.now().microsecondsSinceEpoch}';
    final body = {
      'guestProfileId': customer.id,
      'amountTzs': amt,
      'paymentMethod': _method,
      'memo': _memoCtrl.text.trim(),
      'clientRequestId': reqId,
      if (pin != null) 'pin': pin,
    };
    final res = isDeposit
        ? await BarV2Api.depositPrepaid(widget.businessUnitId, body)
        : await BarV2Api.refundPrepaid(widget.businessUnitId, body);
    if (!mounted) return;
    setState(() => _busy = false);
    if (res['error'] != null) {
      setState(() => _error = res['error'].toString());
      return;
    }
    _amountCtrl.clear();
    _memoCtrl.clear();
    await _load();
  }

  Future<String?> _askPin(BuildContext context, String title) {
    final ctrl = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(controller: ctrl, obscureText: true, keyboardType: TextInputType.number, maxLength: 4),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('OK')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;
    final sel = _selected;
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 580),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              color: const Color(0xFF9CA3AF),
              child: Row(children: [
                const Expanded(
                  child: Text(
                    'CUSTOMER PREPAIDS',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Colors.black),
                  ),
                ),
                IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close, color: Colors.black)),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: _customers.any((c) => c.id == _selectedId) ? _selectedId : null,
                    decoration: InputDecoration(
                      labelText: sw ? 'Mteja / Customer' : 'Customer',
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: [
                      for (final c in _customers)
                        DropdownMenuItem(value: c.id, child: Text('${c.fullName} (${c.currencyCode} ${BarClassic.tzs(c.balanceTzs)})')),
                    ],
                    onChanged: (v) {
                      setState(() => _selectedId = v);
                      _load();
                    },
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    color: const Color(0xFFE5E7EB),
                    child: Row(children: [
                      Text(sw ? 'Salio (Balance):' : 'Balance:', style: const TextStyle(fontWeight: FontWeight.w700)),
                      const Spacer(),
                      Text(
                        sel == null ? 'n/a' : '${sel.currencyCode} ${BarClassic.tzs(sel.balanceTzs)}',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Color(0xFF1E3A8A)),
                      ),
                    ]),
                  ),
                  if (sel != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(sel.source, style: TextStyle(fontSize: 11, color: Colors.grey.shade700)),
                    ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _memoCtrl,
                    decoration: InputDecoration(
                      labelText: 'Memo',
                      filled: true,
                      fillColor: const Color(0xFFFFEDD5),
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(children: [
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: _amountCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: sw ? 'Kiasi (Amount TZS)' : 'Amount (TZS)',
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _method,
                        decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
                        items: const [
                          DropdownMenuItem(value: 'Cash', child: Text('Cash')),
                          DropdownMenuItem(value: 'M-Pesa', child: Text('M-Pesa')),
                          DropdownMenuItem(value: 'Card', child: Text('Card')),
                          DropdownMenuItem(value: 'Bank Transfer', child: Text('Bank')),
                        ],
                        onChanged: (v) => setState(() => _method = v ?? 'Cash'),
                      ),
                    ),
                  ]),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(_error!, style: const TextStyle(color: Colors.red, fontWeight: FontWeight.w700, fontSize: 12)),
                    ),
                  const SizedBox(height: 12),
                  Row(children: [
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _addNewCustomer,
                      icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                      label: const Text('ADD NEW'),
                    ),
                    const Spacer(),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEF4444), foregroundColor: Colors.white),
                      onPressed: _busy ? null : () => _submit(isDeposit: false),
                      child: const Text('REFUND', style: TextStyle(fontWeight: FontWeight.w900)),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFACC15), foregroundColor: Colors.black),
                      onPressed: _busy ? null : () => _submit(isDeposit: true),
                      child: const Text('DEPOSIT', style: TextStyle(fontWeight: FontWeight.w900)),
                    ),
                  ]),
                  const Divider(height: 18),
                  Text(sw ? 'Historia ya Ledger' : 'Recent Ledger', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5)),
                  const SizedBox(height: 4),
                  SizedBox(
                    height: 140,
                    child: _loading
                        ? const Center(child: CircularProgressIndicator())
                        : ListView.builder(
                            itemCount: _ledger.length,
                            itemBuilder: (_, i) {
                              final row = _ledger[i];
                              final amt = (row['amountTzs'] as num?)?.toDouble() ?? 0;
                              return ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                title: Text('${row['entryType']} • ${row['paymentMethod']} • ${row['memo'] ?? ''}',
                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                                subtitle: Text('${row['actorName'] ?? ''} • Bal: ${BarClassic.tzs((row['balanceAfterTzs'] as num?)?.toDouble() ?? 0)}',
                                    style: const TextStyle(fontSize: 11)),
                                trailing: Text(
                                  '${amt >= 0 ? '+' : ''}${BarClassic.tzs(amt)}',
                                  style: TextStyle(fontWeight: FontWeight.w800, color: amt >= 0 ? Colors.green.shade700 : Colors.red.shade700),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
