import 'package:magique_hardware/services/bar_bill.dart';

/// Pure report dataset builder for the 7 Manager Reports.
/// Shared across on-screen paginated tables, PDF, Excel (.xlsx), Print 80 mm, and Print A4.
class ManagerReportDataset {
  final String key;
  final String title;
  final String subtitle;
  final String note;
  final List<String> headers;
  final List<List<String>> rows;
  final Set<int> numericCols;
  final bool highlightLastRow;

  const ManagerReportDataset({
    required this.key,
    required this.title,
    required this.subtitle,
    required this.note,
    required this.headers,
    required this.rows,
    this.numericCols = const {},
    this.highlightLastRow = false,
  });
}

class ManagerReports {
  static const List<String> keys = [
    'executive_summary',
    'sales_bills',
    'cashier_reconciliation',
    'inventory_valuation',
    'staff_shifts',
    'staff_debts',
    'audit_trail',
  ];

  static String label(String key, bool sw) {
    switch (key) {
      case 'executive_summary':
        return sw ? '1. Muhtasari wa uendeshaji' : '1. Executive operations summary';
      case 'sales_bills':
        return sw ? '2. Ripoti ya mauzo na bili' : '2. Sales & bills report';
      case 'cashier_reconciliation':
        return sw ? '3. Ulinganisho wa keshia na akaunti' : '3. Cashier & accounts reconciliation';
      case 'inventory_valuation':
        return sw ? '4. Stoo na thamani ya bidhaa' : '4. Inventory & stock valuation';
      case 'staff_shifts':
        return sw ? '5. Utendaji wa wafanyakazi na zamu' : '5. Staff performance & shifts';
      case 'staff_debts':
        return sw ? '6. Daftari la madeni ya wafanyakazi' : '6. Staff debts ledger';
      case 'audit_trail':
        return sw ? '7. Kumbukumbu kamili ya ukaguzi' : '7. Full manager audit trail';
      default:
        return key;
    }
  }

  static bool usesWaiterFilter(String key) => const {
        'sales_bills',
        'cashier_reconciliation',
        'staff_shifts',
        'staff_debts',
      }.contains(key);

  static bool usesLocationFilter(String key) => key == 'inventory_valuation';

  static bool usesSourceFilter(String key) => key == 'audit_trail';

  static List<Map<String, dynamic>> _list(dynamic v) => v is List
      ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
      : [];

  static Map<String, dynamic> _map(dynamic v) =>
      v is Map ? Map<String, dynamic>.from(v) : {};

  static double _num(dynamic v) =>
      v is num ? v.toDouble() : double.tryParse('$v') ?? 0.0;

  static int _int(dynamic v) =>
      v is int ? v : (v is num ? v.round() : int.tryParse('$v') ?? 0);

  static String _money(dynamic v) => BarBill.money(_num(v));

  static String _fmtDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static String _fmtTime(dynamic raw) {
    final dt = DateTime.tryParse('${raw ?? ''}')?.toLocal();
    if (dt == null) return '${raw ?? ''}';
    return '${_fmtDate(dt)} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  static bool _inRange(dynamic raw, DateTime from, DateTime to) {
    final dt = DateTime.tryParse('${raw ?? ''}')?.toLocal();
    if (dt == null) return true;
    final start = DateTime(from.year, from.month, from.day);
    final end = DateTime(to.year, to.month, to.day).add(const Duration(days: 1));
    return !dt.isBefore(start) && dt.isBefore(end);
  }

  static ManagerReportDataset build({
    required Map<String, dynamic> data,
    required String reportKey,
    required bool detailed,
    required DateTime from,
    required DateTime to,
    required bool sw,
    String? waiterId,
    String? locationId,
    String? sourceFilter,
  }) {
    String t(String s, String e) => sw ? s : e;

    final venueName = '${data['venueName'] ?? 'Magique Lounge'}';
    final overview = _map(data['overview']);
    final approvals = _list(data['approvals']);
    final bills = _list(data['bills']);
    final cashier = _map(data['cashierSummary']);
    final store = _map(data['storeSummary']);
    final staffRoster = _list(data['staffRoster']);
    final staffDebts = _list(data['staffDebts']);
    final audit = _list(data['audit']);

    final rangeStr = '${_fmtDate(from)} → ${_fmtDate(to)}';
    final viewStr = detailed ? t('Maelezo kamili', 'Detailed') : t('Muhtasari', 'Summary');
    final title = '${label(reportKey, sw)} · $viewStr';
    final subtitle = '$venueName · $rangeStr';

    switch (reportKey) {
      // 1. Executive operations summary
      case 'executive_summary':
        final receipts = _list(cashier['receipts']).where((r) => _inRange(r['createdAt'], from, to)).toList();
        final waiterFunds = receipts
            .where((r) => r['kind'] == 'WaiterPayment')
            .fold<double>(0, (s, r) => s + _num(r['amount']));
        final debtFunds = receipts
            .where((r) => r['kind'] == 'DebtPayment')
            .fold<double>(0, (s, r) => s + _num(r['amount']));
        final paidExpenses = receipts
            .where((r) => r['kind'] == 'Expense')
            .fold<double>(0, (s, r) => s + _num(r['amount']));
        final netFunds = waiterFunds + debtFunds - paidExpenses;

        final datedBills = bills
            .where((b) => b['status'] != 'Voided' && _inRange(b['createdAt'], from, to))
            .toList();
        final salesTotal = datedBills.fold<double>(0, (s, b) => s + _num(b['netTotal']));

        final pendingWaiter = approvals.where((a) => a['source'] == 'Waiter' && a['status'] == 'Pending').length;
        final pendingCashier = approvals.where((a) => a['source'] == 'Cashier' && a['status'] == 'Pending').length;
        final pendingStore = approvals.where((a) => a['source'] == 'Storekeeper' && a['status'] == 'Pending').length;

        final note = t(
          'Bili zilizosainiwa si fedha zilizopokelewa. Malipo ya madeni ya zamani si mauzo mapya. Matumizi yaliyolipwa pekee ndiyo hupunguza fedha halisi.',
          'Signed bills are not funds received. Old debt payments are not new sales. Only actually paid expenses reduce net funds.',
        );

        if (!detailed) {
          return ManagerReportDataset(
            key: reportKey,
            title: title,
            subtitle: subtitle,
            note: note,
            headers: [t('Kipengele', 'Metric'), t('Thamani / idadi', 'Value / count')],
            rows: [
              [t('Jumla ya mauzo (bili halali)', 'Total sales (valid bills)'), _money(salesTotal)],
              [t('Fedha kutoka kwa wahudumu', 'Waiter funds received'), _money(waiterFunds)],
              [t('Malipo ya madeni (tofauti)', 'Old debt payments received separately'), _money(debtFunds)],
              [t('Matumizi yaliyolipwa', 'Expenses actually paid'), _money(paidExpenses)],
              [t('Fedha halisi zilizobaki', 'Net funds remaining'), _money(netFunds)],
              [t('Idhini zinazosubiri (Waiter / Cashier / Store)', 'Pending approvals (Waiter / Cashier / Store)'), '$pendingWaiter / $pendingCashier / $pendingStore'],
              [t('Thamani ya stoo', 'Stock valuation'), _money(overview['stockValuation'])],
              [t('Bidhaa zinazokaribia kuisha', 'Low stock items'), '${_int(overview['lowStockCount'])}'],
              [t('Madeni ya wafanyakazi (daftari tofauti)', 'Staff debts ledger balance'), _money(overview['staffDebtTotal'])],
            ],
            numericCols: const {1},
            highlightLastRow: false,
          );
        }

        final rows = <List<String>>[
          for (final s in _list(overview['salesByDay']))
            [t('Mauzo kwa siku', 'Daily sales'), '${s['date']}', '${_int(s['orders'])} ${t('bili', 'bills')}', _money(s['total'])],
          for (final pm in _list(overview['paymentMix']))
            [t('Njia ya malipo', 'Payment mix'), '${pm['method']}', '${_int(pm['count'])} ${t('malipo', 'payments')}', _money(pm['total'])],
          for (final c in _list(overview['salesByCategory']))
            [t('Mauzo kwa kundi', 'Category sales'), '${c['category']}', '${_int(c['qty'])} qty', _money(c['total'])],
        ];
        return ManagerReportDataset(
          key: reportKey,
          title: title,
          subtitle: subtitle,
          note: note,
          headers: [t('Sehemu', 'Section'), t('Kipengele', 'Item'), t('Idadi', 'Count'), t('Kiasi · TSh', 'Amount · TSh')],
          rows: rows,
          numericCols: const {3},
        );

      // 2. Sales & bills report
      case 'sales_bills':
        final filteredBills = bills
            .where((b) =>
                _inRange(b['createdAt'], from, to) &&
                (waiterId == null || b['waiterId'] == waiterId))
            .toList();
        final note = t(
          'Inajumuisha bili halali na zilizofutwa ndani ya kipindi kilichochaguliwa.',
          'Includes valid and voided bills within the selected date range.',
        );
        if (!detailed) {
          final grouped = <String, Map<String, dynamic>>{};
          for (final b in filteredBills.where((x) => x['status'] != 'Voided')) {
            final key = '${b['waiterName'] ?? 'Staff'}';
            final cur = grouped.putIfAbsent(key, () => {'count': 0, 'net': 0.0, 'paid': 0.0, 'rem': 0.0});
            cur['count'] = _int(cur['count']) + 1;
            cur['net'] = _num(cur['net']) + _num(b['netTotal']);
            cur['paid'] = _num(cur['paid']) + _num(b['paid']);
            cur['rem'] = _num(cur['rem']) + _num(b['remaining']);
          }
          final rows = grouped.entries.map((e) => [
            e.key,
            '${e.value['count']}',
            _money(e.value['net']),
            _money(e.value['paid']),
            _money(e.value['rem']),
          ]).toList();
          if (rows.isNotEmpty) {
            final totNet = grouped.values.fold<double>(0, (s, x) => s + _num(x['net']));
            final totPaid = grouped.values.fold<double>(0, (s, x) => s + _num(x['paid']));
            final totRem = grouped.values.fold<double>(0, (s, x) => s + _num(x['rem']));
            rows.add([t('Jumla', 'Total'), '${filteredBills.where((x) => x['status'] != 'Voided').length}', _money(totNet), _money(totPaid), _money(totRem)]);
          }
          return ManagerReportDataset(
            key: reportKey,
            title: title,
            subtitle: subtitle,
            note: note,
            headers: [t('Mhudumu', 'Waiter'), t('Bili', 'Bills'), t('Mauzo · TSh', 'Net sales'), t('Imelipwa', 'Paid'), t('Inayobaki', 'Remaining')],
            rows: rows,
            numericCols: const {1, 2, 3, 4},
            highlightLastRow: rows.length > 1,
          );
        }
        return ManagerReportDataset(
          key: reportKey,
          title: title,
          subtitle: subtitle,
          note: note,
          headers: [t('Bili', 'Bill'), t('Mhudumu', 'Waiter'), t('Meza', 'Table'), t('Jumla · TSh', 'Net total'), t('Imelipwa', 'Paid'), t('Hali', 'Status')],
          rows: [
            for (final b in filteredBills)
              ['${b['number']}', '${b['waiterName']}', '${b['table']}', _money(b['netTotal']), _money(b['paid']), '${b['paymentStatus']}'],
          ],
          numericCols: const {3, 4},
        );

      // 3. Cashier & accounts reconciliation
      case 'cashier_reconciliation':
        final receipts = _list(cashier['receipts'])
            .where((r) => _inRange(r['createdAt'], from, to) && (waiterId == null || r['waiterId'] == waiterId))
            .toList();
        final accounts = _list(cashier['accounts']);
        final requests = _list(cashier['requests']).where((r) => _inRange(r['createdAt'], from, to)).toList();
        final note = t(
          'Inalinganisha makusanyo ya keshia, akaunti za wateja, matumizi na tofauti za makabidhiano.',
          'Reconciles cashier collections, signed customer accounts, expenses and handover differences.',
        );
        if (!detailed) {
          final byMethod = <String, double>{};
          for (final r in receipts.where((x) => x['kind'] == 'WaiterPayment' || x['kind'] == 'DebtPayment')) {
            final k = '${r['method'] ?? 'Cash'}';
            byMethod[k] = (byMethod[k] ?? 0) + _num(r['amount']);
          }
          final accountTotal = accounts.fold<double>(0, (s, a) => s + _num(a['total']));
          final expUnpaid = requests.where((r) => r['type'] == 'Expense' && r['status'] == 'Approved').fold<double>(0, (s, r) => s + _num(r['amount']));
          final expPaid = receipts.where((r) => r['kind'] == 'Expense').fold<double>(0, (s, r) => s + _num(r['amount']));
          final rows = <List<String>>[
            for (final e in byMethod.entries) [e.key, t('Fedha zilizopokelewa', 'Funds received'), _money(e.value)],
            [t('Akaunti za wateja (mkopo)', 'Signed customer accounts'), t('Deni lililopo', 'Outstanding'), _money(accountTotal)],
            [t('Matumizi yaliyoidhinishwa / hayajalipwa', 'Approved unpaid expenses'), t('Inasubiri malipo', 'Pending payout'), _money(expUnpaid)],
            [t('Matumizi yaliyolipwa', 'Paid expenses'), t('Imelipwa', 'Paid'), _money(expPaid)],
          ];
          return ManagerReportDataset(
            key: reportKey,
            title: title,
            subtitle: subtitle,
            note: note,
            headers: [t('Kipengele', 'Item'), t('Hali', 'Status'), t('Kiasi · TSh', 'Amount · TSh')],
            rows: rows,
            numericCols: const {2},
          );
        }
        return ManagerReportDataset(
          key: reportKey,
          title: title,
          subtitle: subtitle,
          note: note,
          headers: [t('Muda', 'Time'), t('Aina', 'Type'), t('Mhudumu / Akaunti', 'Waiter / Account'), t('Njia', 'Method'), t('Kiasi · TSh', 'Amount · TSh')],
          rows: [
            for (final r in receipts)
              [_fmtTime(r['createdAt']), '${r['kind']}', '${r['waiterName'] ?? r['accountName'] ?? ''}', '${r['method'] ?? ''}', _money(r['amount'])],
          ],
          numericCols: const {4},
        );

      // 4. Inventory & stock valuation
      case 'inventory_valuation':
        final products = _list(store['products']);
        final movements = _list(store['movements']).where((m) => _inRange(m['createdAt'], from, to)).toList();
        final note = t(
          'Thamani ya stoo inatumia bei ya kununulia iliyohifadhiwa kwenye mfumo.',
          'Stock valuation uses recorded unit purchase cost.',
        );
        if (!detailed) {
          final rows = <List<String>>[];
          double grand = 0;
          for (final p in products) {
            final locMap = _map(p['locationBalances']);
            final qty = (locationId == null || locationId == 'ALL')
                ? _int(p['totalUnits'])
                : _int(locMap[locationId]);
            final val = qty * _num(p['costPriceTzs']);
            grand += val;
            rows.add([
              '${p['code']}',
              '${p['name']}',
              '$qty ${p['baseUnit']}',
              _money(p['costPriceTzs']),
              _money(val),
            ]);
          }
          if (rows.isNotEmpty) {
            rows.add(['', t('Jumla ya thamani', 'Total valuation'), '', '', _money(grand)]);
          }
          return ManagerReportDataset(
            key: reportKey,
            title: title,
            subtitle: subtitle,
            note: note,
            headers: [t('Msimbo', 'Code'), t('Bidhaa', 'Product'), t('Kiasi', 'Qty'), t('Bei kununulia', 'Unit cost'), t('Thamani · TSh', 'Valuation')],
            rows: rows,
            numericCols: const {3, 4},
            highlightLastRow: rows.length > 1,
          );
        }
        return ManagerReportDataset(
          key: reportKey,
          title: title,
          subtitle: subtitle,
          note: note,
          headers: [t('Muda', 'Time'), t('Bidhaa', 'Product'), t('Aina', 'Type'), t('Stoo kuu', 'Main store'), t('Bar/Jikoni', 'Outlet'), t('Rejea', 'Ref')],
          rows: [
            for (final m in movements)
              [_fmtTime(m['createdAt']), '${m['productName']}', '${m['movementType']}', '${_int(m['deltaMainStoreUnits'])}', '${_int(m['deltaFrontBarUnits'])}', '${m['referenceCode'] ?? ''}'],
          ],
          numericCols: const {3, 4},
        );

      // 5. Staff performance & shifts
      case 'staff_shifts':
        final filtered = staffRoster
            .where((s) => waiterId == null || s['id'] == waiterId)
            .toList();
        final note = t(
          'Zamu za wafanyakazi zinaanza kiotomatiki wanapopokea oda ya kwanza. Kuongeza muda kunahitaji PIN ya meneja.',
          'Staff shifts start automatically on first accepted order. Extensions require Manager PIN verification.',
        );
        return ManagerReportDataset(
          key: reportKey,
          title: title,
          subtitle: subtitle,
          note: note,
          headers: detailed
              ? [t('Jina', 'Name'), t('Jukumu', 'Role'), t('Zamu', 'Shift'), t('Bili wazi', 'Open bills'), t('Mauzo leo', 'Today sales'), t('Deni la mfanyakazi', 'Staff debt')]
              : [t('Jina', 'Name'), t('Zamu', 'Shift'), t('Bili wazi', 'Open bills'), t('Mauzo leo · TSh', 'Today sales · TSh')],
          rows: [
            for (final s in filtered)
              detailed
                  ? ['${s['fullName']}', '${s['role']}', '${s['shiftStatus']}', '${_int(s['openBills'])}', _money(s['todaySales']), _money(s['staffDebtBalance'])]
                  : ['${s['fullName']}', '${s['shiftStatus']}', '${_int(s['openBills'])}', _money(s['todaySales'])],
          ],
          numericCols: detailed ? const {3, 4, 5} : const {2, 3},
        );

      // 6. Staff debts ledger
      case 'staff_debts':
        final filtered = staffDebts
            .where((d) => waiterId == null || d['staffId'] == waiterId)
            .toList();
        final note = t(
          'Daftari la madeni ya wafanyakazi liko TOFAUTI kabisa na akaunti za wateja (signed bills).',
          'Staff debts ledger is completely SEPARATE from customer signed-bill debtor accounts.',
        );
        if (!detailed) {
          return ManagerReportDataset(
            key: reportKey,
            title: title,
            subtitle: subtitle,
            note: note,
            headers: [t('Namba', 'Number'), t('Mfanyakazi', 'Staff'), t('Chanzo', 'Source'), t('Awali', 'Original'), t('Iliyobaki', 'Remaining'), t('Hali', 'Status')],
            rows: [
              for (final d in filtered)
                ['${d['number']}', '${d['staffName']}', '${d['sourceType']}', _money(d['originalAmountTzs']), _money(d['remainingAmountTzs']), '${d['status']}'],
            ],
            numericCols: const {3, 4},
          );
        }
        final entryRows = <List<String>>[];
        for (final d in filtered) {
          for (final e in _list(d['entries'])) {
            entryRows.add([
              '${d['number']}',
              '${d['staffName']}',
              '${e['kind']}',
              _money(e['amountTzs']),
              '${e['reason']}',
              _fmtTime(e['createdAt']),
            ]);
          }
        }
        return ManagerReportDataset(
          key: reportKey,
          title: title,
          subtitle: subtitle,
          note: note,
          headers: [t('Namba', 'Number'), t('Mfanyakazi', 'Staff'), t('Aina', 'Entry'), t('Kiasi · TSh', 'Amount'), t('Sababu', 'Reason'), t('Muda', 'Time')],
          rows: entryRows,
          numericCols: const {3},
        );

      // 7. Full manager audit trail
      case 'audit_trail':
      default:
        final filtered = audit
            .where((a) =>
                _inRange(a['createdAt'], from, to) &&
                (sourceFilter == null || sourceFilter == 'ALL' || a['source'] == sourceFilter))
            .toList();
        final note = t(
          'Kumbukumbu ya pamoja ya matendo ya Meneja, Keshia, Mtunza Stoo na Wahudumu.',
          'Unified audit trail across Manager, Cashier, Storekeeper and Waiter actions.',
        );
        return ManagerReportDataset(
          key: reportKey,
          title: title,
          subtitle: subtitle,
          note: note,
          headers: [t('Muda', 'Time'), t('Chanzo', 'Source'), t('Mtumiaji', 'Actor'), t('Kitendo', 'Action'), t('Maelezo', 'Summary')],
          rows: [
            for (final a in filtered)
              [_fmtTime(a['createdAt']), '${a['source']}', '${a['actorName']}', '${a['action']}', '${a['summary']}'],
          ],
        );
    }
  }
}
