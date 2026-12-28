import 'package:magique_hardware/services/bar_bill.dart';

/// Pure report builder for the 8 Cashier Reports matching
/// `cashier-workspace-eight-reports.pdf` (pages 49-64).
/// Shared across on-screen paginated tables, PDF, Excel (.xlsx), and 80 mm print.
class CashierReportDataset {
  final String key;
  final String title;
  final String subtitle;
  final String note;
  final List<String> headers;
  final List<List<String>> rows;
  final Set<int> numericCols;
  final bool highlightLastRow;

  const CashierReportDataset({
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

class CashierReports {
  static const List<String> keys = [
    'shift_summary',
    'collections',
    'waiter_submissions',
    'bills_register',
    'signed_accounts',
    'debt_payments',
    'expenses',
    'shortages_excesses',
  ];

  static String label(String key, bool sw) {
    switch (key) {
      case 'shift_summary':
        return sw ? 'Muhtasari wa zamu' : 'Shift summary';
      case 'collections':
        return sw ? 'Makusanyo ya keshia' : 'Cashier collections';
      case 'waiter_submissions':
        return sw ? 'Makabidhiano ya wahudumu' : 'Waiter submissions';
      case 'bills_register':
        return sw ? 'Orodha ya bili na risiti' : 'Bills & receipts register';
      case 'signed_accounts':
        return sw ? 'Bili zilizosainiwa na salio la akaunti' : 'Signed bills & account balances';
      case 'debt_payments':
        return sw ? 'Malipo ya madeni' : 'Debt payments';
      case 'expenses':
        return sw ? 'Matumizi' : 'Expenses';
      case 'shortages_excesses':
        return sw ? 'Upungufu na ziada' : 'Shortages & excesses';
      default:
        return key;
    }
  }

  static bool usesWaiterFilter(String key) => const {
        'collections',
        'waiter_submissions',
        'bills_register',
        'shortages_excesses',
      }.contains(key);

  static bool usesMethodFilter(String key, bool detailed) =>
      key == 'collections' ||
      key == 'debt_payments' ||
      (key == 'waiter_submissions' && detailed);

  static bool usesAccountFilter(String key) =>
      key == 'signed_accounts' || key == 'debt_payments';

  static List<Map<String, dynamic>> _list(dynamic v) => v is List
      ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
      : [];

  static double _num(dynamic v) =>
      v is num ? v.toDouble() : double.tryParse('$v') ?? 0.0;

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

  static CashierReportDataset build({
    required Map<String, dynamic> data,
    required String reportKey,
    required bool detailed,
    required DateTime from,
    required DateTime to,
    required bool sw,
    String? waiterId,
    String? method,
    String? accountId,
    String Function(String rawMethod)? methodLabel,
  }) {
    String t(String s, String e) => sw ? s : e;
    String mLabel(String m) => methodLabel != null ? methodLabel(m) : m;

    final actorName = '${data['actor']?['fullName'] ?? ''}'.trim();
    final waiters = _list(data['waiters']);
    final bills = _list(data['bills']);
    final accounts = _list(data['accounts']);
    final requests = _list(data['requests']);
    final receipts = _list(data['receipts']);
    final submissions = _list(data['submissions']);

    final rangeStr = '${_fmtDate(from)} → ${_fmtDate(to)}';
    final viewStr = detailed ? t('Maelezo kamili', 'Detailed') : t('Muhtasari', 'Summary');
    final title = '${label(reportKey, sw)} · $viewStr';
    final subtitle = actorName.isNotEmpty ? '$rangeStr · $actorName' : rangeStr;

    final datedReceipts = receipts.where((r) => _inRange(r['createdAt'], from, to)).toList();
    final datedRequests = requests.where((r) => _inRange(r['createdAt'], from, to)).toList();
    final datedBills = bills.where((b) => _inRange(b['createdAt'], from, to)).toList();
    final datedSubmissions = submissions.where((s) => _inRange(s['closedAt'] ?? s['createdAt'], from, to)).toList();

    switch (reportKey) {
      // 1. Shift summary
      case 'shift_summary':
        final note = t(
          'Bili zilizosainiwa si fedha zilizopokelewa. Malipo ya madeni ya zamani si mauzo mapya.',
          'Signed bills are not funds received. Old debt payments are not new sales.',
        );
        final waiterReceipts = datedReceipts.where((r) => r['kind'] == 'WaiterPayment').toList();
        final debtReceipts = datedReceipts.where((r) => r['kind'] == 'DebtPayment').toList();
        final expenseReceipts = datedReceipts.where((r) => r['kind'] == 'Expense').toList();
        final pendingSigned = datedRequests
            .where((r) => r['type'] == 'SignedBill' && r['status'] == 'Pending')
            .toList();
        final approvedUnpaidExpenses = datedRequests
            .where((r) => r['type'] == 'Expense' && r['status'] == 'Approved')
            .toList();

        if (!detailed) {
          final byMethod = <String, double>{};
          for (final r in waiterReceipts) {
            final m = '${r['method'] ?? 'Cash'}';
            byMethod[m] = (byMethod[m] ?? 0) + _num(r['amount']);
          }
          final waiterCash = byMethod.remove('Cash') ?? 0;
          final waiterMpesa = byMethod.remove('M-Pesa') ?? 0;
          final otherWaiter = byMethod.values.fold<double>(0, (s, v) => s + v);
          final waiterTotal = waiterCash + waiterMpesa + otherWaiter;
          final debtTotal = debtReceipts.fold<double>(0, (s, r) => s + _num(r['amount']));
          final totalFunds = waiterTotal + debtTotal;
          final pendingSignedTotal = pendingSigned.fold<double>(0, (s, r) => s + _num(r['amount']));
          final approvedUnpaidTotal = approvedUnpaidExpenses.fold<double>(0, (s, r) => s + _num(r['amount']));
          final paidExpTotal = expenseReceipts.fold<double>(0, (s, r) => s + _num(r['amount']));
          final netFunds = totalFunds - paidExpTotal;

          final rows = <List<String>>[
            [t('Fedha taslimu za wahudumu', 'Waiter Cash received'), _money(waiterCash)],
            [t('M-Pesa ya wahudumu', 'Waiter M-Pesa received'), _money(waiterMpesa)],
            if (otherWaiter > 0)
              [t('Njia nyingine za wahudumu', 'Other waiter payment methods'), _money(otherWaiter)],
            [t('Malipo ya madeni (tofauti)', 'Debt payments received separately'), _money(debtTotal)],
            [t('Jumla ya fedha zilizopokelewa', 'Total funds received'), _money(totalFunds)],
            [t('Bili zilizosainiwa (zinasubiri idhini)', 'Signed bills pending approval'), _money(pendingSignedTotal)],
            [
              t('Matumizi yaliyoidhinishwa / hayajalipwa', 'Expenses approved / not yet paid'),
              approvedUnpaidTotal > 0 ? '${_money(approvedUnpaidTotal)} / ${t('haijalipwa', 'unpaid')}' : '0',
            ],
            [t('Matumizi yaliyolipwa', 'Expenses actually paid'), _money(paidExpTotal)],
            [t('Fedha zilizopokelewa pungufu matumizi yaliyolipwa', 'Funds received less paid expenses'), _money(netFunds)],
          ];
          return CashierReportDataset(
            key: reportKey,
            title: title,
            subtitle: subtitle,
            note: note,
            headers: [t('Shughuli', 'Activity'), t('TSh / hali', 'TSh / status')],
            rows: rows,
            numericCols: const {1},
            highlightLastRow: true,
          );
        }

        final detailRows = <List<String>>[
          for (final r in waiterReceipts)
            [
              t('Makusanyo ya wahudumu', 'Waiter collections'),
              '${r['waiterName'] ?? ''} · ${mLabel('${r['method'] ?? ''}')}',
              _money(r['amount']),
            ],
          for (final r in debtReceipts)
            [
              t('Malipo ya madeni ya zamani', 'Old debt payment'),
              '${r['accountName'] ?? ''} · ${mLabel('${r['method'] ?? ''}')}',
              _money(r['amount']),
            ],
          for (final r in pendingSigned)
            [
              t('Bili iliyosainiwa', 'Signed bill'),
              '${r['reason'] ?? ''}',
              '${_money(r['amount'])} · ${t('Inasubiri idhini', 'Pending approval')}',
            ],
          for (final r in approvedUnpaidExpenses)
            [
              t('Matumizi', 'Expense'),
              '${r['reason'] ?? ''}',
              '${_money(r['amount'])} · ${t('Imeidhinishwa, haijalipwa', 'Approved, unpaid')}',
            ],
          for (final r in expenseReceipts)
            [
              t('Matumizi yaliyolipwa', 'Paid expense'),
              '${r['accountName'] ?? r['reference'] ?? mLabel('${r['method'] ?? ''}')}',
              '${_money(r['amount'])} · ${t('Imelipwa', 'Paid')}',
            ],
        ];
        return CashierReportDataset(
          key: reportKey,
          title: title,
          subtitle: subtitle,
          note: note,
          headers: [t('Sehemu', 'Section'), t('Rekodi', 'Record'), t('Kiasi / hali', 'Amount / status')],
          rows: detailRows,
          numericCols: const {2},
        );

      // 2. Cashier collections
      case 'collections':
        final note = t(
          'Makusanyo ya makabidhiano ya wahudumu pekee. Risiti za madeni ziko kwenye Malipo ya madeni na Muhtasari wa zamu.',
          'Waiter settlement collections only. Debt receipts appear in Debt payments and Shift summary.',
        );
        final list = datedReceipts
            .where((r) =>
                r['kind'] == 'WaiterPayment' &&
                (waiterId == null || r['waiterId'] == waiterId) &&
                (method == null || r['method'] == method))
            .toList();
        if (!detailed) {
          final counts = <String, int>{};
          final sums = <String, double>{};
          for (final r in list) {
            final key = mLabel('${r['method'] ?? ''}');
            counts[key] = (counts[key] ?? 0) + 1;
            sums[key] = (sums[key] ?? 0) + _num(r['amount']);
          }
          final total = sums.values.fold<double>(0, (a, b) => a + b);
          final rows = <List<String>>[
            for (final k in sums.keys) [k, '${counts[k]}', _money(sums[k])],
            if (sums.isNotEmpty) [t('Jumla', 'Total'), '${list.length}', _money(total)],
          ];
          return CashierReportDataset(
            key: reportKey,
            title: title,
            subtitle: subtitle,
            note: note,
            headers: [t('Njia', 'Method'), t('Malipo', 'Payments'), t('Imepokelewa · TSh', 'Received · TSh')],
            rows: rows,
            numericCols: const {1, 2},
            highlightLastRow: sums.isNotEmpty,
          );
        }
        return CashierReportDataset(
          key: reportKey,
          title: title,
          subtitle: subtitle,
          note: note,
          headers: [
            t('Malipo', 'Payment'),
            t('Mhudumu', 'Waiter'),
            t('Njia', 'Method'),
            t('Kiasi · TSh', 'Amount · TSh'),
            t('Kumbukumbu', 'Reference'),
          ],
          rows: [
            for (var i = 0; i < list.length; i++)
              [
                'PAY-${i + 1}',
                '${list[i]['waiterName'] ?? ''}',
                mLabel('${list[i]['method'] ?? ''}'),
                _money(list[i]['amount']),
                '${list[i]['reference'] ?? ''}'.trim().isEmpty
                    ? t('Imepokelewa', 'Received')
                    : '${list[i]['reference']}',
              ],
          ],
          numericCols: const {3},
        );

      // 3. Waiter submissions
      case 'waiter_submissions':
        final note = t(
          'Salio linalobaki si upungufu (shortage) mpaka mhudumu amalize kuwasilisha. Bili zilizosainiwa zinazosubiri hazipunguzi salio.',
          'Remaining balance is not a shortage until the waiter completes submission. Pending signed bills do not reduce accepted remaining.',
        );
        if (!detailed) {
          final targetWaiters = waiterId == null
              ? waiters
              : waiters.where((w) => w['id'] == waiterId).toList();
          final rows = <List<String>>[];
          for (final w in targetWaiters) {
            final wid = w['id'];
            final funds = datedReceipts
                .where((r) => r['kind'] == 'WaiterPayment' && r['waiterId'] == wid)
                .fold<double>(0, (s, r) => s + _num(r['amount']));
            final signedApproved = datedReceipts
                .where((r) => r['kind'] == 'SignedBill' && r['waiterId'] == wid)
                .fold<double>(0, (s, r) => s + _num(r['amount']));
            rows.add([
              '${w['name']}',
              _money(w['total']),
              _money(funds),
              _money(signedApproved),
              _money(w['remaining']),
            ]);
          }
          return CashierReportDataset(
            key: reportKey,
            title: title,
            subtitle: subtitle,
            note: note,
            headers: [
              t('Mhudumu', 'Waiter'),
              t('Jumla ya bili', 'Bill total'),
              t('Fedha zilizopokelewa', 'Funds received'),
              t('Zilizosainiwa (idhinishwa)', 'Signed approved'),
              t('Inayobaki', 'Remaining'),
            ],
            rows: rows,
            numericCols: const {1, 2, 3, 4},
          );
        }
        final lines = datedReceipts
            .where((r) =>
                (r['kind'] == 'WaiterPayment' || r['kind'] == 'SignedBill') &&
                (waiterId == null || r['waiterId'] == waiterId) &&
                (method == null || r['method'] == method))
            .toList();
        return CashierReportDataset(
          key: reportKey,
          title: title,
          subtitle: subtitle,
          note: note,
          headers: [
            t('Mhudumu', 'Waiter'),
            t('Mstari wa malipo', 'Payment line'),
            t('Njia', 'Method'),
            'TSh',
            t('Hali', 'Status'),
          ],
          rows: [
            for (var i = 0; i < lines.length; i++)
              [
                '${lines[i]['waiterName'] ?? ''}',
                'PAY-${i + 1}',
                mLabel('${lines[i]['method'] ?? ''}'),
                _money(lines[i]['amount']),
                lines[i]['localPending'] == true
                    ? t('Inasubiri sync', 'Pending sync')
                    : t('Imekubaliwa', 'Accepted'),
              ],
          ],
          numericCols: const {3},
        );

      // 4. Bills & receipts register
      case 'bills_register':
        final note = t(
          'Credit unassigned haisemi kuwa mteja hajatoa fedha; risiti za keshia zinapatikana kwenye Makusanyo ya keshia.',
          'Credit unassigned does not mean the customer did not pay; cashier receipts are found in Cashier collections.',
        );
        final list = datedBills
            .where((b) => waiterId == null || b['waiterId'] == waiterId)
            .toList();
        if (!detailed) {
          final targetWaiters = waiterId == null
              ? waiters
              : waiters.where((w) => w['id'] == waiterId).toList();
          final rows = <List<String>>[];
          for (final w in targetWaiters) {
            final own = list.where((b) => b['waiterId'] == w['id']).toList();
            final value = own.fold<double>(0, (s, b) => s + _num(b['total']));
            final pendingCount = own.where((b) => b['pendingSigned'] == true).length;
            rows.add(['${w['name']}', '${own.length}', _money(value), '$pendingCount']);
          }
          return CashierReportDataset(
            key: reportKey,
            title: title,
            subtitle: subtitle,
            note: note,
            headers: [
              t('Mhudumu', 'Waiter'),
              t('Bili', 'Bills'),
              t('Thamani ya bili · TSh', 'Bill value · TSh'),
              t('Bili za mkopo (pending)', 'Pending credit bills'),
            ],
            rows: rows,
            numericCols: const {1, 2, 3},
          );
        }
        return CashierReportDataset(
          key: reportKey,
          title: title,
          subtitle: subtitle,
          note: note,
          headers: [
            t('Bili', 'Bill'),
            t('Mhudumu', 'Waiter'),
            t('Meza', 'Table'),
            t('Kiasi · TSh', 'Amount · TSh'),
            t('Hali ya mkopo', 'Credit status'),
          ],
          rows: [
            for (final b in list)
              [
                '${b['number']}',
                '${b['waiterName'] ?? ''}',
                '${b['table'] ?? ''}',
                _money(b['total']),
                b['pendingSigned'] == true
                    ? t('Mkopo unasubiri idhini', 'Pending credit approval')
                    : (_num(b['remaining']) <= 0
                        ? t('Imekamilika', 'Settled')
                        : t('Haijapewa akaunti ya mkopo', 'Credit unassigned')),
              ],
          ],
          numericCols: const {3},
        );

      // 5. Signed bills & account balances
      case 'signed_accounts':
        final note = t(
          'Salio ni hali ya akaunti hadi tarehe iliyochaguliwa. Mkopo unaosubiri idhini umeonyeshwa tofauti.',
          'Balances reflect current account position. Pending credit awaiting manager approval is shown separately.',
        );
        final targetAccounts = accountId == null
            ? accounts
            : accounts.where((a) => a['id'] == accountId).toList();
        final pendingByAcc = <String, double>{};
        for (final r in requests.where((r) => r['type'] == 'SignedBill' && r['status'] == 'Pending')) {
          final aid = '${r['accountId'] ?? ''}';
          pendingByAcc[aid] = (pendingByAcc[aid] ?? 0) + _num(r['amount']);
        }
        if (!detailed) {
          final rows = <List<String>>[
            for (final a in targetAccounts)
              [
                '${a['name']}',
                _money(a['total']),
                _money(pendingByAcc['${a['id']}'] ?? 0),
              ],
          ];
          if (rows.isNotEmpty) {
            final totApproved = targetAccounts.fold<double>(0, (s, a) => s + _num(a['total']));
            final totPending = targetAccounts.fold<double>(0, (s, a) => s + (pendingByAcc['${a['id']}'] ?? 0));
            rows.add([t('Jumla', 'Total'), _money(totApproved), _money(totPending)]);
          }
          return CashierReportDataset(
            key: reportKey,
            title: title,
            subtitle: subtitle,
            note: note,
            headers: [
              t('Akaunti', 'Account'),
              t('Deni lililoidhinishwa · TSh', 'Approved debt · TSh'),
              t('Mkopo unaosubiri · TSh', 'Pending credit · TSh'),
            ],
            rows: rows,
            numericCols: const {1, 2},
            highlightLastRow: targetAccounts.isNotEmpty,
          );
        }
        final detailRows = <List<String>>[];
        for (final a in targetAccounts) {
          for (final b in _list(a['bills'])) {
            detailRows.add([
              '${a['name']}',
              '${b['number'] ?? b['orderId']}',
              _money(b['remaining']),
              _num(b['remaining']) > 0
                  ? t('Imeidhinishwa / inadaywa', 'Approved / outstanding')
                  : t('Imelipwa', 'Paid'),
            ]);
          }
          for (final r in requests.where((r) =>
              r['type'] == 'SignedBill' && r['status'] == 'Pending' && r['accountId'] == a['id'])) {
            detailRows.add([
              '${a['name']}',
              '${(r['orderIds'] as List? ?? []).length} ${t('bili', 'bills')}',
              _money(r['amount']),
              t('Inasubiri idhini ya meneja', 'Pending manager approval'),
            ]);
          }
        }
        return CashierReportDataset(
          key: reportKey,
          title: title,
          subtitle: subtitle,
          note: note,
          headers: [
            t('Akaunti', 'Account'),
            t('Bili / rekodi', 'Bill / record'),
            t('Salio · TSh', 'Balance · TSh'),
            t('Hali', 'Status'),
          ],
          rows: detailRows,
          numericCols: const {2},
        );

      // 6. Debt payments
      case 'debt_payments':
        final note = t(
          'Malipo ya madeni yanapunguza deni lililopo na si mauzo mapya.',
          'Debt payments settle existing receivables and are not new sales.',
        );
        final list = datedReceipts
            .where((r) =>
                r['kind'] == 'DebtPayment' &&
                (accountId == null || r['accountId'] == accountId) &&
                (method == null || r['method'] == method))
            .toList();
        if (!detailed) {
          final targetAccounts = accountId == null
              ? accounts
              : accounts.where((a) => a['id'] == accountId).toList();
          final rows = <List<String>>[];
          for (final a in targetAccounts) {
            final accPays = list.where((r) => r['accountId'] == a['id']).toList();
            final received = accPays.fold<double>(0, (s, r) => s + _num(r['amount']));
            rows.add([
              '${a['name']}',
              '${accPays.length}',
              _money(received),
              _money(a['total']),
            ]);
          }
          return CashierReportDataset(
            key: reportKey,
            title: title,
            subtitle: subtitle,
            note: note,
            headers: [
              t('Akaunti', 'Account'),
              t('Malipo', 'Payments'),
              t('Imepokelewa · TSh', 'Received · TSh'),
              t('Deni linalobaki', 'Debt remaining'),
            ],
            rows: rows,
            numericCols: const {1, 2, 3},
          );
        }
        return CashierReportDataset(
          key: reportKey,
          title: title,
          subtitle: subtitle,
          note: note,
          headers: [
            t('Akaunti', 'Account'),
            t('Njia', 'Method'),
            t('Imepokelewa · TSh', 'Received · TSh'),
            t('Kumbukumbu', 'Reference'),
            t('Muda', 'Time'),
          ],
          rows: [
            for (final r in list)
              [
                '${r['accountName'] ?? ''}',
                mLabel('${r['method'] ?? ''}'),
                _money(r['amount']),
                '${r['reference'] ?? ''}'.trim().isEmpty ? t('Hiari / tupu', 'Optional / blank') : '${r['reference']}',
                _fmtTime(r['createdAt']),
              ],
          ],
          numericCols: const {2},
        );

      // 7. Expenses
      case 'expenses':
        final note = t(
          'Matumizi yaliyoidhinishwa si sawa na matumizi yaliyolipwa. Kiasi kilicholipwa pekee ndicho hupunguza fedha kwenye muhtasari wa kufunga.',
          'Approved expenses are not the same as paid expenses. Only the actually paid amount reduces funds in the closing summary.',
        );
        final expReqs = datedRequests.where((r) => r['type'] == 'Expense').toList();
        final paidReceipts = datedReceipts.where((r) => r['kind'] == 'Expense').toList();
        if (!detailed) {
          final pendingTotal = expReqs.where((r) => r['status'] == 'Pending').fold<double>(0, (s, r) => s + _num(r['amount']));
          final approvedUnpaid = expReqs.where((r) => r['status'] == 'Approved').fold<double>(0, (s, r) => s + _num(r['amount']));
          final paidTotal = paidReceipts.fold<double>(0, (s, r) => s + _num(r['amount']));
          final rows = <List<String>>[
            if (pendingTotal > 0) [t('Inasubiri idhini', 'Pending approval'), _money(pendingTotal)],
            [t('Imeidhinishwa, haijalipwa', 'Approved, not yet paid'), _money(approvedUnpaid)],
            [t('Imelipwa kikamilifu', 'Actually paid'), _money(paidTotal)],
          ];
          return CashierReportDataset(
            key: reportKey,
            title: title,
            subtitle: subtitle,
            note: note,
            headers: [t('Hali', 'Status'), t('Kiasi · TSh', 'Amount · TSh')],
            rows: rows,
            numericCols: const {1},
          );
        }
        return CashierReportDataset(
          key: reportKey,
          title: title,
          subtitle: subtitle,
          note: note,
          headers: [
            t('Matumizi', 'Expense'),
            t('Mpokeaji', 'Payee'),
            t('Kiasi · TSh', 'Amount · TSh'),
            t('Idhini', 'Approval'),
            t('Hali ya malipo', 'Payment status'),
          ],
          rows: [
            for (final r in expReqs)
              [
                '${r['reason'] ?? ''}',
                '${r['requestedByName'] ?? ''}',
                _money(r['amount']),
                r['status'] == 'Pending'
                    ? t('Inasubiri meneja', 'Pending manager')
                    : '${r['status']} · ${r['decidedByName'] ?? ''}',
                r['status'] == 'Paid'
                    ? t('Imelipwa', 'Paid')
                    : (r['status'] == 'Approved'
                        ? t('Haijalipwa bado', 'Not yet paid')
                        : '${r['status']}'),
              ],
          ],
          numericCols: const {2},
        );

      // 8. Shortages & excesses
      case 'shortages_excesses':
      default:
        final note = t(
          'Makabidhiano yaliyokamilika pekee, si salio linaloendelea la mhudumu. Mapitio ya meneja hayafuti tofauti kwenye historia.',
          'Completed submissions only, not live waiter cashout remaining balances. Manager review preserves differences in history.',
        );
        final diffSubs = datedSubmissions
            .where((s) =>
                _num(s['difference']) != 0 &&
                (waiterId == null || s['waiterId'] == waiterId))
            .toList();
        if (!detailed) {
          final shortages = diffSubs.where((s) => _num(s['difference']) > 0).toList();
          final excesses = diffSubs.where((s) => _num(s['difference']) < 0).toList();
          final shortageSum = shortages.fold<double>(0, (s, x) => s + _num(x['difference']));
          final excessSum = excesses.fold<double>(0, (s, x) => s + _num(x['difference']).abs());
          return CashierReportDataset(
            key: reportKey,
            title: title,
            subtitle: subtitle,
            note: note,
            headers: [t('Matokeo', 'Outcome'), t('Matukio', 'Cases'), t('Tofauti · TSh', 'Difference · TSh')],
            rows: [
              [t('Upungufu (Shortage)', 'Shortage'), '${shortages.length}', _money(shortageSum)],
              [t('Ziada (Excess)', 'Excess'), '${excesses.length}', _money(excessSum)],
            ],
            numericCols: const {1, 2},
          );
        }
        return CashierReportDataset(
          key: reportKey,
          title: title,
          subtitle: subtitle,
          note: note,
          headers: [
            t('Mhudumu', 'Waiter'),
            t('Kipindi', 'Session'),
            t('Tofauti · TSh', 'Difference · TSh'),
            t('Sababu', 'Reason'),
            t('Hali ya meneja', 'Manager status'),
          ],
          rows: [
            for (final s in diffSubs)
              BuilderHelper.shortageRow(s, requests, t, _money),
          ],
          numericCols: const {2},
        );
    }
  }
}

class BuilderHelper {
  static List<String> shortageRow(
    Map<String, dynamic> s,
    List<Map<String, dynamic>> requests,
    String Function(String, String) t,
    String Function(dynamic) money,
  ) {
    final diff = s['difference'] is num ? (s['difference'] as num).toDouble() : 0.0;
    final req = requests
        .where((r) => r['type'] == 'Difference' && r['submissionId'] == s['id'])
        .firstOrNull;
    final sign = diff > 0 ? '-' : '+';
    final status = req == null
        ? '${s['status']}'
        : (req['status'] == 'Pending'
            ? t('Inasubiri mapitio ya meneja', 'Pending manager review')
            : '${req['status']}${req['decidedByName'] != null ? ' · ${req['decidedByName']}' : ''}');
    return [
      '${s['waiterName'] ?? ''}',
      t('Makabidhiano yaliyokamilika', 'Completed submission'),
      '$sign${money(diff.abs())}',
      '${req?['reason'] ?? ''}',
      status,
    ];
  }
}
