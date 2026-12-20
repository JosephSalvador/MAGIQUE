import 'package:flutter/material.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ui/magique_ui.dart';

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
  bool _loaded = false;
  int _loadVersion = 0;
  List<Map<String, dynamic>> _requests = [];
  Map<String, dynamic>? _arAging;
  Map<String, dynamic>? _pnl;
  Map<String, dynamic>? _balanceSheet;
  Map<String, dynamic>? _cashFlow;
  Map<String, dynamic>? _vat;
  Map<String, dynamic>? _trialBalance;
  List<Map<String, dynamic>> _vendorBills = [];
  List<Map<String, dynamic>> _vendors = [];
  List<Map<String, dynamic>> _payrollRuns = [];
  List<Map<String, dynamic>> _budgetVariance = [];
  List<Map<String, dynamic>> _journals = [];
  List<Map<String, dynamic>> _periods = [];

  int get _tabIndex => widget.state.subScreenIndex.clamp(0, 5);

  String? get _buId {
    final bu = widget.state.currentPersona.businessUnitId;
    if (bu != null && bu.isNotEmpty) return bu;
    return widget.state.businessUnits.isNotEmpty ? widget.state.businessUnits.first.id : null;
  }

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
    final version = ++_loadVersion;
    final tab = _tabIndex;
    if (!_loaded) setState(() => _loading = true);
    final buId = _buId;
    final params = buId != null ? {'businessUnitId': buId} : <String, String>{};

    final reqs = await ApiService.fetchFinanceRequests(
      businessUnitId: buId,
      ownOnly: _tabIndex == 0,
    );

    Map<String, dynamic>? aging;
    Map<String, dynamic>? pnl;
    Map<String, dynamic>? bs;
    Map<String, dynamic>? cf;
    Map<String, dynamic>? vat;
    Map<String, dynamic>? tb;
    List<Map<String, dynamic>> bills = [];
    List<Map<String, dynamic>> vendors = [];
    List<Map<String, dynamic>> payrolls = [];
    List<Map<String, dynamic>> budgets = [];
    List<Map<String, dynamic>> journals = [];
    List<Map<String, dynamic>> periods = [];

    if (_tabIndex == 2 && _isAccountantOrMd) {
      aging = await ApiService.fetchFinanceJson('/api/v1/invoices/ar-aging', params: params);
    } else if (_tabIndex == 3 && _isAccountantOrMd) {
      final results = await Future.wait([
        ApiService.fetchFinanceJson('/api/v1/finance/reports/cash-flow', params: params),
        ApiService.fetchFinanceList('/api/v1/finance/vendor-bills', params: params),
        ApiService.fetchFinanceVendors(businessUnitId: buId),
      ]);
      cf = results[0] as Map<String, dynamic>?;
      bills = results[1] as List<Map<String, dynamic>>;
      vendors = results[2] as List<Map<String, dynamic>>;
    } else if (_tabIndex == 4 && _isAccountantOrMd) {
      final results = await Future.wait([
        ApiService.fetchFinanceList('/api/v1/finance/payroll/runs', params: params),
        ApiService.fetchFinanceList('/api/v1/finance/reports/budget-variance', params: params),
      ]);
      payrolls = results[0];
      budgets = results[1];
    } else if (_tabIndex == 5 && (_isAccountantOrMd || widget.state.currentPersona.role == UserRole.inventoryAuditor)) {
      final results = await Future.wait([
        ApiService.fetchFinanceJson('/api/v1/finance/reports/profit-and-loss', params: params),
        ApiService.fetchFinanceJson('/api/v1/finance/reports/balance-sheet', params: params),
        ApiService.fetchFinanceJson('/api/v1/finance/reports/vat-return', params: params),
        ApiService.fetchFinanceJson('/api/v1/finance/reports/trial-balance', params: params),
        ApiService.fetchFinanceList('/api/v1/finance/journals', params: params),
        ApiService.fetchFinanceList('/api/v1/finance/periods', params: params),
      ]);
      pnl = results[0] as Map<String, dynamic>?;
      bs = results[1] as Map<String, dynamic>?;
      vat = results[2] as Map<String, dynamic>?;
      tb = results[3] as Map<String, dynamic>?;
      journals = results[4] as List<Map<String, dynamic>>;
      periods = results[5] as List<Map<String, dynamic>>;
    }

    if (!mounted || version != _loadVersion || tab != _tabIndex) return;
    setState(() {
      _loaded = true;
      _requests = reqs;
      _arAging = aging;
      _pnl = pnl;
      _balanceSheet = bs;
      _cashFlow = cf;
      _vat = vat;
      _trialBalance = tb;
      _vendorBills = bills;
      _vendors = vendors;
      _payrollRuns = payrolls;
      _budgetVariance = budgets;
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
                    3 => _buildTreasuryAndApView(),
                    4 => _buildPayrollAndBudgetsView(),
                    _ => _buildAutoReportsView(),
                  },
          ),
        ],
      ),
    );
  }

  static int _parseRequestStatus(dynamic v) {
    if (v is int) return v;
    switch (v?.toString().toLowerCase()) {
      case 'submitted': return 1;
      case 'deptapproved': return 2;
      case 'accountantverified': return 3;
      case 'finalapproved': return 4;
      case 'disbursed': return 5;
      case 'pendingretirement': return 6;
      case 'retired': return 7;
      case 'rejected': return 8;
      case 'cancelled': return 9;
      default: return int.tryParse(v?.toString() ?? '') ?? 1;
    }
  }

  static int _parseRequestType(dynamic v) {
    if (v is int) return v;
    switch (v?.toString().toLowerCase()) {
      case 'paymentvoucher': return 1;
      case 'imprestadvance': return 2;
      case 'expenseclaim': return 3;
      case 'purchaserequisition': return 4;
      case 'salaryadvance': return 5;
      case 'billingrequest': return 6;
      default: return int.tryParse(v?.toString() ?? '') ?? 1;
    }
  }

  static int _parseSimpleStatus(dynamic v) {
    if (v is int) return v;
    switch (v?.toString().toLowerCase()) {
      case 'draft': return 1;
      case 'approved': return 2;
      case 'paid': return 3;
      case 'locked': return 3;
      default: return int.tryParse(v?.toString() ?? '') ?? 1;
    }
  }

  Widget _buildRequestsList({required bool approvalsMode}) {
    final currentUid = ApiService.currentUserId;
    final items = approvalsMode
        ? _requests.where((r) {
            final status = _parseRequestStatus(r['status']);
            final isOwn = currentUid != null && r['requesterUserId']?.toString() == currentUid;
            if (isOwn) return false; // Maker-Checker: never show own requests in Approvals Queue
            if (status < 1 || status > 4) return false;
            if (widget.state.currentPersona.role == UserRole.accountantBilling) {
              return status == 1 || status == 2 || status == 4;
            }
            if (widget.state.currentPersona.isGroupOwner) {
              return status == 3 || status == 1 || status == 2 || status == 4;
            }
            // Dept Head / Bar Manager / Bar Supervisor: only Submitted requests awaiting Dept approval
            return status == 1;
          }).toList()
        : _requests;

    final sw = widget.state.isSwahili;
    return SingleChildScrollView(
      child: MagiqueDataTable<Map<String, dynamic>>(
      items: items,
      itemId: (r) => (r['id'] ?? r['requestNumber'] ?? '').toString(),
      title: approvalsMode ? (sw ? 'Foleni ya Idhini' : 'Approval Queue') : (sw ? 'Maombi ya Fedha' : 'Financial Requests'),
      availablePageSizes: const [10, 20, 50],
      initialPageSize: 10,
      searchHint: sw ? 'Tafuta namba, kichwa, au mwombaji...' : 'Search ref, title, or requester...',
      searchMatcher: (r, q) =>
          (r['requestNumber'] ?? '').toString().toLowerCase().contains(q) ||
          (r['title'] ?? '').toString().toLowerCase().contains(q) ||
          (r['requesterName'] ?? '').toString().toLowerCase().contains(q) ||
          (r['plainCategory'] ?? '').toString().toLowerCase().contains(q),
      mobileCardBuilder: (context, r) {
        final status = _parseRequestStatus(r['status']);
        final amount = ((r['amountTzs'] ?? 0) as num).toDouble();
        return Card(
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: AppColors.borderLight)),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(child: Text('${r['requestNumber'] ?? ''} • ${r['title'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13))),
                    _statusChip(status),
                  ],
                ),
                const SizedBox(height: 6),
                Text('TZS ${_fmtNum(amount)} • ${r['requesterName'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                const SizedBox(height: 8),
                _buildRequestActionButtons(r, approvalsMode: approvalsMode, sw: sw),
              ],
            ),
          ),
        );
      },
      columns: [
        MagiqueTableColumn<Map<String, dynamic>>(
          id: 'ref',
          label: sw ? 'OMBI' : 'REQUEST',
          sortable: true,
          comparator: (a, b) => (a['requestNumber'] ?? '').toString().compareTo((b['requestNumber'] ?? '').toString()),
          cellBuilder: (context, r) => Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${r['requestNumber'] ?? ''} • ${r['title'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
              Text('${_typeLabel(_parseRequestType(r['requestType']))} • ${r['plainCategory'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
            ],
          ),
        ),
        MagiqueTableColumn<Map<String, dynamic>>(
          id: 'requester',
          label: sw ? 'MWOMBAJI' : 'REQUESTER',
          sortable: true,
          comparator: (a, b) => (a['requesterName'] ?? '').toString().compareTo((b['requesterName'] ?? '').toString()),
          cellBuilder: (context, r) => Text('${r['requesterName'] ?? ''} (${r['departmentName'] ?? ''})', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
        ),
        MagiqueTableColumn<Map<String, dynamic>>(
          id: 'status',
          label: sw ? 'HALI' : 'STATUS',
          sortable: true,
          comparator: (a, b) => _parseRequestStatus(a['status']).compareTo(_parseRequestStatus(b['status'])),
          cellBuilder: (context, r) => _statusChip(_parseRequestStatus(r['status'])),
        ),
        MagiqueTableColumn<Map<String, dynamic>>(
          id: 'amount',
          label: sw ? 'KIASI (TZS)' : 'AMOUNT (TZS)',
          numeric: true,
          sortable: true,
          comparator: (a, b) => ((a['amountTzs'] ?? 0) as num).compareTo((b['amountTzs'] ?? 0) as num),
          cellBuilder: (context, r) => Text('TZS ${_fmtNum(((r['amountTzs'] ?? 0) as num).toDouble())}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5)),
        ),
        MagiqueTableColumn<Map<String, dynamic>>(
          id: 'actions',
          label: sw ? 'HATUA' : 'ACTIONS',
          cellBuilder: (context, r) => _buildRequestActionButtons(r, approvalsMode: approvalsMode, sw: sw),
        ),
      ],
      ),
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
          child: SingleChildScrollView(
            child: MagiqueDataTable<Map<String, dynamic>>(
            items: lines,
            itemId: (l) => (l['invoiceNumber'] ?? '').toString(),
            title: widget.state.isSwahili ? 'Ankara Zinazodaiwa (AR Aging)' : 'AR Aging Invoices',
            availablePageSizes: const [10, 20, 50],
            initialPageSize: 10,
            searchHint: widget.state.isSwahili ? 'Tafuta ankara au mteja...' : 'Search invoice or client...',
            searchMatcher: (l, q) =>
                (l['invoiceNumber'] ?? '').toString().toLowerCase().contains(q) ||
                (l['clientName'] ?? '').toString().toLowerCase().contains(q) ||
                (l['bucket'] ?? '').toString().toLowerCase().contains(q),
            mobileCardBuilder: (context, l) => ListTile(
              title: Text('${l['invoiceNumber']} • ${l['clientName']}', style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('${l['bucket']} • ${l['daysOverdue']} days overdue'),
              trailing: Text('TZS ${_fmtNum((l['balanceDue'] as num).toDouble())}', style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
            columns: [
              MagiqueTableColumn<Map<String, dynamic>>(
                id: 'invoice',
                label: 'INVOICE #',
                sortable: true,
                comparator: (a, b) => (a['invoiceNumber'] ?? '').toString().compareTo((b['invoiceNumber'] ?? '').toString()),
                cellBuilder: (context, l) => Text((l['invoiceNumber'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
              MagiqueTableColumn<Map<String, dynamic>>(
                id: 'client',
                label: 'CLIENT',
                sortable: true,
                comparator: (a, b) => (a['clientName'] ?? '').toString().compareTo((b['clientName'] ?? '').toString()),
                cellBuilder: (context, l) => Text((l['clientName'] ?? '').toString(), maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
              MagiqueTableColumn<Map<String, dynamic>>(
                id: 'bucket',
                label: 'BUCKET',
                sortable: true,
                comparator: (a, b) => (a['bucket'] ?? '').toString().compareTo((b['bucket'] ?? '').toString()),
                cellBuilder: (context, l) => Text((l['bucket'] ?? '').toString()),
              ),
              MagiqueTableColumn<Map<String, dynamic>>(
                id: 'overdue',
                label: 'DAYS OVERDUE',
                numeric: true,
                sortable: true,
                comparator: (a, b) => ((a['daysOverdue'] ?? 0) as num).compareTo((b['daysOverdue'] ?? 0) as num),
                cellBuilder: (context, l) => Text('${l['daysOverdue'] ?? 0}d'),
              ),
              MagiqueTableColumn<Map<String, dynamic>>(
                id: 'balance',
                label: 'BALANCE DUE (TZS)',
                numeric: true,
                sortable: true,
                comparator: (a, b) => ((a['balanceDue'] ?? 0) as num).compareTo((b['balanceDue'] ?? 0) as num),
                cellBuilder: (context, l) => Text('TZS ${_fmtNum(((l['balanceDue'] ?? 0) as num).toDouble())}', style: const TextStyle(fontWeight: FontWeight.w800)),
              ),
            ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTreasuryAndApView() {
    final sw = widget.state.isSwahili;
    final accounts = (_cashFlow?['accounts'] as List?)?.whereType<Map<String, dynamic>>().toList() ?? [];
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _kpiCard('Live Cash & Bank', _cashFlow?['currentTotalCashTzs'] ?? 0, AppColors.primaryBlue),
              _kpiCard('30d Expected Inflow', _cashFlow?['expectedArInflow30DaysTzs'] ?? 0, AppColors.successGreen),
              _kpiCard('30d Expected Outflow', _cashFlow?['expectedApOutflow30DaysTzs'] ?? 0, AppColors.warningAmber),
              _kpiCard('30d Projected Net', _cashFlow?['projectedNetCash30DaysTzs'] ?? 0, Colors.indigo),
            ],
          ),
          const SizedBox(height: 18),
          const Text('Cash, Bank & Mobile Money Accounts', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          ...accounts.map((a) => ListTile(
                dense: true,
                leading: const Icon(Icons.account_balance_outlined, size: 18),
                title: Text('${a['name']} (${a['bankOrProvider'] ?? 'Internal'})', style: const TextStyle(fontWeight: FontWeight.w600)),
                trailing: Text('TZS ${_fmtNum((a['currentBalanceTzs'] as num).toDouble())}', style: const TextStyle(fontWeight: FontWeight.w800)),
              )),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: Text(
                  sw ? 'Wasambazaji Waliosajiliwa (Suppliers)' : 'Registered Suppliers (Vendors)',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ),
              ElevatedButton.icon(
                onPressed: _openAddVendorPanel,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryBlue,
                  foregroundColor: Colors.white,
                  elevation: 0,
                ),
                icon: const Icon(Icons.add_rounded, size: 17),
                label: Text(sw ? '+ Sajili Msambazaji' : '+ Register Supplier'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          MagiqueDataTable<Map<String, dynamic>>(
            items: _vendors,
            itemId: (v) => (v['id'] ?? v['vendorCode'] ?? '').toString(),
            title: sw ? 'Wasambazaji (Inatumika pia Stoo ya Baa)' : 'Approved Suppliers',
            isSwahili: sw,
            searchHint: sw ? 'Tafuta msambazaji...' : 'Search supplier...',
            searchMatcher: (v, q) =>
                (v['name'] ?? '').toString().toLowerCase().contains(q) ||
                (v['vendorCode'] ?? '').toString().toLowerCase().contains(q) ||
                (v['phone'] ?? '').toString().toLowerCase().contains(q),
            columns: [
              MagiqueTableColumn<Map<String, dynamic>>(
                id: 'code',
                label: sw ? 'NAMBA' : 'CODE',
                cellBuilder: (_, v) => Text(
                  (v['vendorCode'] ?? '—').toString(),
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
                ),
              ),
              MagiqueTableColumn<Map<String, dynamic>>(
                id: 'name',
                label: sw ? 'MSAMBAZAJI' : 'SUPPLIER',
                cellBuilder: (_, v) => Row(
                  children: [
                    Flexible(
                      child: Text(
                        (v['name'] ?? '').toString(),
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (v['isGeneralDefault'] == true) ...[
                      const SizedBox(width: 6),
                      MagiqueStatusBadge.trafficLight(
                        status: sw ? 'Chaguo la Jumla' : 'Default',
                        tone: TrafficLightTone.green,
                      ),
                    ],
                  ],
                ),
              ),
              MagiqueTableColumn<Map<String, dynamic>>(
                id: 'category',
                label: sw ? 'KUNDI' : 'CATEGORY',
                cellBuilder: (_, v) => Text((v['category'] ?? '—').toString(), style: const TextStyle(fontSize: 12.5)),
              ),
              MagiqueTableColumn<Map<String, dynamic>>(
                id: 'contact',
                label: sw ? 'SIMU / TIN' : 'PHONE / TIN',
                cellBuilder: (_, v) {
                  final phone = (v['phone'] ?? '').toString();
                  final tin = (v['tinNumber'] ?? '').toString();
                  final label = [if (phone.isNotEmpty) phone, if (tin.isNotEmpty) 'TIN: $tin'].join(' · ');
                  return Text(label.isEmpty ? '—' : label, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary));
                },
              ),
            ],
          ),
          const SizedBox(height: 18),
          const Text('Vendor Bills (Accounts Payable)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          if (_vendorBills.isEmpty)
            const Text('No vendor bills recorded yet.', style: TextStyle(color: AppColors.textMuted))
          else
            ..._vendorBills.map((b) {
              final bal = ((b['balanceDueTzs'] ?? 0) as num).toDouble();
              final status = _parseSimpleStatus(b['status']);
              return Card(
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: const BorderSide(color: AppColors.borderLight)),
                child: ListTile(
                  title: Text('${b['billNumber']} • ${b['vendorName']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('Total: ${_fmtNum((b['grandTotalTzs'] as num).toDouble())} | WHT: ${_fmtNum((b['whtTzs'] as num).toDouble())} | Due: ${_fmtNum(bal)}'),
                  trailing: status == 1
                      ? _actionBtn(sw ? 'Idhinisha' : 'Approve', Icons.verified_outlined, AppColors.primaryBlue, () => _runPinAction('/api/v1/finance/vendor-bills/${b['id']}/approve', {}))
                      : (bal > 0
                          ? _actionBtn(sw ? 'Lipa' : 'Pay', Icons.payments_outlined, AppColors.successGreen, () => _runPinAction('/api/v1/finance/vendor-bills/${b['id']}/pay', {'amountTzs': bal, 'paymentMethod': 'Bank Transfer'}))
                          : const Text('PAID', style: TextStyle(color: AppColors.successGreen, fontWeight: FontWeight.w800))),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildPayrollAndBudgetsView() {
    final sw = widget.state.isSwahili;
    final buId = _buId;
    final now = DateTime.now();
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 10,
            children: [
              ElevatedButton.icon(
                onPressed: buId == null
                    ? null
                    : () async {
                        final res = await ApiService.postFinanceAction('/api/v1/finance/payroll/runs', {
                          'businessUnitId': buId,
                          'year': now.year,
                          'month': now.month,
                        });
                        _showResult(res);
                      },
                icon: const Icon(Icons.payments_outlined, size: 18),
                label: Text('Generate ${now.year}-${now.month.toString().padLeft(2, '0')} Payroll'),
              ),
              ElevatedButton.icon(
                onPressed: buId == null
                    ? null
                    : () async {
                        final res = await ApiService.postFinanceAction('/api/v1/finance/depreciation/post-gl', {
                          'businessUnitId': buId,
                          'year': now.year,
                          'month': now.month,
                        });
                        _showResult(res);
                      },
                icon: const Icon(Icons.trending_down_rounded, size: 18),
                label: const Text('Post Monthly Asset Depreciation to GL'),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const Text('Payroll Runs (PAYE, NSSF, SDL & Advance Recovery)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          if (_payrollRuns.isEmpty)
            const Text('No payroll runs yet.', style: TextStyle(color: AppColors.textMuted))
          else
            ..._payrollRuns.map((p) {
              final status = _parseSimpleStatus(p['status']);
              return Card(
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: const BorderSide(color: AppColors.borderLight)),
                child: ListTile(
                  title: Text('${p['runNumber']} (${p['year']}-${p['month']})', style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('Gross: ${_fmtNum((p['totalGrossTzs'] as num).toDouble())} | PAYE: ${_fmtNum((p['totalPayeTzs'] as num).toDouble())} | Net: ${_fmtNum((p['totalNetPayTzs'] as num).toDouble())}'),
                  trailing: status == 1 && widget.state.currentPersona.isGroupOwner
                      ? _actionBtn(sw ? 'Idhinisha' : 'Approve', Icons.verified_outlined, AppColors.successGreen, () => _runPinAction('/api/v1/finance/payroll/runs/${p['id']}/approve', {}))
                      : Text(status == 1 ? 'DRAFT' : 'APPROVED', style: const TextStyle(fontWeight: FontWeight.w800)),
                ),
              );
            }),
          const SizedBox(height: 18),
          const Text('Budget vs. Actual Variance', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          if (_budgetVariance.isEmpty)
            const Text('No budgets configured for this year.', style: TextStyle(color: AppColors.textMuted))
          else
            ..._budgetVariance.map((b) => ListTile(
                  dense: true,
                  title: Text('${b['accountCode']} • ${b['accountName']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text('Budget: ${_fmtNum((b['budgetLimitTzs'] as num).toDouble())} | Actual: ${_fmtNum((b['actualSpendTzs'] as num).toDouble())}'),
                  trailing: Text('${b['utilizationPercent']}% used', style: const TextStyle(fontWeight: FontWeight.w800)),
                )),
        ],
      ),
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
              _kpiCard('Total Assets (BS)', _balanceSheet?['totalAssetsTzs'] ?? 0, Colors.teal),
              _kpiCard('Total Liabilities (BS)', _balanceSheet?['totalLiabilitiesTzs'] ?? 0, Colors.deepOrange),
              _kpiCard('Net VAT Payable', _vat?['netVatPayableTzs'] ?? 0, Colors.indigo),
            ],
          ),
          const SizedBox(height: 20),
          const Text('Automatic Trial Balance', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          MagiqueDataTable<Map<String, dynamic>>(
              items: tbRows,
              itemId: (r) => (r['accountCode'] ?? r['accountName'] ?? '').toString(),
              title: 'Automatic Trial Balance',
              availablePageSizes: const [10, 20, 50],
              initialPageSize: 10,
              searchHint: 'Search account code or name...',
              searchMatcher: (r, q) =>
                  (r['accountCode'] ?? '').toString().toLowerCase().contains(q) ||
                  (r['accountName'] ?? '').toString().toLowerCase().contains(q),
              mobileCardBuilder: (context, r) => ListTile(
                dense: true,
                title: Text('${r['accountCode']} • ${r['accountName']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text('Debit: ${_fmtNum((r['totalDebitTzs'] as num).toDouble())} | Credit: ${_fmtNum((r['totalCreditTzs'] as num).toDouble())}'),
                trailing: Text('Net: TZS ${_fmtNum((r['netBalanceTzs'] as num).toDouble())}', style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
              columns: [
                MagiqueTableColumn<Map<String, dynamic>>(
                  id: 'code',
                  label: 'CODE',
                  sortable: true,
                  comparator: (a, b) => (a['accountCode'] ?? '').toString().compareTo((b['accountCode'] ?? '').toString()),
                  cellBuilder: (context, r) => Text((r['accountCode'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
                MagiqueTableColumn<Map<String, dynamic>>(
                  id: 'name',
                  label: 'ACCOUNT',
                  sortable: true,
                  comparator: (a, b) => (a['accountName'] ?? '').toString().compareTo((b['accountName'] ?? '').toString()),
                  cellBuilder: (context, r) => Text((r['accountName'] ?? '').toString(), maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
                MagiqueTableColumn<Map<String, dynamic>>(
                  id: 'debit',
                  label: 'DEBIT (TZS)',
                  numeric: true,
                  sortable: true,
                  comparator: (a, b) => ((a['totalDebitTzs'] ?? 0) as num).compareTo((b['totalDebitTzs'] ?? 0) as num),
                  cellBuilder: (context, r) => Text(_fmtNum(((r['totalDebitTzs'] ?? 0) as num).toDouble())),
                ),
                MagiqueTableColumn<Map<String, dynamic>>(
                  id: 'credit',
                  label: 'CREDIT (TZS)',
                  numeric: true,
                  sortable: true,
                  comparator: (a, b) => ((a['totalCreditTzs'] ?? 0) as num).compareTo((b['totalCreditTzs'] ?? 0) as num),
                  cellBuilder: (context, r) => Text(_fmtNum(((r['totalCreditTzs'] ?? 0) as num).toDouble())),
                ),
                MagiqueTableColumn<Map<String, dynamic>>(
                  id: 'net',
                  label: 'NET BALANCE (TZS)',
                  numeric: true,
                  sortable: true,
                  comparator: (a, b) => ((a['netBalanceTzs'] ?? 0) as num).compareTo((b['netBalanceTzs'] ?? 0) as num),
                  cellBuilder: (context, r) => Text('TZS ${_fmtNum(((r['netBalanceTzs'] ?? 0) as num).toDouble())}', style: const TextStyle(fontWeight: FontWeight.w800)),
                ),
              ],
            ),
          const SizedBox(height: 20),
          const Text('Fiscal Periods & Journal Feed', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          if (_periods.isNotEmpty)
            Wrap(
              spacing: 8,
              children: _periods.map((p) {
                final isLocked = _parseSimpleStatus(p['status']) == 3;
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

  Widget _buildRequestActionButtons(Map<String, dynamic> r, {required bool approvalsMode, required bool sw}) {
    final status = _parseRequestStatus(r['status']);
    final type = _parseRequestType(r['requestType']);
    final amount = ((r['amountTzs'] ?? 0) as num).toDouble();
    final reqId = r['id'].toString();
    final isOwn = r['requesterUserId']?.toString() == ApiService.currentUserId;

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        _actionBtn(
          sw ? 'Angalia' : 'View',
          Icons.visibility_outlined,
          AppColors.primaryBlue,
          () => _openRequestDetailPanel(r),
          outlined: true,
        ),
        if (approvalsMode && status == 1 && !isOwn && _canDeptApprove()) ...[
          _actionBtn(sw ? 'Idhinisha' : 'Approve', Icons.check_circle_outline, AppColors.primaryBlue, () => _runDeptApprove(reqId, true)),
          _actionBtn(sw ? 'Kataa' : 'Reject', Icons.cancel_outlined, AppColors.dangerRed, () => _openRejectPanel(reqId, stage: 'dept')),
        ],
        if (approvalsMode && (status == 1 || status == 2) && !isOwn && widget.state.currentPersona.role == UserRole.accountantBilling) ...[
          _actionBtn(sw ? 'Hakiki GL' : 'Verify GL', Icons.fact_check_outlined, Colors.indigo, () => _runAccountantVerify(reqId, true)),
          _actionBtn(sw ? 'Kataa' : 'Reject', Icons.cancel_outlined, AppColors.dangerRed, () => _openRejectPanel(reqId, stage: 'verify')),
        ],
        if (approvalsMode && status == 3 && !isOwn && widget.state.currentPersona.isGroupOwner) ...[
          _actionBtn(sw ? 'Idhini Kuu' : 'Final', Icons.verified_outlined, AppColors.successGreen, () => _runPinAction('/api/v1/finance/requests/$reqId/final-approve', {'approve': true})),
          _actionBtn(sw ? 'Kataa' : 'Reject', Icons.cancel_outlined, AppColors.dangerRed, () => _openRejectPanel(reqId, stage: 'final')),
        ],
        if (approvalsMode && status == 4 && widget.state.currentPersona.role == UserRole.accountantBilling)
          _actionBtn(sw ? 'Lipa' : 'Disburse', Icons.payments_outlined, AppColors.successGreen, () => _runDisburse(reqId)),
        if (!approvalsMode && status == 6 && type == 2)
          _actionBtn(sw ? 'Rejesha' : 'Retire', Icons.receipt_long_outlined, AppColors.warningAmber, () => _openRetireImprestDialog(reqId, amount)),
      ],
    );
  }

  Widget _actionBtn(String label, IconData icon, Color color, VoidCallback onTap, {bool outlined = false}) {
    if (outlined) {
      return OutlinedButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 16, color: color),
        label: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: color, fontSize: 12.5, fontWeight: FontWeight.w700),
        ),
        style: OutlinedButton.styleFrom(
          backgroundColor: color.withValues(alpha: 0.07),
          side: BorderSide(color: color.withValues(alpha: 0.35), width: 1.2),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          minimumSize: const Size(0, 34),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      );
    }
    return ElevatedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 16, color: Colors.white),
      label: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        minimumSize: const Size(0, 34),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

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

  Future<void> _openRejectPanel(String reqId, {required String stage}) async {
    final sw = widget.state.isSwahili;
    final reasonCtrl = TextEditingController();
    final pinCtrl = TextEditingController();
    String? errorMsg;
    bool submitting = false;

    await MagiqueFormPanel.show<void>(
      context: context,
      width: 440,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setPanel) => Material(
          color: Colors.white,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.cancel_outlined, color: AppColors.dangerRed),
                      const SizedBox(width: 8),
                      Expanded(child: Text(sw ? 'Kataa Ombi la Fedha' : 'Reject Financial Request', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
                      IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close)),
                    ],
                  ),
                  const Divider(height: 20),
                  if (errorMsg != null) ...[
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(color: AppColors.dangerRed.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
                      child: Text(errorMsg!, style: const TextStyle(color: AppColors.dangerRed, fontSize: 12.5)),
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextField(
                    controller: reasonCtrl,
                    maxLines: 3,
                    decoration: InputDecoration(
                      labelText: sw ? 'Sababu ya Kukataliwa *' : 'Rejection Reason *',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  if (stage == 'final' || stage == 'dept' || stage == 'verify') ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: pinCtrl,
                      obscureText: true,
                      maxLength: 4,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: sw ? 'PIN ya Uthibitisho (Tarakimu 4)' : 'Step-Up PIN (4 digits)',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ],
                  const Spacer(),
                  ElevatedButton.icon(
                    onPressed: submitting
                        ? null
                        : () async {
                            final reason = reasonCtrl.text.trim();
                            if (reason.isEmpty) {
                              setPanel(() => errorMsg = sw ? 'Weka sababu ya kukataa.' : 'Please enter a rejection reason.');
                              return;
                            }
                            final pin = pinCtrl.text.trim();
                            if (pin.length != 4) {
                              setPanel(() => errorMsg = sw ? 'Weka PIN ya tarakimu 4.' : 'Enter your 4-digit PIN.');
                              return;
                            }
                            setPanel(() => submitting = true);
                            final path = stage == 'dept'
                                ? '/api/v1/finance/requests/$reqId/dept-approve'
                                : (stage == 'verify'
                                    ? '/api/v1/finance/requests/$reqId/verify'
                                    : '/api/v1/finance/requests/$reqId/final-approve');
                            final res = await ApiService.postFinanceAction(path, {
                              'approve': false,
                              'rejectionReason': reason,
                              'pin': pin,
                            });
                            if (!ctx.mounted) return;
                            setPanel(() => submitting = false);
                            if (res['success'] == true) {
                              Navigator.pop(ctx);
                              _showResult(res);
                            } else {
                              setPanel(() => errorMsg = res['error']?.toString() ?? 'Failed');
                            }
                          },
                    icon: const Icon(Icons.cancel_outlined, size: 18),
                    label: Text(sw ? 'Thibitisha Kukataa' : 'Confirm Rejection'),
                    style: ElevatedButton.styleFrom(backgroundColor: AppColors.dangerRed, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    reasonCtrl.dispose();
    pinCtrl.dispose();
  }

  Future<void> _openRequestDetailPanel(Map<String, dynamic> r) async {
    final status = _parseRequestStatus(r['status']);
    final type = _parseRequestType(r['requestType']);
    final amount = ((r['amountTzs'] ?? 0) as num).toDouble();
    final sw = widget.state.isSwahili;
    final reqId = r['id'].toString();
    final isOwn = r['requesterUserId']?.toString() == ApiService.currentUserId;

    await MagiqueFormPanel.show<void>(
      context: context,
      width: 520,
      builder: (ctx) => Material(
        color: Colors.white,
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Panel Header
              Container(
                padding: const EdgeInsets.fromLTRB(20, 16, 12, 16),
                decoration: const BoxDecoration(
                  color: Color(0xFFF8FAFC),
                  border: Border(bottom: BorderSide(color: AppColors.borderLight)),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.primaryBlue.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.account_balance_wallet_outlined, color: AppColors.primaryBlue, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${r['requestNumber'] ?? ''}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.primaryBlue)),
                          Text('${r['title'] ?? ''}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
                        ],
                      ),
                    ),
                    _statusChip(status),
                    const SizedBox(width: 6),
                    IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close)),
                  ],
                ),
              ),
              // Scrollable Body
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Amount Highlight Card
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [AppColors.primaryBlue.withValues(alpha: 0.08), const Color(0xFFF8FAFC)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.primaryBlue.withValues(alpha: 0.2)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(sw ? 'KIASI KILICHOOMBWA' : 'REQUESTED AMOUNT', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
                                const SizedBox(height: 4),
                                Text('TZS ${_fmtNum(amount)}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: AppColors.primaryBlue)),
                              ],
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(_typeLabel(type), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                                Text('${r['plainCategory'] ?? ''}', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Visual Workflow Stepper (Shows exactly where request has reached)
                      Text(
                        sw ? 'Hatua za Idhini (Workflow)' : 'Approval Workflow Progress',
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                      ),
                      const SizedBox(height: 12),
                      _buildWorkflowStepper(r, status, type, sw),

                      const SizedBox(height: 20),
                      const Divider(),
                      const SizedBox(height: 12),
                      Text(
                        sw ? 'Taarifa za Ombi' : 'Request Details',
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                      ),
                      const SizedBox(height: 8),
                      _detailRow(sw ? 'Mwombaji' : 'Requester', '${r['requesterName'] ?? ''} (${r['departmentName'] ?? ''})'),
                      _detailRow(sw ? 'Mlipwaji' : 'Payee', (r['payeeName'] ?? '-').toString()),
                      _detailRow(sw ? 'Aina' : 'Type', _typeLabel(type)),
                      _detailRow(sw ? 'Kipengele' : 'Category', (r['plainCategory'] ?? '').toString()),
                      if ((r['description'] ?? '').toString().isNotEmpty)
                        _detailRow(sw ? 'Maelezo' : 'Notes', r['description'].toString()),
                      if ((r['paymentMethod'] ?? '').toString().isNotEmpty)
                        _detailRow(sw ? 'Malipo' : 'Payment', '${r['paymentMethod']} • ${r['paymentReference'] ?? ''}'),
                      if ((r['rejectionReason'] ?? '').toString().isNotEmpty)
                        Container(
                          margin: const EdgeInsets.only(top: 10),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.dangerRed.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.dangerRed.withValues(alpha: 0.3)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.error_outline, color: AppColors.dangerRed, size: 18),
                              const SizedBox(width: 8),
                              Expanded(child: Text('${sw ? "Sababu ya Kukataliwa" : "Rejected"}: ${r['rejectionReason']}', style: const TextStyle(color: AppColors.dangerRed, fontWeight: FontWeight.w600, fontSize: 12.5))),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              // Panel Footer Actions
              Container(
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(
                  color: Color(0xFFF8FAFC),
                  border: Border(top: BorderSide(color: AppColors.borderLight)),
                ),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.end,
                  children: [
                    if (status == 1 && !isOwn && _canDeptApprove()) ...[
                      _actionBtn(sw ? 'Idhinisha' : 'Dept Approve', Icons.check_circle_outline, AppColors.primaryBlue, () {
                        Navigator.pop(ctx);
                        _runDeptApprove(reqId, true);
                      }),
                      _actionBtn(sw ? 'Kataa' : 'Reject', Icons.cancel_outlined, AppColors.dangerRed, () {
                        Navigator.pop(ctx);
                        _openRejectPanel(reqId, stage: 'dept');
                      }),
                    ],
                    if ((status == 1 || status == 2) && !isOwn && widget.state.currentPersona.role == UserRole.accountantBilling) ...[
                      _actionBtn(sw ? 'Hakiki GL' : 'Verify GL', Icons.fact_check_outlined, Colors.indigo, () {
                        Navigator.pop(ctx);
                        _runAccountantVerify(reqId, true);
                      }),
                      _actionBtn(sw ? 'Kataa' : 'Reject', Icons.cancel_outlined, AppColors.dangerRed, () {
                        Navigator.pop(ctx);
                        _openRejectPanel(reqId, stage: 'verify');
                      }),
                    ],
                    if (status == 3 && !isOwn && widget.state.currentPersona.isGroupOwner) ...[
                      _actionBtn(sw ? 'Idhini Kuu (PIN)' : 'Final Approve (PIN)', Icons.verified_outlined, AppColors.successGreen, () {
                        Navigator.pop(ctx);
                        _runPinAction('/api/v1/finance/requests/$reqId/final-approve', {'approve': true});
                      }),
                      _actionBtn(sw ? 'Kataa' : 'Reject', Icons.cancel_outlined, AppColors.dangerRed, () {
                        Navigator.pop(ctx);
                        _openRejectPanel(reqId, stage: 'final');
                      }),
                    ],
                    if (status == 4 && widget.state.currentPersona.role == UserRole.accountantBilling)
                      _actionBtn(sw ? 'Lipa (PIN)' : 'Disburse (PIN)', Icons.payments_outlined, AppColors.successGreen, () {
                        Navigator.pop(ctx);
                        _runDisburse(reqId);
                      }),
                    if (status == 6 && type == 2)
                      _actionBtn(sw ? 'Rejesha Masurufu' : 'Retire Imprest', Icons.receipt_long_outlined, AppColors.warningAmber, () {
                        Navigator.pop(ctx);
                        _openRetireImprestDialog(reqId, amount);
                      }),
                    OutlinedButton(onPressed: () => Navigator.pop(ctx), child: Text(sw ? 'Funga' : 'Close')),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWorkflowStepper(Map<String, dynamic> r, int status, int type, bool sw) {
    final requiresMd = r['requiresFinalApproval'] == true;
    final isRejected = status == 8;
    final isCancelled = status == 9;

    final steps = <({String title, String subtitle, bool done, bool active, bool failed})>[
      (
        title: sw ? '1. Ombi Limewasilishwa' : '1. Submitted',
        subtitle: '${r['requesterName'] ?? ''} (${r['departmentName'] ?? ''})',
        done: status > 1 && !isCancelled,
        active: status == 1,
        failed: false,
      ),
      (
        title: sw ? '2. Mkuu wa Idara' : '2. Department Head',
        subtitle: status >= 2 && !isRejected ? (sw ? 'Imeidhinishwa na idara' : 'Department approved') : (sw ? 'Inasubiri idhini ya idara' : 'Awaiting department head'),
        done: status >= 2 && !isRejected && !isCancelled,
        active: status == 1 && !isRejected,
        failed: isRejected && status == 1,
      ),
      (
        title: sw ? '3. Mhasibu (Uhakiki wa GL)' : '3. Accountant (GL Verify)',
        subtitle: status >= 3 && !isRejected ? (sw ? 'Imehakikiwa na mhasibu' : 'Verified & coded to GL') : (sw ? 'Inasubiri uhakiki wa mhasibu' : 'Awaiting accountant verification'),
        done: status >= 3 && !isRejected && !isCancelled,
        active: status == 2,
        failed: false,
      ),
      if (requiresMd)
        (
          title: sw ? '4. Mkurugenzi Mkuu (PIN)' : '4. Managing Director (PIN)',
          subtitle: status >= 4 && !isRejected ? (sw ? 'Idhini kuu imetolewa' : 'Final approval granted') : (sw ? 'Kiasi kikubwa kinahitaji PIN ya MD' : 'High-value requires MD PIN'),
          done: status >= 4 && !isRejected && !isCancelled,
          active: status == 3,
          failed: false,
        ),
      (
        title: sw ? '${requiresMd ? 5 : 4}. Malipo (Disbursement)' : '${requiresMd ? 5 : 4}. Disbursement',
        subtitle: status >= 5 && status <= 7 ? '${r['paymentMethod'] ?? 'Paid'} ${r['paymentReference'] ?? ''}'.trim() : (sw ? 'Inasubiri kulipwa na mhasibu' : 'Awaiting payout by accountant'),
        done: status >= 5 && status <= 7,
        active: status == 4,
        failed: false,
      ),
      if (type == 2)
        (
          title: sw ? '${requiresMd ? 6 : 5}. Marejesho ya Masurufu' : '${requiresMd ? 6 : 5}. Imprest Retirement',
          subtitle: status == 7 ? (sw ? 'Risiti zimefungwa' : 'Retired with receipts') : (sw ? 'Inasubiri risiti za matumizi' : 'Awaiting receipt retirement'),
          done: status == 7,
          active: status == 6,
          failed: false,
        ),
    ];

    return Column(
      children: List.generate(steps.length, (i) {
        final s = steps[i];
        final isLast = i == steps.length - 1;
        final Color dotColor = s.failed || isRejected && s.active
            ? AppColors.dangerRed
            : (s.done ? AppColors.successGreen : (s.active ? AppColors.primaryBlue : AppColors.textMuted.withValues(alpha: 0.4)));
        final IconData icon = s.done ? Icons.check_rounded : (s.active ? Icons.hourglass_top_rounded : Icons.circle_outlined);

        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 28,
                child: Column(
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: s.done || s.active ? dotColor.withValues(alpha: 0.15) : Colors.transparent,
                        shape: BoxShape.circle,
                        border: Border.all(color: dotColor, width: 1.8),
                      ),
                      child: Icon(icon, size: 14, color: dotColor),
                    ),
                    if (!isLast)
                      Expanded(
                        child: Container(
                          width: 2,
                          margin: const EdgeInsets.symmetric(vertical: 2),
                          color: s.done ? AppColors.successGreen.withValues(alpha: 0.5) : AppColors.borderLight,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(bottom: isLast ? 0 : 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.title,
                        style: TextStyle(
                          fontWeight: s.active || s.done ? FontWeight.w800 : FontWeight.w600,
                          fontSize: 13,
                          color: s.active ? AppColors.primaryBlue : (s.done ? AppColors.textPrimary : AppColors.textSecondary),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(s.subtitle, style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      }),
    );
  }

  Widget _detailRow(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 120, child: Text(label, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12.5, fontWeight: FontWeight.w600))),
            Expanded(child: Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700))),
          ],
        ),
      );

  Future<void> _runDeptApprove(String id, bool approve) async {
    await _runPinAction('/api/v1/finance/requests/$id/dept-approve', {'approve': approve});
  }

  Future<void> _runAccountantVerify(String id, bool approve) async {
    await _runPinAction('/api/v1/finance/requests/$id/verify', {'approve': approve});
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
    final sw = widget.state.isSwahili;
    final ctrl = TextEditingController();
    String? result;
    await MagiqueFormPanel.show<void>(
      context: context,
      width: 400,
      builder: (ctx) => Material(
        color: Colors.white,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(Icons.lock_outline, color: AppColors.primaryBlue),
                    const SizedBox(width: 8),
                    Expanded(child: Text(sw ? 'Uthibitisho wa PIN' : 'Step-Up PIN Verification', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
                    IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close)),
                  ],
                ),
                const Divider(height: 20),
                TextField(
                  controller: ctrl,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  maxLength: 4,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: sw ? 'Weka PIN ya tarakimu 4' : 'Enter 4-digit PIN',
                    border: const OutlineInputBorder(),
                  ),
                ),
                const Spacer(),
                ElevatedButton.icon(
                  onPressed: () {
                    result = ctrl.text.trim();
                    Navigator.pop(ctx);
                  },
                  icon: const Icon(Icons.verified_user_outlined, size: 18),
                  label: Text(sw ? 'Thibitisha' : 'Confirm'),
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryBlue, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    ctrl.dispose();
    return result;
  }

  Future<void> _openAddVendorPanel() async {
    final sw = widget.state.isSwahili;
    int step = 0;
    String category = 'BeverageSupplier';
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final contactCtrl = TextEditingController();
    final tinCtrl = TextEditingController();
    String? errorMsg;
    bool submitting = false;

    await MagiqueFormPanel.show<void>(
      context: context,
      width: 500,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => MagiqueStepFormScaffold(
          title: sw ? 'Sajili Msambazaji Mpya' : 'Register New Supplier',
          subtitle: sw ? 'Atapatikana kwenye Fedha na Stoo ya Baa' : 'Available across Finance & Bar Stock Receiving',
          icon: Icons.local_shipping_outlined,
          steps: sw
              ? const ['Jina & Kundi', 'Mawasiliano & TIN', 'Tayari']
              : const ['Name & Category', 'Contact & TIN', 'Done'],
          currentStep: step,
          errorMessage: errorMsg,
          isSubmitting: submitting,
          submitLabel: sw ? 'Hifadhi Msambazaji' : 'Save Supplier',
          onClose: () => Navigator.pop(ctx),
          onBack: () => setDlg(() {
            errorMsg = null;
            step = (step - 1).clamp(0, 2);
          }),
          onStepTap: (i) => setDlg(() => step = i),
          onNext: () {
            if (nameCtrl.text.trim().isEmpty) {
              setDlg(() => errorMsg = sw ? 'Weka jina la msambazaji.' : 'Enter supplier name.');
              return;
            }
            setDlg(() {
              errorMsg = null;
              step = 1;
            });
          },
          onSubmit: () async {
            setDlg(() {
              submitting = true;
              errorMsg = null;
            });
            final res = await ApiService.createFinanceVendor(
              name: nameCtrl.text.trim(),
              category: category,
              phone: phoneCtrl.text.trim(),
              contactPerson: contactCtrl.text.trim(),
              tinNumber: tinCtrl.text.trim(),
              businessUnitId: _buId,
            );
            setDlg(() => submitting = false);
            if (res['success'] == true) {
              await _loadData();
              setDlg(() => step = 2);
            } else {
              setDlg(() => errorMsg = res['error']?.toString() ?? (sw ? 'Imeshindwa kuhifadhi.' : 'Failed to save.'));
            }
          },
          child: step == 0
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: nameCtrl,
                      autofocus: true,
                      decoration: InputDecoration(
                        labelText: sw ? 'Jina la Msambazaji *' : 'Supplier Name *',
                        hintText: 'mf. Tanzania Breweries Ltd (TBL)',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      initialValue: category,
                      decoration: InputDecoration(
                        labelText: sw ? 'Kundi la Msambazaji' : 'Category',
                        border: const OutlineInputBorder(),
                      ),
                      items: [
                        DropdownMenuItem(value: 'BeverageSupplier', child: Text(sw ? 'Vinywaji & Chakula (Baa/Jiko)' : 'Beverage & Food Supplier')),
                        DropdownMenuItem(value: 'EquipmentVendor', child: Text(sw ? 'Vifaa & Mitambo' : 'Equipment Vendor')),
                        DropdownMenuItem(value: 'RepairWorkshop', child: Text(sw ? 'Karakana / Matengenezo' : 'Repair Workshop')),
                        DropdownMenuItem(value: 'Logistics', child: Text(sw ? 'Usafirishaji' : 'Logistics')),
                        DropdownMenuItem(value: 'GeneralServices', child: Text(sw ? 'Huduma za Jumla' : 'General Services')),
                      ],
                      onChanged: (v) => setDlg(() => category = v ?? 'BeverageSupplier'),
                    ),
                  ],
                )
              : step == 1
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: phoneCtrl,
                          keyboardType: TextInputType.phone,
                          decoration: InputDecoration(
                            labelText: sw ? 'Namba ya Simu (Hiari)' : 'Phone (Optional)',
                            border: const OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: contactCtrl,
                          decoration: InputDecoration(
                            labelText: sw ? 'Mtu wa Mawasiliano (Hiari)' : 'Contact Person (Optional)',
                            border: const OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: tinCtrl,
                          decoration: const InputDecoration(
                            labelText: 'TIN (Hiari)',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ],
                    )
                  : MagiqueStepDoneView(
                      title: sw ? 'Msambazaji Amesajiliwa!' : 'Supplier Registered!',
                      summaryItems: [
                        MapEntry(sw ? 'Msambazaji' : 'Supplier', nameCtrl.text.trim()),
                        MapEntry(sw ? 'Kundi' : 'Category', category),
                        if (phoneCtrl.text.trim().isNotEmpty) MapEntry(sw ? 'Simu' : 'Phone', phoneCtrl.text.trim()),
                      ],
                    ),
        ),
      ),
    );
    nameCtrl.dispose();
    phoneCtrl.dispose();
    contactCtrl.dispose();
    tinCtrl.dispose();
  }

  Future<void> _openNewRequestDialog() async {
    final buId = _buId;
    if (buId == null) return;
    final sw = widget.state.isSwahili;
    int step = 0;
    int reqType = 1;
    String category = 'Fuel & Transport';
    final titleCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    final payeeCtrl = TextEditingController();
    String? errorMsg;
    bool submitting = false;

    await MagiqueFormPanel.show<void>(
      context: context,
      width: 540,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => MagiqueStepFormScaffold(
          title: sw ? 'Ombi Jipya la Fedha / Vocha' : 'Submit Financial Request',
          subtitle: sw ? 'Jaza hatua kwa hatua kwa idhini ya fedha' : 'Step-by-step voucher & expense submission',
          icon: Icons.account_balance_wallet_outlined,
          steps: sw
              ? const ['Mahitaji', 'Taarifa za Mlipwaji', 'Tayari']
              : const ['Request items', 'Payee Information', 'Done'],
          currentStep: step,
          errorMessage: errorMsg,
          isSubmitting: submitting,
          submitLabel: sw ? 'Wasilisha Ombi' : 'Submit Request',
          onClose: () => Navigator.pop(ctx),
          onBack: () => setDlg(() {
            errorMsg = null;
            step = (step - 1).clamp(0, 2);
          }),
          onStepTap: (i) => setDlg(() {
            errorMsg = null;
            step = i;
          }),
          onNext: () {
            final amt = double.tryParse(amountCtrl.text.trim()) ?? 0;
            if (titleCtrl.text.trim().isEmpty || amt <= 0) {
              setDlg(() => errorMsg = sw
                  ? 'Weka maelezo ya hitaji na kiasi sahihi (TZS).'
                  : 'Enter request description and valid amount (TZS).');
              return;
            }
            setDlg(() {
              errorMsg = null;
              step = 1;
            });
          },
          onSubmit: () async {
            final amt = double.tryParse(amountCtrl.text.trim()) ?? 0;
            setDlg(() {
              submitting = true;
              errorMsg = null;
            });
            final res = await ApiService.submitFinanceRequest(
              businessUnitId: buId,
              requestType: reqType,
              title: titleCtrl.text.trim(),
              plainCategory: category,
              amountTzs: amt,
              payeeName: payeeCtrl.text.trim().isEmpty ? null : payeeCtrl.text.trim(),
            );
            setDlg(() => submitting = false);
            if (res['success'] == true) {
              _showResult(res);
              setDlg(() => step = 2);
            } else {
              setDlg(() => errorMsg = res['error']?.toString() ?? (sw ? 'Imeshindwa kuwasilisha.' : 'Submission failed.'));
            }
          },
          child: step == 0
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DropdownButtonFormField<int>(
                      initialValue: reqType,
                      decoration: InputDecoration(
                        labelText: sw ? 'Aina ya Ombi' : 'Request Type',
                        border: const OutlineInputBorder(),
                      ),
                      items: [
                        DropdownMenuItem(value: 1, child: Text(sw ? 'Ombi la Malipo / Vocha' : 'Payment Request / Voucher')),
                        DropdownMenuItem(value: 2, child: Text(sw ? 'Masurufu (Cash Advance / Imprest)' : 'Cash Advance / Imprest')),
                        DropdownMenuItem(value: 3, child: Text(sw ? 'Marejesho ya Gharama' : 'Expense Reimbursement')),
                        DropdownMenuItem(value: 4, child: Text(sw ? 'Ombi la Manunuzi' : 'Purchase Requisition')),
                        DropdownMenuItem(value: 5, child: Text(sw ? 'Mkopo wa Mshahara' : 'Salary Advance')),
                      ],
                      onChanged: (v) => setDlg(() => reqType = v ?? 1),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: category,
                      decoration: InputDecoration(
                        labelText: sw ? 'Kundi la Matumizi (GL Kiotomatiki)' : 'Category (Auto-mapped to GL)',
                        border: const OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'Fuel & Transport', child: Text('Fuel & Transport')),
                        DropdownMenuItem(value: 'Repairs & Maintenance', child: Text('Repairs & Maintenance')),
                        DropdownMenuItem(value: 'Office & General Supplies', child: Text('Office & General Supplies')),
                        DropdownMenuItem(value: 'Utilities & Rent', child: Text('Utilities & Rent')),
                        DropdownMenuItem(value: 'Staff Welfare & Payroll', child: Text('Staff Welfare')),
                      ],
                      onChanged: (v) => setDlg(() => category = v ?? 'Fuel & Transport'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: titleCtrl,
                      decoration: InputDecoration(
                        labelText: sw ? 'Maelezo ya Hitaji *' : 'What is it for? *',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: amountCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: sw ? 'Kiasi (TZS) *' : 'Amount (TZS) *',
                        prefixText: 'TZS ',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ],
                )
              : step == 1
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: payeeCtrl,
                          decoration: InputDecoration(
                            labelText: sw ? 'Jina la Mlipwaji / Msambazaji (Hiari)' : 'Payee / Supplier (optional)',
                            border: const OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.borderLight),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(sw ? 'Muhtasari wa Ombi' : 'Request Summary', style: const TextStyle(fontWeight: FontWeight.w800)),
                              const SizedBox(height: 8),
                              Text('${sw ? "Hitaji" : "Item"}: ${titleCtrl.text.trim()}'),
                              Text('${sw ? "Kundi" : "Category"}: $category'),
                              Text(
                                '${sw ? "Kiasi" : "Amount"}: TZS ${_fmtNum(double.tryParse(amountCtrl.text.trim()) ?? 0)}',
                                style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.primaryBlue),
                              ),
                            ],
                          ),
                        ),
                      ],
                    )
                  : MagiqueStepDoneView(
                      title: sw ? 'Ombi Limewasilishwa!' : 'Financial Request Submitted!',
                      subtitle: sw ? 'Linasubiri idhini ya uongozi/uhasibu.' : 'Queued for financial approval.',
                      summaryItems: [
                        MapEntry(sw ? 'Hitaji' : 'Request', titleCtrl.text.trim()),
                        MapEntry(sw ? 'Kiasi' : 'Amount', 'TZS ${_fmtNum(double.tryParse(amountCtrl.text.trim()) ?? 0)}'),
                        if (payeeCtrl.text.trim().isNotEmpty)
                          MapEntry(sw ? 'Mlipwaji' : 'Payee', payeeCtrl.text.trim()),
                      ],
                    ),
        ),
      ),
    );
    titleCtrl.dispose();
    amountCtrl.dispose();
    payeeCtrl.dispose();
  }

  Future<void> _openRetireImprestDialog(String reqId, double totalIssued) async {
    final sw = widget.state.isSwahili;
    int step = 0;
    final descCtrl = TextEditingController();
    final recCtrl = TextEditingController();
    final spentCtrl = TextEditingController(text: totalIssued.toStringAsFixed(0));
    final cashCtrl = TextEditingController(text: '0');
    String? errorMsg;
    bool submitting = false;

    await MagiqueFormPanel.show<void>(
      context: context,
      width: 520,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => MagiqueStepFormScaffold(
          title: sw ? 'Funga / Rejesha Masurufu' : 'Retire Cash Advance / Imprest',
          subtitle: '${sw ? "Kiasi Kilichotolewa" : "Issued Advance"}: TZS ${_fmtNum(totalIssued)}',
          icon: Icons.receipt_long_outlined,
          steps: sw ? const ['Risiti & Matumizi', 'Chenji & Thibitisha', 'Tayari'] : const ['Receipts', 'Cash Return', 'Done'],
          currentStep: step,
          errorMessage: errorMsg,
          isSubmitting: submitting,
          submitLabel: sw ? 'Funga Masurufu' : 'Retire Imprest',
          onClose: () => Navigator.pop(ctx),
          onBack: () => setDlg(() {
            errorMsg = null;
            step = (step - 1).clamp(0, 2);
          }),
          onStepTap: (i) => setDlg(() => step = i),
          onNext: () => setDlg(() {
            errorMsg = null;
            step = 1;
          }),
          onSubmit: () async {
            final spent = double.tryParse(spentCtrl.text.trim()) ?? 0;
            final returned = double.tryParse(cashCtrl.text.trim()) ?? 0;
            setDlg(() {
              submitting = true;
              errorMsg = null;
            });
            final res = await ApiService.postFinanceAction('/api/v1/finance/requests/$reqId/retire', {
              'lines': [
                {
                  'description': descCtrl.text.trim().isEmpty ? 'Operational Receipt' : descCtrl.text.trim(),
                  'receiptNumber': recCtrl.text.trim(),
                  'amountTzs': spent
                }
              ],
              'returnedCashTzs': returned,
            });
            setDlg(() => submitting = false);
            if (res['success'] == true) {
              _showResult(res);
              setDlg(() => step = 2);
            } else {
              setDlg(() => errorMsg = res['error']?.toString() ?? (sw ? 'Imeshindwa kufunga masurufu.' : 'Retirement failed.'));
            }
          },
          child: step == 0
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: descCtrl,
                      decoration: InputDecoration(labelText: sw ? 'Maelezo ya Risiti' : 'Receipt Description', border: const OutlineInputBorder()),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: recCtrl,
                      decoration: InputDecoration(labelText: sw ? 'Namba ya Risiti' : 'Receipt #', border: const OutlineInputBorder()),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: spentCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(labelText: sw ? 'Kiasi cha Risiti (TZS)' : 'Receipt Amount (TZS)', prefixText: 'TZS ', border: const OutlineInputBorder()),
                    ),
                  ],
                )
              : step == 1
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: cashCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: sw ? 'Chenji Iliyorudishwa (TZS)' : 'Unspent Cash Returned (TZS)',
                            prefixText: 'TZS ',
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ],
                    )
                  : MagiqueStepDoneView(
                      title: sw ? 'Masurufu Yamefungwa!' : 'Imprest Retired!',
                      summaryItems: [
                        MapEntry(sw ? 'Risiti' : 'Spent', 'TZS ${_fmtNum(double.tryParse(spentCtrl.text.trim()) ?? 0)}'),
                        MapEntry(sw ? 'Chenji' : 'Returned', 'TZS ${_fmtNum(double.tryParse(cashCtrl.text.trim()) ?? 0)}'),
                      ],
                    ),
        ),
      ),
    );
    descCtrl.dispose();
    recCtrl.dispose();
    spentCtrl.dispose();
    cashCtrl.dispose();
  }
}
