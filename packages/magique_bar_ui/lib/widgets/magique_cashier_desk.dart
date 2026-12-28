import 'dart:math';
import 'package:flutter/material.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_hardware/services/bar_bill.dart';
import 'table_bill_dialog.dart';

/// Approved Magique Business OS palette for modern POS desks (zero retro colors).
class _C {
  static const canvas = Color(0xFFF8FAFC);
  static const surface = Color(0xFFFFFFFF);
  static const border = Color(0xFFE2E8F0);
  static const ink = Color(0xFF0F172A);
  static const muted = Color(0xFF64748B);
  static const emerald = Color(0xFF059669);
  static const emeraldTint = Color(0xFFECFDF5);
  static const blue = Color(0xFF2563EB);
  static const blueTint = Color(0xFFEFF6FF);
  static const amber = Color(0xFFD97706);
  static const amberTint = Color(0xFFFFFBEB);
  static const rose = Color(0xFFDC2626);
  static const roseTint = Color(0xFFFEF2F2);
  static const purple = Color(0xFF7C3AED);
  static const purpleTint = Color(0xFFF5F3FF);
}

/// Modern 6-tab Cashier Desk inside Magique POS Office & Web Portal.
/// Tabs:
///  0. Live Overview
///  1. Pending Bills
///  2. Billing & Checkout (+ Collect Payment Modal w/ Cash, M-Pesa, Sign Bill all-users, Split Pay)
///  3. Closed Bills
///  4. Customer Prepaids
///  5. Attendant Sales & Close Shift (Sign Out)
class MagiqueCashierDesk extends StatefulWidget {
  final BarWorkspaceSnapshot snapshot;
  final bool isSwahili;
  final bool canConfirmPayments;
  final VoidCallback onRefresh;
  final void Function(String message, {bool isError}) onNotify;

  const MagiqueCashierDesk({
    super.key,
    required this.snapshot,
    required this.isSwahili,
    this.canConfirmPayments = true,
    required this.onRefresh,
    required this.onNotify,
  });

  @override
  State<MagiqueCashierDesk> createState() => _MagiqueCashierDeskState();
}

class _MagiqueCashierDeskState extends State<MagiqueCashierDesk> {
  int _tab = 0;

  // Shared loaded server data
  bool _loadingMeta = false;
  List<Map<String, dynamic>> _allUsers = [];
  Map<String, dynamic>? _recon;
  List<Map<String, dynamic>> _prepaidAccounts = [];
  List<Map<String, dynamic>> _prepaidLedger = [];
  List<Map<String, dynamic>> _signedDebts = [];
  String? _selectedPrepaidId;

  // Tab 1 (Pending Bills) filters
  String _pendingSearch = '';
  String? _pendingAttendant;
  bool _pendingOverHour = false;

  // Tab 2 (Billing & Checkout) state
  bool _groupByAttendant = true;
  String _billingSearch = '';
  String? _selectedOrderId;
  final Set<String> _checkedItemIds = {};

  // Tab 3 (Closed Bills) filters
  String _closedFilter = 'All';
  String _closedSearch = '';

  // Tab 4 (Prepaids) form
  String _prepaidSearch = '';
  String _prepaidMethod = 'Cash';
  final _prepaidAmtCtrl = TextEditingController();
  final _prepaidMemoCtrl = TextEditingController();
  final _prepaidPinCtrl = TextEditingController();

  // Tab 5 (Close Shift) form
  final _expensesCtrl = TextEditingController(text: '0');
  final _physicalCashCtrl = TextEditingController(text: '0');
  final _closeNotesCtrl = TextEditingController();
  final _closePinCtrl = TextEditingController();
  bool _closingShift = false;

  String t(String swText, String enText) => widget.isSwahili ? swText : enText;
  String money(num v) => BarBill.money(v);
  String? get _unit => widget.snapshot.businessUnitId;

  @override
  void initState() {
    super.initState();
    _loadDeskData();
  }

  @override
  void didUpdateWidget(covariant MagiqueCashierDesk oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.snapshot.businessUnitId != widget.snapshot.businessUnitId) {
      _loadDeskData();
    }
  }

  @override
  void dispose() {
    _prepaidAmtCtrl.dispose();
    _prepaidMemoCtrl.dispose();
    _prepaidPinCtrl.dispose();
    _expensesCtrl.dispose();
    _physicalCashCtrl.dispose();
    _closeNotesCtrl.dispose();
    _closePinCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadDeskData() async {
    final unit = _unit;
    if (unit == null || unit.isEmpty) return;
    setState(() => _loadingMeta = true);
    try {
      final results = await Future.wait([
        ApiService.barControls(unit),
        ApiService.getCashierShiftReconciliation(businessUnitId: unit),
        ApiService.getBarPrepaids(unit),
        ApiService.getBarReportsCenter(
          businessUnitId: unit,
          fromUtc: DateTime.now().toUtc().subtract(const Duration(days: 30)),
          toUtc: DateTime.now().toUtc().add(const Duration(minutes: 10)),
        ),
      ]);
      if (!mounted) return;
      final controls = results[0];
      final recon = results[1];
      final prepaids = results[2];
      final reportsCenter = results[3];

      final rawStaff = controls['staff'];
      final staffList = rawStaff is List
          ? rawStaff.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
          : <Map<String, dynamic>>[];

      final rawAccts = prepaids['accounts'];
      final accts = rawAccts is List
          ? rawAccts.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
          : <Map<String, dynamic>>[];
      final rawLed = prepaids['ledger'];
      final led = rawLed is List
          ? rawLed.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
          : <Map<String, dynamic>>[];
      final signedSec = reportsCenter['signedDebtsAndAudit'];
      final rawDebts = signedSec is Map ? signedSec['signedDebts'] : null;
      final debts = rawDebts is List
          ? rawDebts.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
          : <Map<String, dynamic>>[];

      setState(() {
        _allUsers = staffList;
        _recon = recon['error'] == null ? recon : _recon;
        _prepaidAccounts = accts;
        _prepaidLedger = led;
        _signedDebts = debts;
        if (_selectedPrepaidId == null && accts.isNotEmpty) {
          _selectedPrepaidId = (accts.first['id'] ?? accts.first['Id'])?.toString();
        }
        _loadingMeta = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingMeta = false);
    }
  }

  List<BarOrderModel> get _pendingOrders => widget.snapshot.activeOrders
      .where((o) => o.status != 'Voided' && o.paymentStatus != 'Paid' && o.balanceDueTzs > 0)
      .toList();

  List<BarOrderModel> get _closedOrders => widget.snapshot.activeOrders
      .where((o) => o.status != 'Voided' && o.paymentStatus == 'Paid')
      .toList();

  List<BarOrderModel> get _voidedOrders => widget.snapshot.activeOrders
      .where((o) => o.status == 'Voided' || o.items.any((i) => i.isVoided))
      .toList();

  String _elapsedLabel(BarOrderModel o) {
    final created = o.createdAt ?? DateTime.now();
    final mins = DateTime.now().difference(created).inMinutes.clamp(0, 9999);
    if (mins < 60) return '${mins}m';
    final h = mins ~/ 60;
    final m = mins % 60;
    return '${h}h ${m}m';
  }

  int _elapsedMins(BarOrderModel o) {
    final created = o.createdAt ?? DateTime.now();
    return DateTime.now().difference(created).inMinutes.clamp(0, 9999);
  }

  String _newReqId() {
    final r = Random.secure();
    return List.generate(16, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
  }

  Future<void> _printOrderBill(BarOrderModel order, {int copy = 0}) async {
    try {
      final snap = <String, dynamic>{
        'time': (order.createdAt ?? DateTime.now()).toIso8601String(),
        'number': order.orderNumber,
        'table': order.tableOrTabLabel,
        'waiter': order.waiterName,
        'total': order.totalAmountTzs,
        'discount': order.discountTzs,
        'balance': order.balanceDueTzs,
        'paid': order.paymentStatus == 'Paid',
        'receipt': order.paymentStatus == 'Paid',
        'paidAmount': order.paidAmountTzs,
        'items': [
          for (final line in order.items.where((i) => !i.isVoided))
            {'qty': line.quantity, 'name': line.itemName, 'amount': line.lineTotalTzs},
        ],
      };
      if (copy == 0) {
        await BarBill.printCustomerBill(snap);
      } else {
        final bytes = await BarBill.pdf(snap, copy);
        await BarBill.printCustomerBill({...snap, 'copy': copy});
        assert(bytes.isNotEmpty);
      }
      widget.onNotify(copy > 0
          ? t('Nakala #$copy imetumwa printa.', 'Copy #$copy sent to printer.')
          : t('Bili imetumwa printa.', 'Bill sent to printer.'));
    } catch (e) {
      widget.onNotify('${t('Hitilafu ya printa', 'Printer error')}: $e', isError: true);
    }
  }

  Future<void> _applyDiscount(BarOrderModel order, {double? percent, String? itemId}) async {
    double? customAmount;
    final reasonCtrl = TextEditingController(text: percent != null ? 'Discount ${percent.toStringAsFixed(0)}%' : '');
    final amtCtrl = TextEditingController();
    final pinCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Text(percent != null
            ? t('Punguzo ${percent.toStringAsFixed(0)}%', 'Apply ${percent.toStringAsFixed(0)}% Discount')
            : t('Punguzo Maalum (TZS)', 'Custom Discount (TZS)')),
        content: SizedBox(
          width: 360,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (percent == null) ...[
              TextField(
                controller: amtCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: t('Kiasi cha Punguzo (TZS)', 'Discount Amount (TZS)'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
            ],
            TextField(
              controller: reasonCtrl,
              decoration: InputDecoration(
                labelText: t('Sababu ya Punguzo', 'Reason'),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: pinCtrl,
              obscureText: true,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: t('PIN ya Keshia / Meneja', 'Cashier / Manager PIN'),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                isDense: true,
              ),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('Ghairi', 'Cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _C.blue),
            onPressed: () => Navigator.pop(ctx, pinCtrl.text.trim().isNotEmpty && reasonCtrl.text.trim().isNotEmpty),
            child: Text(t('Weka Punguzo', 'Apply')),
          ),
        ],
      ),
    );
    if (ok != true) {
      reasonCtrl.dispose();
      amtCtrl.dispose();
      pinCtrl.dispose();
      return;
    }
    if (percent == null) customAmount = double.tryParse(amtCtrl.text.trim().replaceAll(',', ''));
    final res = await ApiService.applyBarOrderDiscount(
      orderId: order.id,
      percent: percent,
      amountTzs: customAmount,
      itemId: itemId,
      reason: reasonCtrl.text.trim(),
      pin: pinCtrl.text.trim(),
    );
    reasonCtrl.dispose();
    amtCtrl.dispose();
    pinCtrl.dispose();
    if (!mounted) return;
    if (res['success'] == true) {
      widget.onNotify(t('Punguzo limewekwa.', 'Discount applied.'));
      widget.onRefresh();
      _loadDeskData();
    } else {
      widget.onNotify((res['error'] ?? 'Discount failed').toString(), isError: true);
    }
  }

  /// Opens the approved Collect Payment Modal with 4 cards:
  /// Cash | M-Pesa | Sign Bill (searchable ALL-USERS Bosses -> Staff dropdown) | Split Pay
  Future<void> _openCollectPaymentModal(BarOrderModel order, {String initialMode = 'Cash'}) async {
    final unit = _unit;
    if (unit == null) return;
    if (_allUsers.isEmpty) await _loadDeskData();
    if (!mounted) return;

    String mode = initialMode;
    final amtCtrl = TextEditingController(text: order.balanceDueTzs.toStringAsFixed(0));
    final cashSplitCtrl = TextEditingController(text: (order.balanceDueTzs / 2).toStringAsFixed(0));
    final mpesaSplitCtrl = TextEditingController(text: (order.balanceDueTzs / 2).toStringAsFixed(0));
    final refCtrl = TextEditingController();
    final reasonCtrl = TextEditingController();
    final pinCtrl = TextEditingController();
    String? selectedSignerId = _allUsers.isNotEmpty ? (_allUsers.first['id'] ?? _allUsers.first['Id'])?.toString() : null;
    String userQuery = '';
    bool submitting = false;
    String? modalError;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final filteredUsers = _allUsers.where((u) {
            if (userQuery.trim().isEmpty) return true;
            final q = userQuery.toLowerCase();
            final name = (u['fullName'] ?? u['FullName'] ?? '').toString().toLowerCase();
            final code = (u['employeeCode'] ?? u['EmployeeCode'] ?? '').toString().toLowerCase();
            final role = (u['role'] ?? '').toString().toLowerCase();
            return name.contains(q) || code.contains(q) || role.contains(q);
          }).toList();

          Future<void> submit() async {
            final pin = pinCtrl.text.trim();
            if (pin.length < 4) {
              setDlg(() => modalError = t('Weka PIN yako ya tarakimu 4.', 'Enter your 4-digit PIN.'));
              return;
            }
            setDlg(() {
              submitting = true;
              modalError = null;
            });

            if (mode == 'Sign Bill') {
              if (selectedSignerId == null || reasonCtrl.text.trim().isEmpty) {
                setDlg(() {
                  submitting = false;
                  modalError = t('Chagua mtu anayesaini na weka sababu.', 'Select signer and enter reason.');
                });
                return;
              }
              final res = await ApiService.barControls(unit, action: 'signed-bill', body: {
                'orderId': order.id,
                'staffId': selectedSignerId,
                'reason': reasonCtrl.text.trim(),
                'pin': pin,
              });
              if (res['success'] == true) {
                if (ctx.mounted) Navigator.pop(ctx);
                widget.onNotify(t('Bili imesainiwa (Signed Bill).', 'Bill signed successfully.'));
                widget.onRefresh();
                _loadDeskData();
              } else {
                setDlg(() {
                  submitting = false;
                  modalError = (res['error'] ?? 'Could not sign bill.').toString();
                });
              }
              return;
            }

            if (mode == 'Split Pay') {
              final cAmt = double.tryParse(cashSplitCtrl.text.replaceAll(',', '')) ?? 0;
              final mAmt = double.tryParse(mpesaSplitCtrl.text.replaceAll(',', '')) ?? 0;
              if (cAmt <= 0 && mAmt <= 0) {
                setDlg(() {
                  submitting = false;
                  modalError = t('Weka kiasi cha Cash au M-Pesa.', 'Enter Cash or M-Pesa amount.');
                });
                return;
              }
              if (cAmt > 0) {
                final r1 = await ApiService.recordBarOrderPayment(
                  orderId: order.id, pin: pin, amountTzs: cAmt, paymentMethod: 'Cash', clientRequestId: _newReqId(),
                );
                if (r1['success'] != true) {
                  setDlg(() {
                    submitting = false;
                    modalError = (r1['error'] ?? 'Cash split failed').toString();
                  });
                  return;
                }
              }
              if (mAmt > 0) {
                final r2 = await ApiService.recordBarOrderPayment(
                  orderId: order.id, pin: pin, amountTzs: mAmt, paymentMethod: 'M-Pesa',
                  referenceCode: refCtrl.text.trim().isEmpty ? null : refCtrl.text.trim(),
                  clientRequestId: _newReqId(),
                );
                if (r2['success'] != true) {
                  setDlg(() {
                    submitting = false;
                    modalError = (r2['error'] ?? 'M-Pesa split failed').toString();
                  });
                  return;
                }
              }
              if (ctx.mounted) Navigator.pop(ctx);
              widget.onNotify(t('Malipo ya Split yamekamilika.', 'Split payment recorded.'));
              widget.onRefresh();
              _loadDeskData();
              return;
            }

            final amount = double.tryParse(amtCtrl.text.replaceAll(',', '')) ?? 0;
            if (amount <= 0) {
              setDlg(() {
                submitting = false;
                modalError = t('Weka kiasi sahihi.', 'Enter a valid amount.');
              });
              return;
            }
            final res = await ApiService.recordBarOrderPayment(
              orderId: order.id,
              pin: pin,
              amountTzs: amount,
              paymentMethod: mode,
              referenceCode: mode == 'M-Pesa' && refCtrl.text.trim().isNotEmpty ? refCtrl.text.trim() : null,
              clientRequestId: _newReqId(),
            );
            if (res['success'] == true) {
              if (ctx.mounted) Navigator.pop(ctx);
              widget.onNotify(t('Malipo yamepokelewa.', 'Payment collected.'));
              widget.onRefresh();
              _loadDeskData();
            } else {
              setDlg(() {
                submitting = false;
                modalError = (res['error'] ?? 'Payment failed').toString();
              });
            }
          }

          Widget methodCard(String id, String label, IconData icon, Color color, Color tint) {
            final active = mode == id;
            return Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => setDlg(() {
                  mode = id;
                  modalError = null;
                }),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                  decoration: BoxDecoration(
                    color: active ? tint : _C.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: active ? color : _C.border, width: active ? 2 : 1),
                  ),
                  child: Column(children: [
                    Icon(icon, color: active ? color : _C.muted, size: 22),
                    const SizedBox(height: 6),
                    Text(label,
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: active ? color : _C.ink)),
                  ]),
                ),
              ),
            );
          }

          return Dialog(
            backgroundColor: _C.surface,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 580, maxHeight: 720),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(color: _C.emeraldTint, borderRadius: BorderRadius.circular(10)),
                        child: const Icon(Icons.payments_outlined, color: _C.emerald),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(t('Pokea Malipo · ${order.orderNumber}', 'Collect Payment · ${order.orderNumber}'),
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _C.ink)),
                          Text('${order.tableOrTabLabel} · ${order.waiterName}',
                              style: const TextStyle(fontSize: 12, color: _C.muted)),
                        ]),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(color: _C.emeraldTint, borderRadius: BorderRadius.circular(999)),
                        child: Text('TZS ${money(order.balanceDueTzs)}',
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: _C.emerald)),
                      ),
                    ]),
                    const SizedBox(height: 16),
                    Row(children: [
                      methodCard('Cash', 'Cash', Icons.attach_money_rounded, _C.emerald, _C.emeraldTint),
                      const SizedBox(width: 8),
                      methodCard('M-Pesa', 'M-Pesa', Icons.phone_android_rounded, _C.blue, _C.blueTint),
                      const SizedBox(width: 8),
                      methodCard('Sign Bill', 'Sign Bill', Icons.draw_rounded, _C.amber, _C.amberTint),
                      const SizedBox(width: 8),
                      methodCard('Split Pay', 'Split Pay', Icons.call_split_rounded, _C.purple, _C.purpleTint),
                    ]),
                    const SizedBox(height: 16),
                    Flexible(
                      child: SingleChildScrollView(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          if (mode == 'Cash' || mode == 'M-Pesa') ...[
                            TextField(
                              controller: amtCtrl,
                              keyboardType: TextInputType.number,
                              decoration: _inputDeco(t('Kiasi (TZS)', 'Amount (TZS)')),
                            ),
                            if (mode == 'M-Pesa') ...[
                              const SizedBox(height: 10),
                              TextField(
                                controller: refCtrl,
                                decoration: _inputDeco(t('Kumbukumbu ya M-Pesa (Receipt Code)', 'M-Pesa Reference Code')),
                              ),
                            ],
                          ],
                          if (mode == 'Split Pay') ...[
                            Row(children: [
                              Expanded(child: TextField(controller: cashSplitCtrl, keyboardType: TextInputType.number, decoration: _inputDeco('Cash (TZS)'))),
                              const SizedBox(width: 10),
                              Expanded(child: TextField(controller: mpesaSplitCtrl, keyboardType: TextInputType.number, decoration: _inputDeco('M-Pesa (TZS)'))),
                            ]),
                            const SizedBox(height: 10),
                            TextField(controller: refCtrl, decoration: _inputDeco(t('Kumbukumbu ya M-Pesa', 'M-Pesa Reference (Optional)'))),
                          ],
                          if (mode == 'Sign Bill') ...[
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(color: _C.amberTint, borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0xFFFCD34D))),
                              child: Text(
                                t('Chagua mtu yeyote kwenye mfumo (kuanzia Mabosi/Owners hadi Wafanyakazi). Bili itabaki kama deni mpaka ilipwe.',
                                  'Select any active user (Bosses/Owners down to Staff). Signed bill remains outstanding debt until paid.'),
                                style: const TextStyle(fontSize: 12, color: Color(0xFF92400E), fontWeight: FontWeight.w600),
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              onChanged: (v) => setDlg(() => userQuery = v),
                              decoration: _inputDeco(t('Tafuta Jina, Code au Cheo...', 'Search Name, Code or Role...')).copyWith(
                                prefixIcon: const Icon(Icons.search_rounded, size: 18),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              constraints: const BoxConstraints(maxHeight: 165),
                              decoration: BoxDecoration(border: Border.all(color: _C.border), borderRadius: BorderRadius.circular(10)),
                              child: filteredUsers.isEmpty
                                  ? Center(child: Padding(padding: const EdgeInsets.all(14), child: Text(t('Hakuna mtumiaji aliyepatikana.', 'No matching users.'), style: const TextStyle(color: _C.muted, fontSize: 12))))
                                  : ListView.builder(
                                      shrinkWrap: true,
                                      itemCount: filteredUsers.length,
                                      itemBuilder: (_, i) {
                                        final u = filteredUsers[i];
                                        final id = (u['id'] ?? u['Id'] ?? '').toString();
                                        final name = (u['fullName'] ?? u['FullName'] ?? '').toString();
                                        final code = (u['employeeCode'] ?? u['EmployeeCode'] ?? '').toString();
                                        final role = (u['role'] ?? '').toString();
                                        final isBoss = role.contains('Owner') || role.contains('Director') || role.contains('Managing');
                                        final sel = selectedSignerId == id;
                                        return ListTile(
                                          dense: true,
                                          selected: sel,
                                          selectedTileColor: _C.amberTint,
                                          onTap: () => setDlg(() => selectedSignerId = id),
                                          leading: CircleAvatar(
                                            radius: 14,
                                            backgroundColor: isBoss ? _C.amber : _C.blue,
                                            child: Text(name.isNotEmpty ? name[0].toUpperCase() : '?', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
                                          ),
                                          title: Text('$name ($code)', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: _C.ink)),
                                          subtitle: Text(role, style: TextStyle(fontSize: 11, color: isBoss ? _C.amber : _C.muted, fontWeight: isBoss ? FontWeight.w700 : FontWeight.w500)),
                                          trailing: sel ? const Icon(Icons.check_circle_rounded, color: _C.amber, size: 18) : null,
                                        );
                                      },
                                    ),
                            ),
                            const SizedBox(height: 10),
                            TextField(controller: reasonCtrl, decoration: _inputDeco(t('Sababu ya Kusaini Bili', 'Reason for Signed Bill'))),
                          ],
                          const SizedBox(height: 12),
                          TextField(
                            controller: pinCtrl,
                            obscureText: true,
                            keyboardType: TextInputType.number,
                            decoration: _inputDeco(t('PIN yako ya Keshia / Meneja (4 digits)', 'Your Cashier / Manager PIN (4 digits)')),
                          ),
                          if (modalError != null) ...[
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(color: _C.roseTint, borderRadius: BorderRadius.circular(8)),
                              child: Text(modalError!, style: const TextStyle(fontSize: 12, color: _C.rose, fontWeight: FontWeight.w700)),
                            ),
                          ],
                        ]),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                      TextButton(onPressed: submitting ? null : () => Navigator.pop(ctx), child: Text(t('Ghairi', 'Cancel'))),
                      const SizedBox(width: 8),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: mode == 'Sign Bill' ? _C.amber : _C.emerald,
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                        ),
                        onPressed: submitting ? null : submit,
                        icon: submitting
                            ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                            : const Icon(Icons.check_rounded, size: 18),
                        label: Text(mode == 'Sign Bill' ? t('Thibitisha & Saini', 'Confirm Signed Bill') : t('Thibitisha Malipo', 'Confirm Payment')),
                      ),
                    ]),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
    amtCtrl.dispose();
    cashSplitCtrl.dispose();
    mpesaSplitCtrl.dispose();
    refCtrl.dispose();
    reasonCtrl.dispose();
    pinCtrl.dispose();
  }

  Future<void> _voidSelectedItem(BarOrderModel order, BarOrderLineModel line) async {
    final reasonCtrl = TextEditingController();
    final pinCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t('Futa Bidhaa (Void)', 'Void Item (PIN)')),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('${line.quantity}x ${line.itemName} · TZS ${money(line.lineTotalTzs)}', style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          TextField(controller: reasonCtrl, decoration: _inputDeco(t('Sababu', 'Reason'))),
          const SizedBox(height: 10),
          TextField(controller: pinCtrl, obscureText: true, keyboardType: TextInputType.number, decoration: _inputDeco(t('PIN ya Keshia / Meneja', 'Cashier / Manager PIN'))),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('Ghairi', 'Cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _C.rose),
            onPressed: () => Navigator.pop(ctx, reasonCtrl.text.trim().isNotEmpty && pinCtrl.text.trim().isNotEmpty),
            child: Text(t('Futa Bidhaa', 'Void Item')),
          ),
        ],
      ),
    );
    if (ok == true) {
      final res = await ApiService.voidBarOrderItem(
        orderId: order.id, itemId: line.id, reason: reasonCtrl.text.trim(), managerPin: pinCtrl.text.trim(),
      );
      if (mounted) {
        if (res['success'] == true) {
          widget.onNotify(t('Bidhaa imeondolewa.', 'Item voided.'));
          widget.onRefresh();
        } else {
          widget.onNotify((res['error'] ?? 'Void failed').toString(), isError: true);
        }
      }
    }
    reasonCtrl.dispose();
    pinCtrl.dispose();
  }

  Future<void> _replaceSelectedItem(BarOrderModel order, BarOrderLineModel line) async {
    final available = widget.snapshot.products;
    if (available.isEmpty) {
      widget.onNotify(t('Hakuna bidhaa mbadala.', 'No replacement products available.'), isError: true);
      return;
    }
    String selectedProdId = available.first.id;
    final reasonCtrl = TextEditingController();
    final pinCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Text(t('Badilisha Bidhaa (Replace)', 'Replace Order Item')),
          content: SizedBox(
            width: 390,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('${line.quantity}x ${line.itemName} · TZS ${money(line.lineTotalTzs)}', style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: selectedProdId,
                isExpanded: true,
                decoration: _inputDeco(t('Bidhaa Mbadala', 'Replacement Item')),
                items: [
                  for (final p in available)
                    DropdownMenuItem(value: p.id, child: Text('${p.name} · ${money(p.priceTzs)}', overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (v) {
                  if (v != null) setDlg(() => selectedProdId = v);
                },
              ),
              const SizedBox(height: 10),
              TextField(controller: reasonCtrl, decoration: _inputDeco(t('Sababu fupi', 'Short Reason'))),
              const SizedBox(height: 10),
              TextField(controller: pinCtrl, obscureText: true, keyboardType: TextInputType.number, decoration: _inputDeco(t('PIN ya Keshia / Meneja', 'Cashier / Manager PIN'))),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('Ghairi', 'Cancel'))),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: _C.blue),
              onPressed: () => Navigator.pop(ctx, reasonCtrl.text.trim().isNotEmpty && pinCtrl.text.trim().length >= 4),
              child: Text(t('Badilisha', 'Replace Item')),
            ),
          ],
        ),
      ),
    );
    if (ok == true) {
      final prod = available.firstWhere((p) => p.id == selectedProdId);
      final res = await ApiService.replaceBarOrderItem(
        orderId: order.id,
        itemId: line.id,
        replacementProductId: prod.id,
        saleMode: (line.saleMode == 'SingleTot' || line.saleMode == 'DoubleTot') && prod.allowTotSale ? line.saleMode : 'WholeUnit',
        quantity: line.quantity,
        reason: reasonCtrl.text.trim(),
        managerPin: pinCtrl.text.trim(),
      );
      if (mounted) {
        if (res['success'] == true) {
          widget.onNotify(t('Bidhaa imebadilishwa kwenye bili.', 'Order item replaced.'));
          widget.onRefresh();
        } else {
          widget.onNotify((res['error'] ?? 'Replace failed').toString(), isError: true);
        }
      }
    }
    reasonCtrl.dispose();
    pinCtrl.dispose();
  }

  Future<void> _receiveSignedDebtDialog(Map<String, dynamic> debt) async {
    final unit = _unit;
    if (unit == null) return;
    final bal = ((debt['balanceTzs'] as num?) ?? 0).toDouble();
    final amtCtrl = TextEditingController(text: bal.toStringAsFixed(0));
    final refCtrl = TextEditingController();
    final pinCtrl = TextEditingController();
    String method = 'Cash';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Text(t('Pokea Deni (Receive Debt)', 'Receive Signed Debt')),
          content: SizedBox(
            width: 390,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('${debt['signerName']} · ${debt['orderNumber']}', style: const TextStyle(fontWeight: FontWeight.w800)),
              Text('${t('Salio la Deni', 'Balance Due')}: TZS ${money(bal)}', style: const TextStyle(color: _C.amber, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              Row(children: [
                ChoiceChip(label: const Text('Cash'), selected: method == 'Cash', onSelected: (_) => setDlg(() => method = 'Cash')),
                const SizedBox(width: 8),
                ChoiceChip(label: const Text('M-Pesa'), selected: method == 'M-Pesa', onSelected: (_) => setDlg(() => method = 'M-Pesa')),
              ]),
              const SizedBox(height: 10),
              TextField(controller: amtCtrl, keyboardType: TextInputType.number, decoration: _inputDeco(t('Kiasi (TZS)', 'Amount (TZS)'))),
              if (method != 'Cash') ...[
                const SizedBox(height: 10),
                TextField(controller: refCtrl, decoration: _inputDeco(t('Kumbukumbu ya M-Pesa', 'M-Pesa Reference Code'))),
              ],
              const SizedBox(height: 10),
              TextField(controller: pinCtrl, obscureText: true, keyboardType: TextInputType.number, decoration: _inputDeco(t('PIN ya Keshia / Meneja', 'Cashier / Manager PIN'))),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('Ghairi', 'Cancel'))),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: _C.emerald),
              onPressed: () => Navigator.pop(ctx, pinCtrl.text.trim().length >= 4),
              child: Text(t('Thibitisha Malipo', 'Confirm Payment')),
            ),
          ],
        ),
      ),
    );
    if (ok == true) {
      final res = await ApiService.receiveSignedBarBill(
        businessUnitId: unit,
        orderId: debt['orderId'].toString(),
        amountTzs: double.tryParse(amtCtrl.text.replaceAll(',', '')) ?? bal,
        paymentMethod: method,
        referenceCode: refCtrl.text.trim(),
        pin: pinCtrl.text.trim(),
      );
      if (mounted) {
        if (res['success'] == true) {
          widget.onNotify(t('Malipo ya deni yamepokelewa.', 'Signed debt settled.'));
          widget.onRefresh();
          _loadDeskData();
        } else {
          widget.onNotify((res['error'] ?? 'Could not receive debt').toString(), isError: true);
        }
      }
    }
    amtCtrl.dispose();
    refCtrl.dispose();
    pinCtrl.dispose();
  }

  InputDecoration _inputDeco(String label) => InputDecoration(
        labelText: label,
        isDense: true,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: _C.border)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: _C.blue, width: 1.5)),
      );

  Widget _card({required Widget child, EdgeInsetsGeometry padding = const EdgeInsets.all(16)}) => Container(
        padding: padding,
        decoration: BoxDecoration(
          color: _C.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _C.border),
        ),
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    final tabs = [
      (Icons.dashboard_outlined, t('Muhtasari', 'Live Overview')),
      (Icons.receipt_long_outlined, '${t('Bili Wazi', 'Pending Bills')} (${_pendingOrders.length})'),
      (Icons.point_of_sale_rounded, t('Malipo & Bili', 'Billing & Checkout')),
      (Icons.history_rounded, _signedDebts.any((d) => d['released'] != true)
          ? '${t('Zilizolipwa & Madeni', 'Closed & Signed')} (${_signedDebts.where((d) => d['released'] != true).length})'
          : t('Zilizolipwa & Madeni', 'Closed & Signed')),
      (Icons.account_balance_wallet_outlined, t('Prepaids', 'Customer Prepaids')),
      (Icons.assessment_outlined, t('Mauzo & Funga Zamu', 'Attendant Sales & Close Shift')),
    ];

    return Container(
      color: _C.canvas,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Full-width horizontal tab bar (NO left sidebar)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: const BoxDecoration(
              color: _C.surface,
              border: Border(bottom: BorderSide(color: _C.border)),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (var i = 0; i < tabs.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => setState(() => _tab = i),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                          decoration: BoxDecoration(
                            color: _tab == i ? _C.blueTint : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: _tab == i ? _C.blue : Colors.transparent),
                          ),
                          child: Row(children: [
                            Icon(tabs[i].$1, size: 16, color: _tab == i ? _C.blue : _C.muted),
                            const SizedBox(width: 7),
                            Text(tabs[i].$2,
                                style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: _tab == i ? FontWeight.w800 : FontWeight.w600,
                                    color: _tab == i ? _C.blue : _C.ink)),
                          ]),
                        ),
                      ),
                    ),
                  if (_loadingMeta)
                    const Padding(
                      padding: EdgeInsets.only(left: 10),
                      child: SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                    ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: t('Onyesha Upya', 'Refresh'),
                    onPressed: () {
                      widget.onRefresh();
                      _loadDeskData();
                    },
                    icon: const Icon(Icons.refresh_rounded, size: 19, color: _C.muted),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: IndexedStack(
              index: _tab,
              children: [
                _buildLiveOverview(),
                _buildPendingBills(),
                _buildBillingCheckout(),
                _buildClosedBills(),
                _buildCustomerPrepaids(),
                _buildAttendantAndCloseShift(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _requestSuggestedRestock() async {
    final products = widget.snapshot.products
        .where((product) => !product.isPortion && product.needsRestock)
        .toList();
    final stockStations = widget.snapshot.stations.where((station) => station.tracksStock).toList();
    if (products.isEmpty || stockStations.isEmpty) {
      widget.onNotify(t('Hakuna bidhaa inayohitaji mzigo kwa sasa.', 'No items currently need restocking.'), isError: true);
      return;
    }

    BarStationModel stationFor(BarCatalogItem product) => stockStations.firstWhere(
          (station) => station.id == product.defaultStationId,
          orElse: () => stockStations.first,
        );

    var selectedProduct = products.first;
    var selectedStation = stationFor(selectedProduct);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          final currentUnits = selectedProduct.stationSealedUnits[selectedStation.id] ??
              selectedProduct.counterSealedUnits;
          final requestedUnits = max(1, selectedProduct.minReorderPoint - currentUnits).toInt();
          return AlertDialog(
            title: Text(t('Omba mzigo', 'Request restock')),
            content: SizedBox(
              width: 380,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<BarCatalogItem>(
                    value: selectedProduct,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: t('Bidhaa', 'Item')),
                    items: products
                        .map((product) => DropdownMenuItem(
                              value: product,
                              child: Text(product.name, overflow: TextOverflow.ellipsis),
                            ))
                        .toList(),
                    onChanged: (product) {
                      if (product == null) return;
                      setDialogState(() {
                        selectedProduct = product;
                        selectedStation = stationFor(product);
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<BarStationModel>(
                    value: selectedStation,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: t('Kituo', 'Station')),
                    items: stockStations
                        .map((station) => DropdownMenuItem(
                              value: station,
                              child: Text(station.name, overflow: TextOverflow.ellipsis),
                            ))
                        .toList(),
                    onChanged: (station) {
                      if (station != null) setDialogState(() => selectedStation = station);
                    },
                  ),
                  const SizedBox(height: 12),
                  Text(t(
                    'Stocki: $currentUnits · Kiwango cha chini: ${selectedProduct.minReorderPoint} · Ombi: $requestedUnits',
                    'Current stock: $currentUnits · Reorder point: ${selectedProduct.minReorderPoint} · Request: $requestedUnits units',
                  )),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: Text(t('Ghairi', 'Cancel')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: Text(t('Tuma ombi', 'Send request')),
              ),
            ],
          );
        },
      ),
    );
    if (confirmed != true || !mounted) return;

    final currentUnits = selectedProduct.stationSealedUnits[selectedStation.id] ??
        selectedProduct.counterSealedUnits;
    final requestedUnits = max(1, selectedProduct.minReorderPoint - currentUnits).toInt();
    final result = await ApiService.createBarRestockRequest(
      barStationId: selectedStation.id,
      barProductId: selectedProduct.id,
      requestedUnits: requestedUnits,
      notes: 'System-calculated from current station stock and reorder point.',
    );
    if (!mounted) return;
    if (result['success'] == true) {
      widget.onRefresh();
      widget.onNotify(t('Ombi la mzigo limetumwa.', 'Restock request sent.'));
    } else {
      widget.onNotify(
        result['error']?.toString() ?? t('Ombi limeshindwa.', 'Restock request failed.'),
        isError: true,
      );
    }
  }

  // ---------------------------------------------------------------------------
  // TAB 0: LIVE OVERVIEW
  // ---------------------------------------------------------------------------
  Widget _buildLiveOverview() {
    final pendingTotal = _pendingOrders.fold<double>(0, (s, o) => s + o.balanceDueTzs);
    final cash = (_recon?['cashCollectedTzs'] as num?)?.toDouble() ?? 0;
    final mpesa = (_recon?['mpesaCollectedTzs'] as num?)?.toDouble() ?? 0;
    final signed = (_recon?['signedBillsTzs'] as num?)?.toDouble() ?? 0;
    final collected = (_recon?['totalCollectedTzs'] as num?)?.toDouble() ??
        _closedOrders.fold<double>(0, (s, o) => s + o.paidAmountTzs);
    final closedCount = (_recon?['closedBillsCount'] as num?)?.toInt() ?? _closedOrders.length;
    final voidCount = (_recon?['voidedCount'] as num?)?.toInt() ?? _voidedOrders.length;

    final byAttendant = (_recon?['byAttendant'] as List?)?.whereType<Map>().toList() ?? [];
    final maxAtt = byAttendant.fold<double>(1, (m, r) => max(m, (r['totalTzs'] as num? ?? 0).toDouble()));

    // Compute fast moving from activeOrders
    final itemCounts = <String, ({int qty, double total})>{};
    for (final o in widget.snapshot.activeOrders.where((x) => x.status != 'Voided')) {
      for (final l in o.items.where((x) => !x.isVoided)) {
        final prev = itemCounts[l.itemName];
        itemCounts[l.itemName] = (qty: (prev?.qty ?? 0) + l.quantity, total: (prev?.total ?? 0) + l.lineTotalTzs);
      }
    }
    final topItems = itemCounts.entries.toList()..sort((a, b) => b.value.qty.compareTo(a.value.qty));

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (widget.snapshot.products.any((product) => !product.isPortion && product.needsRestock))
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: OutlinedButton.icon(
                onPressed: _requestSuggestedRestock,
                icon: const Icon(Icons.inventory_2_outlined),
                label: Text(t('Omba mzigo', 'Request restock')),
              ),
            ),
          ),
        Wrap(spacing: 12, runSpacing: 12, children: [
          _kpiCard(t('Bili Wazi (Pending)', 'Pending Bills'), 'TZS ${money(pendingTotal)}', '${_pendingOrders.length} ${t('bili', 'bills')}', Icons.pending_actions_rounded, _C.amber, _C.amberTint),
          _kpiCard(t('Zilizokusanywa Leo', 'Collected Today'), 'TZS ${money(collected)}', 'Cash ${money(cash)} · M-Pesa ${money(mpesa)}', Icons.payments_rounded, _C.emerald, _C.emeraldTint),
          _kpiCard(t('Bili Zilizofungwa', 'Closed Bills'), '$closedCount', '${t('Bili Zilizosainiwa', 'Signed')}: TZS ${money(signed)}', Icons.task_alt_rounded, _C.blue, _C.blueTint),
          _kpiCard(t('Zilizofutwa (Voids)', 'Cancellations / Voids'), '$voidCount', t('Zimehakikiwa na PIN', 'PIN-verified'), Icons.cancel_outlined, _C.rose, _C.roseTint),
        ]),
        const SizedBox(height: 16),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            flex: 5,
            child: _card(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t('Mchanganyiko wa Malipo', 'Payment Mix'), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: _C.ink)),
                const SizedBox(height: 12),
                _mixBar('Cash', cash, max(1, collected + signed), _C.emerald),
                _mixBar('M-Pesa / Lipa', mpesa, max(1, collected + signed), _C.blue),
                _mixBar('Signed Bills', signed, max(1, collected + signed), _C.amber),
                const SizedBox(height: 18),
                Text(t('Mauzo kwa Wahudumu', 'Sales by Attendant'), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: _C.ink)),
                const SizedBox(height: 10),
                if (byAttendant.isEmpty)
                  Text(t('Hakuna mauzo bado leo.', 'No sales recorded yet today.'), style: const TextStyle(color: _C.muted, fontSize: 12.5))
                else
                  for (final r in byAttendant.take(6))
                    _mixBar('${r['name'] ?? 'Staff'} (${r['orders'] ?? 0})', (r['totalTzs'] as num? ?? 0).toDouble(), maxAtt, _C.blue),
              ]),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            flex: 4,
            child: Column(children: [
              _card(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t('Bidhaa Zinazotoka Haraka', 'Fast Moving Items'), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: _C.ink)),
                  const SizedBox(height: 10),
                  if (topItems.isEmpty)
                    Text(t('Hakuna data bado.', 'No items sold yet.'), style: const TextStyle(color: _C.muted, fontSize: 12.5))
                  else
                    for (final e in topItems.take(6))
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(children: [
                          Expanded(child: Text(e.key, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: _C.ink), overflow: TextOverflow.ellipsis)),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(color: _C.blueTint, borderRadius: BorderRadius.circular(999)),
                            child: Text('${e.value.qty}x', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: _C.blue)),
                          ),
                          const SizedBox(width: 8),
                          Text(money(e.value.total), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: _C.ink)),
                        ]),
                      ),
                ]),
              ),
              const SizedBox(height: 14),
              _card(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t('Voids za Hivi Karibuni', 'Recent Cancellations / Voids'), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: _C.ink)),
                  const SizedBox(height: 10),
                  if (_voidedOrders.isEmpty)
                    Text(t('Hakuna voids.', 'No voids today.'), style: const TextStyle(color: _C.muted, fontSize: 12.5))
                  else
                    for (final o in _voidedOrders.take(4))
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(children: [
                          const Icon(Icons.error_outline_rounded, size: 16, color: _C.rose),
                          const SizedBox(width: 8),
                          Expanded(child: Text('${o.orderNumber} · ${o.tableOrTabLabel}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _C.ink))),
                          Text('TZS ${money(o.totalAmountTzs)}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: _C.rose)),
                        ]),
                      ),
                ]),
              ),
            ]),
          ),
        ]),
      ]),
    );
  }

  Widget _kpiCard(String label, String value, String sub, IconData icon, Color color, Color tint) => SizedBox(
        width: 265,
        child: _card(
          child: Row(children: [
            Container(
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: _C.muted)),
                const SizedBox(height: 2),
                Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: _C.ink)),
                const SizedBox(height: 2),
                Text(sub, style: const TextStyle(fontSize: 10.5, color: _C.muted), overflow: TextOverflow.ellipsis),
              ]),
            ),
          ]),
        ),
      );

  Widget _mixBar(String label, double value, double total, Color color) {
    final pct = (value / max(1, total)).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _C.ink)),
          Text('TZS ${money(value)}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: _C.ink)),
        ]),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(value: pct, minHeight: 7, backgroundColor: const Color(0xFFF1F5F9), color: color),
        ),
      ]),
    );
  }

  // ---------------------------------------------------------------------------
  // TAB 1: PENDING BILLS
  // ---------------------------------------------------------------------------
  Widget _buildPendingBills() {
    final attendants = _pendingOrders.map((o) => o.waiterName).where((n) => n.isNotEmpty).toSet().toList()..sort();
    final filtered = _pendingOrders.where((o) {
      if (_pendingAttendant != null && o.waiterName != _pendingAttendant) return false;
      if (_pendingOverHour && _elapsedMins(o) < 60) return false;
      if (_pendingSearch.trim().isNotEmpty) {
        final q = _pendingSearch.toLowerCase();
        if (!o.orderNumber.toLowerCase().contains(q) &&
            !o.tableOrTabLabel.toLowerCase().contains(q) &&
            !o.waiterName.toLowerCase().contains(q)) return false;
      }
      return true;
    }).toList();
    final sumDue = filtered.fold<double>(0, (s, o) => s + o.balanceDueTzs);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
        child: Wrap(spacing: 10, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
          SizedBox(
            width: 280,
            child: TextField(
              onChanged: (v) => setState(() => _pendingSearch = v),
              decoration: _inputDeco(t('Tafuta bili, meza au mhudumu...', 'Search bill, table or attendant...')).copyWith(prefixIcon: const Icon(Icons.search_rounded, size: 18)),
            ),
          ),
          DropdownButton<String?>(
            value: _pendingAttendant,
            hint: Text(t('Wahudumu Wote', 'All Attendants')),
            items: [
              DropdownMenuItem<String?>(value: null, child: Text(t('Wahudumu Wote', 'All Attendants'))),
              for (final a in attendants) DropdownMenuItem<String?>(value: a, child: Text(a)),
            ],
            onChanged: (v) => setState(() => _pendingAttendant = v),
          ),
          FilterChip(
            label: Text(t('Zaidi ya Saa 1', 'Over 1 Hour')),
            selected: _pendingOverHour,
            selectedColor: _C.roseTint,
            onSelected: (v) => setState(() => _pendingOverHour = v),
          ),
        ]),
      ),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: _card(
            padding: EdgeInsets.zero,
            child: filtered.isEmpty
                ? Center(child: Text(t('Hakuna bili wazi.', 'No pending bills.'), style: const TextStyle(color: _C.muted)))
                : ListView.separated(
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const Divider(height: 1, color: _C.border),
                    itemBuilder: (_, i) {
                      final o = filtered[i];
                      final mins = _elapsedMins(o);
                      final badgeColor = mins >= 60 ? _C.rose : (mins >= 30 ? _C.amber : _C.emerald);
                      final badgeTint = mins >= 60 ? _C.roseTint : (mins >= 30 ? _C.amberTint : _C.emeraldTint);
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                        child: Row(children: [
                          SizedBox(width: 115, child: Text(o.orderNumber, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: _C.ink))),
                          SizedBox(width: 100, child: Text(o.tableOrTabLabel, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: _C.ink))),
                          Expanded(child: Text(o.waiterName, style: const TextStyle(fontSize: 12.5, color: _C.muted))),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(color: badgeTint, borderRadius: BorderRadius.circular(999)),
                            child: Text(_elapsedLabel(o), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: badgeColor)),
                          ),
                          const SizedBox(width: 14),
                          SizedBox(width: 120, child: Text('TZS ${money(o.balanceDueTzs)}', textAlign: TextAlign.right, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: _C.ink))),
                          const SizedBox(width: 14),
                          OutlinedButton.icon(
                            onPressed: () => _printOrderBill(o),
                            icon: const Icon(Icons.print_outlined, size: 15),
                            label: Text(t('Bili', 'Print Bill')),
                          ),
                          const SizedBox(width: 6),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(backgroundColor: _C.emerald),
                            onPressed: () => _openCollectPaymentModal(o),
                            icon: const Icon(Icons.payments_outlined, size: 15),
                            label: Text(t('Lipa', 'Collect Pay')),
                          ),
                        ]),
                      );
                    },
                  ),
          ),
        ),
      ),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: const BoxDecoration(color: _C.surface, border: Border(top: BorderSide(color: _C.border))),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('${filtered.length} ${t('bili wazi zinaonyeshwa', 'pending bills shown')}', style: const TextStyle(fontWeight: FontWeight.w700, color: _C.muted)),
          Text('${t('JUMLA INAYODAIWA', 'TOTAL PENDING')}: TZS ${money(sumDue)}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: _C.ink)),
        ]),
      ),
    ]);
  }

  // ---------------------------------------------------------------------------
  // TAB 2: BILLING & CHECKOUT
  // ---------------------------------------------------------------------------
  Widget _buildBillingCheckout() {
    final orders = _pendingOrders.where((o) {
      if (_billingSearch.trim().isEmpty) return true;
      final q = _billingSearch.toLowerCase();
      return o.orderNumber.toLowerCase().contains(q) || o.tableOrTabLabel.toLowerCase().contains(q) || o.waiterName.toLowerCase().contains(q);
    }).toList();

    final activeOrder = orders.where((o) => o.id == _selectedOrderId).firstOrNull ?? orders.firstOrNull;
    final unit = _unit;

    return Padding(
      padding: const EdgeInsets.all(14),
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // Left: Active bills & Discount Manager
        SizedBox(
          width: 310,
          child: Column(children: [
            Expanded(
              child: _card(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Expanded(child: Text(t('Bili Zinazoendelea', 'Active Bills'), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: _C.ink))),
                    ToggleButtons(
                      isSelected: [_groupByAttendant, !_groupByAttendant],
                      onPressed: (i) => setState(() => _groupByAttendant = i == 0),
                      constraints: const BoxConstraints(minHeight: 28, minWidth: 58),
                      borderRadius: BorderRadius.circular(8),
                      children: [
                        Text(t('Mhudumu', 'Staff'), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                        Text(t('Meza', 'Table'), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ]),
                  const SizedBox(height: 8),
                  TextField(
                    onChanged: (v) => setState(() => _billingSearch = v),
                    decoration: _inputDeco(t('Tafuta...', 'Search...')).copyWith(prefixIcon: const Icon(Icons.search_rounded, size: 17)),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: orders.isEmpty
                        ? Center(child: Text(t('Hakuna bili wazi.', 'No active bills.'), style: const TextStyle(color: _C.muted, fontSize: 12)))
                        : ListView.builder(
                            itemCount: orders.length,
                            itemBuilder: (_, i) {
                              final o = orders[i];
                              final sel = activeOrder?.id == o.id;
                              return InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: () => setState(() {
                                  _selectedOrderId = o.id;
                                  _checkedItemIds.clear();
                                }),
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: 6),
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: sel ? _C.blueTint : _C.canvas,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: sel ? _C.blue : _C.border),
                                  ),
                                  child: Row(children: [
                                    Expanded(
                                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                        Text(_groupByAttendant ? o.waiterName : o.tableOrTabLabel,
                                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: _C.ink), overflow: TextOverflow.ellipsis),
                                        Text('${o.orderNumber} · ${_groupByAttendant ? o.tableOrTabLabel : o.waiterName}',
                                            style: const TextStyle(fontSize: 11, color: _C.muted)),
                                      ]),
                                    ),
                                    Text(money(o.balanceDueTzs), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900, color: sel ? _C.blue : _C.ink)),
                                  ]),
                                ),
                              );
                            },
                          ),
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 12),
            _card(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t('Punguzo (Discount Manager)', 'Discount Manager'), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: _C.ink)),
                const SizedBox(height: 8),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final pct in [5.0, 10.0, 20.0, 50.0])
                    ActionChip(
                      label: Text('${pct.toStringAsFixed(0)}%', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11.5)),
                      onPressed: activeOrder == null ? null : () => _applyDiscount(activeOrder, percent: pct),
                    ),
                  ActionChip(
                    label: Text(t('Custom', 'Custom'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11.5)),
                    onPressed: activeOrder == null ? null : () => _applyDiscount(activeOrder),
                  ),
                ]),
              ]),
            ),
          ]),
        ),
        const SizedBox(width: 14),
        // Right: Selected Bill Itemized Table & Action Bar
        Expanded(
          child: _card(
            padding: const EdgeInsets.all(16),
            child: activeOrder == null
                ? Center(child: Text(t('Chagua bili kushoto ili kuihakiki.', 'Select an active bill from the left.'), style: const TextStyle(color: _C.muted)))
                : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${activeOrder.orderNumber} · ${activeOrder.tableOrTabLabel}',
                              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: _C.ink)),
                          Text('${t('Mhudumu', 'Attendant')}: ${activeOrder.waiterName} · ${_elapsedLabel(activeOrder)}',
                              style: const TextStyle(fontSize: 12, color: _C.muted)),
                        ]),
                      ),
                      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Text('TZS ${money(activeOrder.balanceDueTzs)}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: _C.emerald)),
                        if (activeOrder.discountTzs > 0)
                          Text('${t('Punguzo', 'Discount')}: -${money(activeOrder.discountTzs)}', style: const TextStyle(fontSize: 11, color: _C.amber, fontWeight: FontWeight.w700)),
                      ]),
                    ]),
                    const Divider(height: 20, color: _C.border),
                    Expanded(
                      child: ListView.separated(
                        itemCount: activeOrder.items.length,
                        separatorBuilder: (_, __) => const Divider(height: 1, color: _C.border),
                        itemBuilder: (_, i) {
                          final line = activeOrder.items[i];
                          final checked = _checkedItemIds.contains(line.id);
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Row(children: [
                              Checkbox(
                                value: checked,
                                onChanged: line.isVoided
                                    ? null
                                    : (v) => setState(() => v == true ? _checkedItemIds.add(line.id) : _checkedItemIds.remove(line.id)),
                              ),
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text('${line.quantity}x ${line.itemName}',
                                      style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: line.isVoided ? _C.muted : _C.ink,
                                          decoration: line.isVoided ? TextDecoration.lineThrough : null)),
                                  Row(children: [
                                    Container(
                                      margin: const EdgeInsets.only(top: 3),
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                      decoration: BoxDecoration(color: _C.blueTint, borderRadius: BorderRadius.circular(4)),
                                      child: Text(line.stationName, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: _C.blue)),
                                    ),
                                    if (line.isVoided)
                                      const Padding(
                                        padding: EdgeInsets.only(left: 6, top: 3),
                                        child: Text('VOIDED', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: _C.rose)),
                                      ),
                                  ]),
                                ]),
                              ),
                              Text('TZS ${money(line.lineTotalTzs)}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: _C.ink)),
                              if (!line.isVoided && widget.canConfirmPayments) ...[
                                IconButton(
                                  tooltip: t('Punguzo la bidhaa', 'Item Discount'),
                                  onPressed: () => _applyDiscount(activeOrder, itemId: line.id),
                                  icon: const Icon(Icons.percent_rounded, size: 17, color: _C.amber),
                                ),
                                IconButton(
                                  tooltip: t('Badilisha bidhaa', 'Replace Item'),
                                  onPressed: () => _replaceSelectedItem(activeOrder, line),
                                  icon: const Icon(Icons.swap_horiz_rounded, size: 18, color: _C.blue),
                                ),
                                IconButton(
                                  tooltip: t('Void (PIN ya Keshia)', 'Void (Cashier PIN)'),
                                  onPressed: () => _voidSelectedItem(activeOrder, line),
                                  icon: const Icon(Icons.delete_outline_rounded, size: 18, color: _C.rose),
                                ),
                              ],
                            ]),
                          );
                        },
                      ),
                    ),
                    const Divider(height: 18, color: _C.border),
                    Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.end, children: [
                      OutlinedButton.icon(
                        onPressed: () => _applyDiscount(activeOrder),
                        icon: const Icon(Icons.discount_outlined, size: 16),
                        label: Text(t('Punguzo la Bili', 'Bill Discount')),
                      ),
                      if (unit != null)
                        OutlinedButton.icon(
                          onPressed: () => TableBillDialog.show(context,
                              order: activeOrder, venue: unit, sw: widget.isSwahili, refresh: widget.onRefresh, canPay: widget.canConfirmPayments),
                          icon: const Icon(Icons.call_split_rounded, size: 16),
                          label: Text(t('Gawa Bili', 'Split Bill')),
                        ),
                      OutlinedButton.icon(
                        onPressed: () => _printOrderBill(activeOrder),
                        icon: const Icon(Icons.print_outlined, size: 16),
                        label: Text(t('Chapisha Bili', 'Print Bill')),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _openCollectPaymentModal(activeOrder, initialMode: 'Sign Bill'),
                        icon: const Icon(Icons.draw_rounded, size: 16, color: _C.amber),
                        label: Text(t('Saini Bili', 'Sign Bill')),
                      ),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: _C.purple),
                        onPressed: () => _openCollectPaymentModal(activeOrder, initialMode: 'Split Pay'),
                        icon: const Icon(Icons.call_split_rounded, size: 16),
                        label: Text('Split Payment'),
                      ),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: _C.emerald, padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12)),
                        onPressed: () => _openCollectPaymentModal(activeOrder, initialMode: 'Cash'),
                        icon: const Icon(Icons.payments_outlined, size: 17),
                        label: Text(t('Pokea Malipo', 'Collect Payment')),
                      ),
                    ]),
                  ]),
          ),
        ),
      ]),
    );
  }

  // ---------------------------------------------------------------------------
  // TAB 3: CLOSED BILLS
  // ---------------------------------------------------------------------------
  Widget _buildClosedBills() {
    final cash = (_recon?['cashCollectedTzs'] as num?)?.toDouble() ?? 0;
    final mpesa = (_recon?['mpesaCollectedTzs'] as num?)?.toDouble() ?? 0;
    final signed = (_recon?['signedBillsTzs'] as num?)?.toDouble() ?? 0;
    final total = (_recon?['totalCollectedTzs'] as num?)?.toDouble() ??
        _closedOrders.fold<double>(0, (s, o) => s + o.paidAmountTzs);

    final openDebts = _signedDebts.where((d) => d['released'] != true).toList();
    final showSignedOnly = _closedFilter == 'Signed';
    final displayDebts = (showSignedOnly ? _signedDebts : openDebts).where((d) {
      if (_closedSearch.trim().isEmpty) return true;
      final q = _closedSearch.toLowerCase();
      return '${d['orderNumber'] ?? ''} ${d['signerName'] ?? ''} ${d['signerRole'] ?? ''}'.toLowerCase().contains(q);
    }).toList();

    final filtered = _closedOrders.where((o) {
      if (showSignedOnly) return false;
      if (_closedFilter == 'Cash' && o.paymentMode.toLowerCase() != 'cash') {
        // Keep visible if payment mode is generic OpenTab; API reconciles exact method
      }
      if (_closedSearch.trim().isNotEmpty) {
        final q = _closedSearch.toLowerCase();
        if (!o.orderNumber.toLowerCase().contains(q) && !o.tableOrTabLabel.toLowerCase().contains(q)) return false;
      }
      return true;
    }).toList();

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(spacing: 12, runSpacing: 12, children: [
          _kpiCard('Cash', 'TZS ${money(cash)}', t('Malipo ya taslimu', 'Cash settlements'), Icons.attach_money_rounded, _C.emerald, _C.emeraldTint),
          _kpiCard('M-Pesa', 'TZS ${money(mpesa)}', t('Lipa Namba / Simu', 'Mobile money'), Icons.phone_android_rounded, _C.blue, _C.blueTint),
          _kpiCard('Signed Bills', 'TZS ${money(signed)}', '${openDebts.length} ${t('madeni wazi', 'open debts')}', Icons.draw_rounded, _C.amber, _C.amberTint),
          _kpiCard(t('Jumla', 'Total Collected'), 'TZS ${money(total)}', '${_closedOrders.length} ${t('bili zilizofungwa', 'closed bills')}', Icons.summarize_outlined, _C.purple, _C.purpleTint),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          for (final f in ['All', 'Cash', 'M-Pesa', 'Signed', 'Split'])
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ChoiceChip(
                label: Text(f == 'Signed' && openDebts.isNotEmpty ? 'Signed (${openDebts.length})' : f),
                selected: _closedFilter == f,
                selectedColor: f == 'Signed' ? _C.amberTint : _C.blueTint,
                onSelected: (_) => setState(() => _closedFilter = f),
              ),
            ),
          const Spacer(),
          SizedBox(
            width: 240,
            child: TextField(
              onChanged: (v) => setState(() => _closedSearch = v),
              decoration: _inputDeco(t('Tafuta risiti au deni...', 'Search receipt or debt...')).copyWith(prefixIcon: const Icon(Icons.search_rounded, size: 17)),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        if (displayDebts.isNotEmpty) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _C.amberTint,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFFCD34D)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                const Icon(Icons.draw_rounded, size: 16, color: _C.amber),
                const SizedBox(width: 6),
                Text(
                  t('Bili Zilizosainiwa (Madeni) — Keshia ndiye anayepokea malipo', 'Signed Bills / Debts — Cashier settles with PIN'),
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Color(0xFF92400E)),
                ),
              ]),
              const SizedBox(height: 6),
              for (final d in displayDebts.take(showSignedOnly ? 40 : 6))
                Container(
                  margin: const EdgeInsets.only(top: 5),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(color: _C.surface, borderRadius: BorderRadius.circular(10), border: Border.all(color: _C.border)),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${d['signerName']} (${d['signerRole']}) · ${d['orderNumber']}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: _C.ink)),
                        Text('${d['reason'] ?? ''}', style: const TextStyle(fontSize: 11, color: _C.muted), overflow: TextOverflow.ellipsis),
                      ]),
                    ),
                    Text('TZS ${money((d['balanceTzs'] as num?) ?? 0)}', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: d['released'] == true ? _C.emerald : _C.amber)),
                    const SizedBox(width: 10),
                    if (d['released'] == true)
                      Text(t('Imelipwa', 'Settled'), style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: _C.emerald))
                    else if (widget.canConfirmPayments)
                      FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: _C.emerald, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7)),
                        onPressed: () => _receiveSignedDebtDialog(d),
                        icon: const Icon(Icons.payments_outlined, size: 15),
                        label: Text(t('Pokea Deni', 'Receive Debt'), style: const TextStyle(fontSize: 11.5)),
                      ),
                  ]),
                ),
            ]),
          ),
        ],
        if (!showSignedOnly)
          Expanded(
            child: _card(
              padding: EdgeInsets.zero,
              child: filtered.isEmpty
                  ? Center(child: Text(t('Hakuna bili zilizofungwa bado.', 'No closed bills yet.'), style: const TextStyle(color: _C.muted)))
                  : ListView.separated(
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const Divider(height: 1, color: _C.border),
                      itemBuilder: (_, i) {
                        final o = filtered[i];
                        return ListTile(
                          title: Text('${o.orderNumber} · ${o.tableOrTabLabel}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: _C.ink)),
                          subtitle: Text('${o.waiterName} · ${o.paymentStatus}', style: const TextStyle(fontSize: 11.5, color: _C.muted)),
                          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                            Text('TZS ${money(o.paidAmountTzs)}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: _C.emerald)),
                            const SizedBox(width: 12),
                            OutlinedButton.icon(
                              onPressed: () => _printOrderBill(o, copy: 2),
                              icon: const Icon(Icons.print_outlined, size: 15),
                              label: Text(t('Reprint Copy', 'Reprint Copy')),
                            ),
                          ]),
                        );
                      },
                    ),
            ),
          )
        else if (displayDebts.isEmpty)
          Expanded(
            child: _card(
              child: Center(child: Text(t('Hakuna bili zilizosainiwa.', 'No signed bills recorded.'), style: const TextStyle(color: _C.muted))),
            ),
          ),
      ]),
    );
  }

  // ---------------------------------------------------------------------------
  // TAB 4: CUSTOMER PREPAIDS
  // ---------------------------------------------------------------------------
  Future<void> _addPrepaidCustomerDialog() async {
    final unit = _unit;
    if (unit == null) return;
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final depCtrl = TextEditingController(text: '0');
    final pinCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t('Mteja Mpya wa Prepaid', 'New Prepaid Customer')),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: nameCtrl, decoration: _inputDeco(t('Jina Kamili', 'Full Name'))),
          const SizedBox(height: 10),
          TextField(controller: phoneCtrl, decoration: _inputDeco(t('Simu', 'Phone'))),
          const SizedBox(height: 10),
          TextField(controller: depCtrl, keyboardType: TextInputType.number, decoration: _inputDeco(t('Amana ya Kwanza (TZS)', 'Initial Deposit (TZS)'))),
          const SizedBox(height: 10),
          TextField(controller: pinCtrl, obscureText: true, keyboardType: TextInputType.number, decoration: _inputDeco(t('PIN (kama kuna amana)', 'PIN (if depositing)'))),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('Ghairi', 'Cancel'))),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: _C.emerald), onPressed: () => Navigator.pop(ctx, nameCtrl.text.trim().isNotEmpty), child: Text(t('Hifadhi', 'Create'))),
        ],
      ),
    );
    if (ok == true) {
      final res = await ApiService.createBarPrepaidCustomer(
        businessUnitId: unit,
        fullName: nameCtrl.text.trim(),
        phoneNumber: phoneCtrl.text.trim(),
        initialDepositTzs: double.tryParse(depCtrl.text.replaceAll(',', '')) ?? 0,
        paymentMethod: _prepaidMethod,
        pin: pinCtrl.text.trim(),
      );
      if (mounted) {
        if (res['success'] == true) {
          widget.onNotify(t('Akaunti ya Prepaid imeundwa.', 'Prepaid account created.'));
          _loadDeskData();
        } else {
          widget.onNotify((res['error'] ?? 'Failed').toString(), isError: true);
        }
      }
    }
    nameCtrl.dispose();
    phoneCtrl.dispose();
    depCtrl.dispose();
    pinCtrl.dispose();
  }

  Future<void> _postPrepaid(String type) async {
    final unit = _unit;
    if (unit == null || _selectedPrepaidId == null) return;
    final amt = double.tryParse(_prepaidAmtCtrl.text.replaceAll(',', '')) ?? 0;
    if (amt <= 0 || _prepaidPinCtrl.text.trim().length < 4) {
      widget.onNotify(t('Weka kiasi sahihi na PIN ya tarakimu 4.', 'Enter valid amount and 4-digit PIN.'), isError: true);
      return;
    }
    final res = await ApiService.postBarPrepaidTransaction(
      businessUnitId: unit,
      accountId: _selectedPrepaidId!,
      type: type,
      amountTzs: amt,
      paymentMethod: _prepaidMethod,
      memo: _prepaidMemoCtrl.text.trim(),
      pin: _prepaidPinCtrl.text.trim(),
    );
    if (!mounted) return;
    if (res['success'] == true) {
      _prepaidAmtCtrl.clear();
      _prepaidMemoCtrl.clear();
      _prepaidPinCtrl.clear();
      widget.onNotify(type == 'Deposit' ? t('Amana imeongezwa.', 'Funds deposited.') : t('Salio limerudishwa.', 'Balance refunded.'));
      _loadDeskData();
    } else {
      widget.onNotify((res['error'] ?? 'Failed').toString(), isError: true);
    }
  }

  Widget _buildCustomerPrepaids() {
    final filtered = _prepaidAccounts.where((a) {
      if (_prepaidSearch.trim().isEmpty) return true;
      final q = _prepaidSearch.toLowerCase();
      return (a['fullName'] ?? a['FullName'] ?? '').toString().toLowerCase().contains(q) ||
          (a['phoneNumber'] ?? a['PhoneNumber'] ?? '').toString().toLowerCase().contains(q);
    }).toList();
    final selected = filtered.where((a) => (a['id'] ?? a['Id']).toString() == _selectedPrepaidId).firstOrNull ?? filtered.firstOrNull;
    final selId = selected != null ? (selected['id'] ?? selected['Id']).toString() : null;
    final selName = selected != null ? (selected['fullName'] ?? selected['FullName'] ?? '').toString() : '';
    final selBal = selected != null ? ((selected['balanceTzs'] ?? selected['BalanceTzs']) as num? ?? 0).toDouble() : 0.0;
    final acctLedger = _prepaidLedger.where((l) => selId == null || (l['accountId'] ?? l['AccountId']).toString() == selId).toList();

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: 300,
          child: _card(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(child: Text(t('Akaunti za Prepaids', 'Prepaid Accounts'), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: _C.ink))),
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: _C.emerald, padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6)),
                  onPressed: _addPrepaidCustomerDialog,
                  icon: const Icon(Icons.add, size: 15),
                  label: Text(t('Mpya', 'Add New'), style: const TextStyle(fontSize: 11.5)),
                ),
              ]),
              const SizedBox(height: 10),
              TextField(
                onChanged: (v) => setState(() => _prepaidSearch = v),
                decoration: _inputDeco(t('Tafuta mteja...', 'Search customer...')).copyWith(prefixIcon: const Icon(Icons.search_rounded, size: 17)),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: filtered.isEmpty
                    ? Center(child: Text(t('Hakuna wateja wa prepaid.', 'No prepaid accounts yet.'), style: const TextStyle(color: _C.muted, fontSize: 12)))
                    : ListView.builder(
                        itemCount: filtered.length,
                        itemBuilder: (_, i) {
                          final a = filtered[i];
                          final id = (a['id'] ?? a['Id']).toString();
                          final bal = ((a['balanceTzs'] ?? a['BalanceTzs']) as num? ?? 0).toDouble();
                          final active = selId == id;
                          return ListTile(
                            dense: true,
                            selected: active,
                            selectedTileColor: _C.emeraldTint,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            onTap: () => setState(() => _selectedPrepaidId = id),
                            title: Text((a['fullName'] ?? a['FullName'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                            subtitle: Text((a['phoneNumber'] ?? a['PhoneNumber'] ?? '').toString(), style: const TextStyle(fontSize: 11, color: _C.muted)),
                            trailing: Text(money(bal), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12.5, color: _C.emerald)),
                          );
                        },
                      ),
              ),
            ]),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: selected == null
              ? _card(child: Center(child: Text(t('Ongeza au chagua mteja wa prepaid.', 'Add or select a prepaid customer.'), style: const TextStyle(color: _C.muted))))
              : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [Color(0xFF059669), Color(0xFF047857)]),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(selName, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 4),
                        Text(t('Salio Linalopatikana (Available Balance)', 'Available Balance'), style: const TextStyle(color: Color(0xFFD1FAE5), fontSize: 12)),
                      ]),
                      Text('TZS ${money(selBal)}', style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900)),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  _card(
                    child: Wrap(spacing: 10, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      ChoiceChip(label: const Text('Cash'), selected: _prepaidMethod == 'Cash', onSelected: (_) => setState(() => _prepaidMethod = 'Cash')),
                      ChoiceChip(label: const Text('M-Pesa'), selected: _prepaidMethod == 'M-Pesa', onSelected: (_) => setState(() => _prepaidMethod = 'M-Pesa')),
                      SizedBox(width: 150, child: TextField(controller: _prepaidAmtCtrl, keyboardType: TextInputType.number, decoration: _inputDeco(t('Kiasi (TZS)', 'Amount')))),
                      SizedBox(width: 180, child: TextField(controller: _prepaidMemoCtrl, decoration: _inputDeco(t('Maelezo', 'Memo')))),
                      SizedBox(width: 110, child: TextField(controller: _prepaidPinCtrl, obscureText: true, keyboardType: TextInputType.number, decoration: _inputDeco('PIN'))),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: _C.emerald),
                        onPressed: () => _postPrepaid('Deposit'),
                        icon: const Icon(Icons.add_circle_outline, size: 16),
                        label: Text(t('Weka Amana', 'Deposit Funds')),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _postPrepaid('Refund'),
                        icon: const Icon(Icons.undo_rounded, size: 16, color: _C.rose),
                        label: Text(t('Rudisha Salio', 'Refund Balance'), style: const TextStyle(color: _C.rose)),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: _card(
                      padding: const EdgeInsets.all(12),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(t('Historia ya Hivi Karibuni', 'Recent Prepaid Ledger'), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: _C.ink)),
                        const SizedBox(height: 8),
                        Expanded(
                          child: acctLedger.isEmpty
                              ? Center(child: Text(t('Hakuna miamala bado.', 'No ledger transactions yet.'), style: const TextStyle(color: _C.muted, fontSize: 12)))
                              : ListView.separated(
                                  itemCount: acctLedger.length,
                                  separatorBuilder: (_, __) => const Divider(height: 1, color: _C.border),
                                  itemBuilder: (_, i) {
                                    final l = acctLedger[i];
                                    final type = (l['type'] ?? l['Type'] ?? '').toString();
                                    final isDep = type == 'Deposit';
                                    final amt = ((l['amountTzs'] ?? l['AmountTzs']) as num? ?? 0).toDouble();
                                    return ListTile(
                                      dense: true,
                                      leading: Icon(isDep ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded, color: isDep ? _C.emerald : _C.rose, size: 18),
                                      title: Text('$type · ${l['paymentMethod'] ?? l['PaymentMethod'] ?? ''}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                                      subtitle: Text('${l['memo'] ?? l['Memo'] ?? ''}', style: const TextStyle(fontSize: 11, color: _C.muted)),
                                      trailing: Text('${isDep ? '+' : '-'}${money(amt)}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900, color: isDep ? _C.emerald : _C.rose)),
                                    );
                                  },
                                ),
                        ),
                      ]),
                    ),
                  ),
                ]),
        ),
      ]),
    );
  }

  // ---------------------------------------------------------------------------
  // TAB 5: ATTENDANT SALES & CLOSE SHIFT (SIGN OUT)
  // ---------------------------------------------------------------------------
  Future<void> _submitCloseShift() async {
    final unit = _unit;
    if (unit == null) return;
    if (_closePinCtrl.text.trim().length < 4) {
      widget.onNotify(t('Weka PIN ya keshia kufunga zamu.', 'Enter cashier PIN to close shift.'), isError: true);
      return;
    }
    setState(() => _closingShift = true);
    final res = await ApiService.closeCashierShift(
      businessUnitId: unit,
      physicalCashTzs: double.tryParse(_physicalCashCtrl.text.replaceAll(',', '')) ?? 0,
      cashExpensesTzs: double.tryParse(_expensesCtrl.text.replaceAll(',', '')) ?? 0,
      notes: _closeNotesCtrl.text.trim(),
      pin: _closePinCtrl.text.trim(),
    );
    if (!mounted) return;
    setState(() => _closingShift = false);
    if (res['success'] == true) {
      final z = res['zReport'] as Map<String, dynamic>? ?? {};
      _closePinCtrl.clear();
      widget.onNotify(t('Zamu imefungwa rasmi (Z-Report).', 'Shift closed officially (Z-Report saved).'));
      await BarBill.report(
        'Cashier Z-Report',
        ['Metric', 'TZS'],
        [
          ['Cash Collected', money((z['cashCollectedTzs'] as num?) ?? 0)],
          ['M-Pesa Collected', money((z['mpesaCollectedTzs'] as num?) ?? 0)],
          ['Cash Expenses', money((z['cashExpensesTzs'] as num?) ?? 0)],
          ['Expected Cash', money((z['expectedCashTzs'] as num?) ?? 0)],
          ['Physical Cash', money((z['physicalCashTzs'] as num?) ?? 0)],
          ['Variance', money((z['varianceTzs'] as num?) ?? 0)],
        ],
        'print',
      );
      _loadDeskData();
    } else {
      widget.onNotify((res['error'] ?? 'Could not close shift').toString(), isError: true);
    }
  }

  Widget _buildAttendantAndCloseShift() {
    final byAttendant = (_recon?['byAttendant'] as List?)?.whereType<Map>().toList() ?? [];
    final cash = (_recon?['cashCollectedTzs'] as num?)?.toDouble() ?? 0;
    final mpesa = (_recon?['mpesaCollectedTzs'] as num?)?.toDouble() ?? 0;
    final signed = (_recon?['signedBillsTzs'] as num?)?.toDouble() ?? 0;
    final expenses = double.tryParse(_expensesCtrl.text.replaceAll(',', '')) ?? 0;
    final expectedDrawer = cash - expenses;
    final physical = double.tryParse(_physicalCashCtrl.text.replaceAll(',', '')) ?? 0;
    final variance = physical - expectedDrawer;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          flex: 6,
          child: _card(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(child: Text(t('Ripoti ya Mauzo kwa Wahudumu', 'Attendant Sales Report'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: _C.ink))),
                for (final fmt in [('print', 'Print'), ('xlsx', 'Excel'), ('pdf', 'PDF')])
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: OutlinedButton(
                      onPressed: () => BarBill.report(
                        'Attendant Sales Report',
                        ['Attendant', 'Orders', 'Total', 'Paid', 'Pending'],
                        [
                          for (final r in byAttendant)
                            [
                              '${r['name'] ?? ''}',
                              '${r['orders'] ?? 0}',
                              money((r['totalTzs'] as num?) ?? 0),
                              money((r['paidTzs'] as num?) ?? 0),
                              money((r['pendingTzs'] as num?) ?? 0),
                            ]
                        ],
                        fmt.$1,
                      ),
                      child: Text(fmt.$2, style: const TextStyle(fontSize: 11.5)),
                    ),
                  ),
              ]),
              const SizedBox(height: 12),
              Expanded(
                child: byAttendant.isEmpty
                    ? Center(child: Text(t('Hakuna mauzo bado kwa zamu hii.', 'No attendant sales yet for this shift.'), style: const TextStyle(color: _C.muted)))
                    : ListView.separated(
                        itemCount: byAttendant.length,
                        separatorBuilder: (_, __) => const Divider(height: 1, color: _C.border),
                        itemBuilder: (_, i) {
                          final r = byAttendant[i];
                          return ListTile(
                            leading: CircleAvatar(backgroundColor: _C.blueTint, child: const Icon(Icons.person_outline_rounded, color: _C.blue, size: 18)),
                            title: Text('${r['name'] ?? 'Staff'}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                            subtitle: Text('${r['orders'] ?? 0} orders · ${r['closedCount'] ?? 0} closed · ${r['pendingCount'] ?? 0} open', style: const TextStyle(fontSize: 11.5, color: _C.muted)),
                            trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                              Text('TZS ${money((r['totalTzs'] as num?) ?? 0)}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: _C.ink)),
                              Text('${t('Wazi', 'Open')}: ${money((r['pendingTzs'] as num?) ?? 0)}', style: const TextStyle(fontSize: 10.5, color: _C.amber, fontWeight: FontWeight.w700)),
                            ]),
                          );
                        },
                      ),
              ),
            ]),
          ),
        ),
        const SizedBox(width: 14),
        SizedBox(
          width: 390,
          child: _card(
            child: SingleChildScrollView(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  const Icon(Icons.lock_clock_outlined, color: _C.ink),
                  const SizedBox(width: 8),
                  Text(t('Funga Zamu (Sign Out)', 'Close Shift / Sign Out'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: _C.ink)),
                ]),
                const Divider(height: 18, color: _C.border),
                _reconRow('Cash Collected', 'TZS ${money(cash)}', _C.emerald),
                _reconRow('M-Pesa / Mobile', 'TZS ${money(mpesa)}', _C.blue),
                _reconRow('Signed Bills (Debt)', 'TZS ${money(signed)}', _C.amber),
                const SizedBox(height: 10),
                TextField(controller: _expensesCtrl, keyboardType: TextInputType.number, onChanged: (_) => setState(() {}), decoration: _inputDeco(t('Matumizi ya Cash (TZS)', 'Cash Expenses (TZS)'))),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: _C.blueTint, borderRadius: BorderRadius.circular(10)),
                  child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Text(t('Cash Inayotarajiwa Drooni', 'Expected Cash in Drawer'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _C.blue)),
                    Text('TZS ${money(expectedDrawer)}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: _C.blue)),
                  ]),
                ),
                const SizedBox(height: 10),
                TextField(controller: _physicalCashCtrl, keyboardType: TextInputType.number, onChanged: (_) => setState(() {}), decoration: _inputDeco(t('Cash Halisi Iliyohesabiwa (TZS)', 'Physical Cash Counted (TZS)'))),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: variance == 0 ? _C.emeraldTint : (variance > 0 ? _C.amberTint : _C.roseTint),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Text(t('Tofauti (Variance)', 'Cash Variance'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                    Text('${variance >= 0 ? '+' : ''}${money(variance)} TZS',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: variance == 0 ? _C.emerald : (variance > 0 ? _C.amber : _C.rose))),
                  ]),
                ),
                const SizedBox(height: 10),
                TextField(controller: _closeNotesCtrl, decoration: _inputDeco(t('Maelezo (Optional)', 'Notes (Optional)'))),
                const SizedBox(height: 10),
                TextField(controller: _closePinCtrl, obscureText: true, keyboardType: TextInputType.number, decoration: _inputDeco(t('PIN ya Keshia', 'Cashier PIN'))),
                const SizedBox(height: 14),
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: _C.ink, padding: const EdgeInsets.symmetric(vertical: 14)),
                  onPressed: _closingShift ? null : _submitCloseShift,
                  icon: _closingShift
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.print_rounded, size: 17),
                  label: Text(t('Funga Zamu & Chapisha Z-Report', 'Close Shift & Print Z-Report')),
                ),
              ]),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _reconRow(String label, String value, Color color) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(label, style: const TextStyle(fontSize: 12.5, color: _C.muted, fontWeight: FontWeight.w600)),
          Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: color)),
        ]),
      );
}
