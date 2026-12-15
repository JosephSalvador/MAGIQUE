import 'package:flutter/material.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ui/core/theme/app_theme.dart';

class FinanceAccountingScreen extends StatefulWidget {
  final AppState state;

  const FinanceAccountingScreen({super.key, required this.state});

  @override
  State<FinanceAccountingScreen> createState() => _FinanceAccountingScreenState();
}

class _FinanceAccountingScreenState extends State<FinanceAccountingScreen> {
  static String _fmtNum(num value) {
    final rounded = value.round().toString();
    return rounded.replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},');
  }
  bool _loading = true;
  List<Map<String, dynamic>> _requests = [];
  Map<String, dynamic>? _arAging;
  Map<String, dynamic>? _pnl;
  Map<String, dynamic>? _vat;
  Map<String, dynamic>? _trialBalance;
  List<Map<String, dynamic>> _journals = [];
  List<Map<String, dynamic>> _periods = [];

  int get _tabIndex => widget.state.subScreenIndex.clamp(0, 3);

  String? get _buId {
    final bu = widget.state.currentPersona.businessUnitId;
    if (bu != null && bu.isNotEmpty) return bu;
    return widget.state.businessUnits.isNotEmpty ? widget.state.businessUnits.first.id : null;
  }

  bool get _isApprover =>
      widget.state.currentPersona.role == UserRole.departmentHead ||
      widget.state.currentPersona.role == UserRole.barOperationsManager ||
      widget.state.currentPersona.role == UserRole.barSupervisor ||
      widget.state.currentPersona.role == UserRole.accountantBilling ||
      widget.state.currentPersona.isGroupOwner;

  bool get _isAccountantOrMd =>
      widget.state.currentPersona.role == UserRole.accountantBilling ||
      widget.state.currentPersona.isGroupOwner;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void didUpdateWidget(covariant FinanceAccountingScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state.subScreenIndex != widget.state.subScreenIndex) {
      _loadData();
    }
  }

  Future<void> _loadData() async {
    if (!mounted) return;
    setState(() => _loading = true);
    final buId = _buId;
    final params = buId != null ? {'businessUnitId': buId} : <String, String>{};

    final reqs = await ApiService.fetchFinanceRequests(
      businessUnitId: buId,
      ownOnly: _tabIndex == 0 && !_isApprover,
    );

    Map<String, dynamic>? aging;
    Map<String, dynamic>? pnl;
    Map<String, dynamic>? vat;
    Map<String, dynamic>? tb;
    List<Map<String, dynamic>> journals = [];
    List<Map<String, dynamic>> periods = [];

    if (_tabIndex == 2 && _isAccountantOrMd) {
      aging = await ApiService.fetchFinanceJson('/api/v1/invoices/ar-aging', params: params);
    } else if (_tabIndex == 3 && (_isAccountantOrMd || widget.state.currentPersona.role == UserRole.inventoryAuditor)) {
      final results = await Future.wait([
        ApiService.fetchFinanceJson('/api/v1/finance/reports/profit-and-loss', params: params),
        ApiService.fetchFinanceJson('/api/v1/finance/reports/vat-summary', params: params),
        ApiService.fetchFinanceJson('/api/v1/finance/reports/trial-balance', params: params),
        ApiService.fetchFinanceList('/api/v1/finance/journals', params: params),
        ApiService.fetchFinanceList('/api/v1/finance/periods', params: params),
      ]);
      pnl = results[0] as Map<String, dynamic>?;
      vat = results[1] as Map<String, dynamic>?;
      tb = results[2] as Map<String, dynamic>?;
      journals = results[3] as List<Map<String, dynamic>>;
      periods = results[4] as List<Map<String, dynamic>>;
    }

    if (!mounted) return;
    setState(() {
      _requests = reqs;
      _arAging = aging;
      _pnl = pnl;
      _vat = vat;
      _trialBalance = tb;
      _journals = journals;
      _periods = periods;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.state.isSwahili;
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sw ? 'Fedha, Vocha & Ripoti' : 'Finance, Vouchers & Auto Reports',
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      sw
                          ? 'Maombi ya haraka ya wafanyakazi, idhini za kielektroniki, na ripoti za moja kwa moja.'
                          : 'Simple staff voucher requests, maker-checker approvals, and automatic GL reports.',
                      style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              ElevatedButton.icon(
                onPressed: _openNewRequestDialog,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(sw ? 'Ombi Jipya' : 'New Request'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryBlue,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                onPressed: _loadData,
                icon: const Icon(Icons.refresh_rounded),
                tooltip: sw ? 'Onyesha upya' : 'Refresh',
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : switch (_tabIndex) {
                    0 => _buildRequestsList(approvalsMode: false),
                    1 => _buildRequestsList(approvalsMode: true),
                    2 => _buildArAgingView(),
                    _ => _buildAutoReportsView(),
                  },
          ),
        ],
      ),
    );
  }

  Widget _buildRequestsList({required bool approvalsMode}) {
    final items = approvalsMode
        ? _requests.where((r) {
            final status = (r['status'] ?? 0) as int;
            return status >= 1 && status <= 4; // Submitted -> FinalApproved
          }).toList()
        : _requests;

    if (items.isEmpty) {
      return Center(
        child: Text(
          approvalsMode ? 'No pending requests in your approval queue.' : 'No financial requests yet. Tap "New Request" to submit one.',
          style: const TextStyle(color: AppColors.textMuted, fontSize: 14),
        ),
      );
    }

    return ListView.separated(
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, idx) {
        final r = items[idx];
        final status = (r['status'] ?? 1) as int;
        final type = (r['requestType'] ?? 1) as int;
        final amount = ((r['amountTzs'] ?? 0) as num).toDouble();
        final reqId = r['id'].toString();
        final isOwn = r['requesterUserId']?.toString() == ApiService.currentUserId;

        return Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: AppColors.borderLight),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: AppColors.primaryBlue.withValues(alpha: 0.1),
                  child: const Icon(Icons.receipt_long_rounded, color: AppColors.primaryBlue, size: 20),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            '${r['requestNumber'] ?? ''} • ${r['title'] ?? ''}',
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                          ),
                          const SizedBox(width: 8),
                          _statusChip(status),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${_typeLabel(type)} • ${r['plainCategory'] ?? ''} • By ${r['requesterName'] ?? ''} (${r['departmentName'] ?? ''})',
                        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'TZS ${_fmtNum(amount)}',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppColors.textPrimary),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      children: [
                        if (approvalsMode && status == 1 && !isOwn && _canDeptApprove())
                          _actionBtn('Dept Approve', AppColors.primaryBlue, () => _runDeptApprove(reqId, true)),
                        if (approvalsMode && (status == 1 || status == 2) && !isOwn && widget.state.currentPersona.role == UserRole.accountantBilling)
                          _actionBtn('Verify GL', Colors.indigo, () => _runAccountantVerify(reqId, true)),
                        if (approvalsMode && status == 3 && !isOwn && widget.state.currentPersona.isGroupOwner)
                          _actionBtn('Final Approve (PIN)', AppColors.successGreen, () => _runPinAction('/api/v1/finance/requests/$reqId/final-approve', {'approve': true})),
                        if (approvalsMode && status == 4 && widget.state.currentPersona.role == UserRole.accountantBilling)
                          _actionBtn('Disburse (PIN)', AppColors.successGreen, () => _runDisburse(reqId)),
                        if (!approvalsMode && status == 6 && type == 2)
                          _actionBtn('Retire Imprest', AppColors.warningAmber, () => _openRetireImprestDialog(reqId, amount)),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildArAgingView() {
    if (_arAging == null) {
      return const Center(child: Text('AR Aging unavailable for current role.', style: TextStyle(color: AppColors.textMuted)));
    }
    final lines = (_arAging!['lines'] as List?)?.whereType<Map<String, dynamic>>().toList() ?? [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _kpiCard('Current', _arAging!['currentTzs'], AppColors.successGreen),
            _kpiCard('1-30 Days', _arAging!['days1To30Tzs'], AppColors.primaryBlue),
            _kpiCard('31-60 Days', _arAging!['days31To60Tzs'], AppColors.warningAmber),
            _kpiCard('61-90 Days', _arAging!['days61To90Tzs'], Colors.deepOrange),
            _kpiCard('90+ Days', _arAging!['days90PlusTzs'], AppColors.dangerRed),
          ],
        ),
        const SizedBox(height: 16),
        Expanded(
          child: lines.isEmpty
              ? const Center(child: Text('All Tax Invoices are settled!', style: TextStyle(color: AppColors.textMuted)))
              : ListView.separated(
                  itemCount: lines.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final l = lines[i];
                    return ListTile(
                      title: Text('${l['invoiceNumber']} • ${l['clientName']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text('Bucket: ${l['bucket']} • ${l['daysOverdue']} days overdue'),
                      trailing: Text('TZS ${_fmtNum((l['balanceDue'] as num).toDouble())}', style: const TextStyle(fontWeight: FontWeight.w800)),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildAutoReportsView() {
    final tbRows = (_trialBalance?['rows'] as List?)?.whereType<Map<String, dynamic>>().toList() ?? [];
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _kpiCard('Total Revenue (P&L)', _pnl?['totalRevenueTzs'] ?? 0, AppColors.successGreen),
              _kpiCard('Total Expenses (P&L)', _pnl?['totalExpensesTzs'] ?? 0, AppColors.warningAmber),
              _kpiCard('Net Profit (P&L)', _pnl?['netProfitTzs'] ?? 0, AppColors.primaryBlue),
              _kpiCard('Net VAT Payable', _vat?['netVatPayableTzs'] ?? 0, Colors.indigo),
            ],
          ),
          const SizedBox(height: 20),
          const Text('Automatic Trial Balance', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: AppColors.borderLight)),
            child: tbRows.isEmpty
                ? const Padding(padding: EdgeInsets.all(16), child: Text('No posted General Ledger entries yet.'))
                : Column(
                    children: tbRows.map((r) => ListTile(
                      dense: true,
                      title: Text('${r['accountCode']} • ${r['accountName']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text('Debit: ${_fmtNum((r['totalDebitTzs'] as num).toDouble())} | Credit: ${_fmtNum((r['totalCreditTzs'] as num).toDouble())}'),
                      trailing: Text('Net: TZS ${_fmtNum((r['netBalanceTzs'] as num).toDouble())}', style: const TextStyle(fontWeight: FontWeight.w700)),
                    )).toList(),
                  ),
          ),
          const SizedBox(height: 20),
          const Text('Fiscal Periods & Journal Feed', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          if (_periods.isNotEmpty)
            Wrap(
              spacing: 8,
              children: _periods.map((p) {
                final isLocked = p['status'] == 3;
                return Chip(
                  label: Text('${p['name']} (${isLocked ? 'Locked' : 'Open'})'),
                  deleteIcon: !isLocked && widget.state.currentPersona.isGroupOwner ? const Icon(Icons.lock_outline, size: 16) : null,
                  onDeleted: !isLocked && widget.state.currentPersona.isGroupOwner
                      ? () => _runPinAction('/api/v1/finance/periods/${p['id']}/close', {})
                      : null,
                );
              }).toList(),
            ),
          const SizedBox(height: 10),
          ..._journals.take(15).map((j) => ListTile(
                dense: true,
                leading: const Icon(Icons.book_outlined, size: 18),
                title: Text('${j['entryNumber']} • ${j['description']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text('Source: ${j['sourceType']} • Ref: ${j['referenceNumber'] ?? '-'}'),
                trailing: Text('TZS ${_fmtNum((j['totalDebitTzs'] as num).toDouble())}'),
              )),
        ],
      ),
    );
  }

  Widget _kpiCard(String label, dynamic value, Color color) {
    final v = (value is num) ? value.toDouble() : 0.0;
    return Container(
      width: 205,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text('TZS ${_fmtNum(v)}', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: color)),
        ],
      ),
    );
  }

  Widget _actionBtn(String label, Color color, VoidCallback onTap) => ElevatedButton(
        onPressed: onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          minimumSize: Size.zero,
          textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        ),
        child: Text(label),
      );

  bool _canDeptApprove() =>
      widget.state.currentPersona.role == UserRole.departmentHead ||
      widget.state.currentPersona.role == UserRole.barOperationsManager ||
      widget.state.currentPersona.role == UserRole.barSupervisor;

  String _typeLabel(int type) => switch (type) {
        1 => 'Payment Voucher',
        2 => 'Imprest Advance',
        3 => 'Expense Claim',
        4 => 'Purchase Requisition',
        5 => 'Salary Advance',
        _ => 'Billing Request',
      };

  Widget _statusChip(int status) {
    final (label, color) = switch (status) {
      1 => ('Submitted', AppColors.primaryBlue),
      2 => ('Dept Approved', Colors.indigo),
      3 => ('Verified (Needs MD)', AppColors.warningAmber),
      4 => ('Ready to Pay', Colors.teal),
      5 => ('Disbursed', AppColors.successGreen),
      6 => ('Pending Retirement', AppColors.warningAmber),
      7 => ('Retired', AppColors.successGreen),
      8 => ('Rejected', AppColors.dangerRed),
      _ => ('Cancelled', AppColors.textMuted),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
      child: Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700)),
    );
  }

  Future<void> _runDeptApprove(String id, bool approve) async {
    final res = await ApiService.postFinanceAction('/api/v1/finance/requests/$id/dept-approve', {'approve': approve});
    _showResult(res);
  }

  Future<void> _runAccountantVerify(String id, bool approve) async {
    final res = await ApiService.postFinanceAction('/api/v1/finance/requests/$id/verify', {'approve': approve});
    _showResult(res);
  }

  Future<void> _runPinAction(String path, Map<String, dynamic> payload) async {
    final pin = await _askPinDialog();
    if (pin == null) return;
    final res = await ApiService.postFinanceAction(path, {...payload, 'pin': pin});
    _showResult(res);
  }

  Future<void> _runDisburse(String id) async {
    final pin = await _askPinDialog();
    if (pin == null) return;
    final res = await ApiService.postFinanceAction('/api/v1/finance/requests/$id/disburse', {
      'paymentMethod': 'M-Pesa / Bank',
      'pin': pin,
    });
    _showResult(res);
  }

  void _showResult(Map<String, dynamic> res) {
    if (!mounted) return;
    final ok = res['success'] == true;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text((ok ? res['message'] : res['error']).toString()),
      backgroundColor: ok ? AppColors.successGreen : AppColors.dangerRed,
    ));
    if (ok) _loadData();
  }

  Future<String?> _askPinDialog() async {
    final ctrl = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Step-Up PIN Verification'),
        content: TextField(
          controller: ctrl,
          obscureText: true,
          keyboardType: TextInputType.number,
          maxLength: 4,
          decoration: const InputDecoration(labelText: 'Enter 4-digit PIN'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('Confirm')),
        ],
      ),
    );
  }

  Future<void> _openNewRequestDialog() async {
    final buId = _buId;
    if (buId == null) return;
    int reqType = 1;
    String category = 'Fuel & Transport';
    final titleCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    final payeeCtrl = TextEditingController();

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Submit Financial Request'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<int>(
                  initialValue: reqType,
                  decoration: const InputDecoration(labelText: 'Request Type'),
                  items: const [
                    DropdownMenuItem(value: 1, child: Text('Payment Request / Voucher')),
                    DropdownMenuItem(value: 2, child: Text('Cash Advance / Imprest')),
                    DropdownMenuItem(value: 3, child: Text('Expense Reimbursement')),
                    DropdownMenuItem(value: 4, child: Text('Purchase Requisition')),
                    DropdownMenuItem(value: 5, child: Text('Salary Advance')),
                  ],
                  onChanged: (v) => setDlg(() => reqType = v ?? 1),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: category,
                  decoration: const InputDecoration(labelText: 'Category (Auto-mapped to GL)'),
                  items: const [
                    DropdownMenuItem(value: 'Fuel & Transport', child: Text('Fuel & Transport')),
                    DropdownMenuItem(value: 'Repairs & Maintenance', child: Text('Repairs & Maintenance')),
                    DropdownMenuItem(value: 'Office & General Supplies', child: Text('Office & General Supplies')),
                    DropdownMenuItem(value: 'Utilities & Rent', child: Text('Utilities & Rent')),
                    DropdownMenuItem(value: 'Staff Welfare & Payroll', child: Text('Staff Welfare')),
                  ],
                  onChanged: (v) => setDlg(() => category = v ?? 'Fuel & Transport'),
                ),
                const SizedBox(height: 10),
                TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'What is it for?')),
                const SizedBox(height: 10),
                TextField(controller: amountCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Amount (TZS)')),
                const SizedBox(height: 10),
                TextField(controller: payeeCtrl, decoration: const InputDecoration(labelText: 'Payee / Supplier (optional)')),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                final amt = double.tryParse(amountCtrl.text.trim()) ?? 0;
                if (titleCtrl.text.trim().isEmpty || amt <= 0) return;
                Navigator.pop(ctx);
                final res = await ApiService.submitFinanceRequest(
                  businessUnitId: buId,
                  requestType: reqType,
                  title: titleCtrl.text.trim(),
                  plainCategory: category,
                  amountTzs: amt,
                  payeeName: payeeCtrl.text.trim().isEmpty ? null : payeeCtrl.text.trim(),
                );
                _showResult(res);
              },
              child: const Text('Submit'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openRetireImprestDialog(String reqId, double totalIssued) async {
    final descCtrl = TextEditingController();
    final recCtrl = TextEditingController();
    final spentCtrl = TextEditingController(text: totalIssued.toStringAsFixed(0));
    final cashCtrl = TextEditingController(text: '0');

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Retire Cash Advance / Imprest'),
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Issued Advance: TZS ${_fmtNum(totalIssued)}', style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'Receipt Description')),
              TextField(controller: recCtrl, decoration: const InputDecoration(labelText: 'Receipt #')),
              TextField(controller: spentCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Receipt Amount (TZS)')),
              TextField(controller: cashCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Unspent Cash Returned (TZS)')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final spent = double.tryParse(spentCtrl.text.trim()) ?? 0;
              final returned = double.tryParse(cashCtrl.text.trim()) ?? 0;
              Navigator.pop(ctx);
              final res = await ApiService.postFinanceAction('/api/v1/finance/requests/$reqId/retire', {
                'lines': [
                  {'description': descCtrl.text.trim().isEmpty ? 'Operational Receipt' : descCtrl.text.trim(), 'receiptNumber': recCtrl.text.trim(), 'amountTzs': spent}
                ],
                'returnedCashTzs': returned,
              });
              _showResult(res);
            },
            child: const Text('Retire Imprest'),
          ),
        ],
      ),
    );
  }
}
