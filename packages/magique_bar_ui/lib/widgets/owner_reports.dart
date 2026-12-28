import 'package:magique_hardware/services/bar_bill.dart';

/// Pure dataset builder for the 9 Owner Reports (`owner-workspace-all-screens.pdf`).
/// Shared across on-screen paginated tables, PDF, Excel (.xlsx), Print A4, and Print 80 mm.
class OwnerReportDataset {
  final String key;
  final String title;
  final String subtitle;
  final String note;
  final List<String> headers;
  final List<List<String>> rows;
  final Set<int> numericCols;
  final bool highlightLastRow;

  const OwnerReportDataset({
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

class OwnerReports {
  static const List<String> keys = [
    'business_summary',
    'sales_by_branch',
    'sales_by_category',
    'collections',
    'customer_balances',
    'staff_debts',
    'expenses',
    'stock_valuation',
    'approval_decisions',
  ];

  static String label(String key, bool sw) {
    switch (key) {
      case 'business_summary':
        return sw ? '1. Muhtasari wa biashara' : '1. Business summary';
      case 'sales_by_branch':
        return sw ? '2. Mauzo kwa tawi' : '2. Sales by branch';
      case 'sales_by_category':
        return sw ? '3. Mauzo kwa kundi' : '3. Sales by category';
      case 'collections':
        return sw ? '4. Makusanyo' : '4. Collections';
      case 'customer_balances':
        return sw ? '5. Salio la madeni ya wateja' : '5. Customer balances';
      case 'staff_debts':
        return sw ? '6. Madeni ya wafanyakazi' : '6. Staff debts';
      case 'expenses':
        return sw ? '7. Matumizi' : '7. Expenses';
      case 'stock_valuation':
        return sw ? '8. Thamani ya stoo' : '8. Stock valuation';
      case 'approval_decisions':
        return sw ? '9. Maamuzi ya idhini' : '9. Approval decisions';
      default:
        return key;
    }
  }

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

  static OwnerReportDataset build({
    required Map<String, dynamic> data,
    required String reportKey,
    required bool detailed,
    required String branchLabel,
    required DateTime from,
    required DateTime to,
    required bool sw,
  }) {
    String t(String s, String e) => sw ? s : e;
    final overview = _map(data['overview']);
    final branches = _list(data['branches']);
    final money = _map(data['moneyAndDebts']);
    final stock = _map(data['stockAndPurchases']);
    final decisions = _list(data['managerDecisions']);
    final perf = _map(data['performance']);
    final gp = _map(perf['grossProfit']);

    final viewStr = detailed ? t('Maelezo kamili', 'Detailed') : t('Muhtasari', 'Summary');
    final title = '${label(reportKey, sw)} · $viewStr';
    final subtitle = '$branchLabel · ${_fmtDate(from)} → ${_fmtDate(to)}';

    switch (reportKey) {
      case 'business_summary':
        final note = t(
          'Mtazamo wa kikundi wa mauzo, makusanyo, madeni na utayari wa gharama za faida.',
          'Group executive view of sales, collections, separate debt ledgers and profit data readiness.',
        );
        if (!detailed) {
          return OwnerReportDataset(
            key: reportKey,
            title: title,
            subtitle: subtitle,
            note: note,
            headers: [t('Kipengele', 'Metric'), t('Thamani', 'Value')],
            rows: [
              [t('Jumla ya mauzo', 'Total sales'), 'TSh ${_money(overview['totalSales'])}'],
              [t('Fedha zilizopokelewa', 'Funds received'), 'TSh ${_money(overview['fundsReceived'])}'],
              [t('Madeni ya wateja (signed bills)', 'Customer debts'), 'TSh ${_money(overview['customerDebtTotal'])}'],
              [t('Madeni ya wafanyakazi (tofauti)', 'Staff debts (separate)'), 'TSh ${_money(overview['staffDebtTotal'])}'],
              [t('Thamani ya stoo', 'Stock valuation'), 'TSh ${_money(overview['stockValuation'])}'],
              [t('Faida ghafi (makadirio)', 'Gross profit estimate'), 'TSh ${_money(gp['estimatedGrossProfit'])}'],
              [t('Utayari wa data za gharama', 'Profit data readiness'), '${_num(gp['readinessPct']).toStringAsFixed(1)}%'],
              [t('Idhini zinazosubiri meneja', 'Pending manager approvals'), '${_int(overview['pendingManagerApprovals'])}'],
            ],
            numericCols: const {1},
          );
        }
        return OwnerReportDataset(
          key: reportKey,
          title: title,
          subtitle: subtitle,
          note: note,
          headers: [t('Tawi', 'Branch'), t('Mauzo', 'Sales'), t('Makusanyo', 'Collected'), t('Madeni wateja', 'Cust. debt'), t('Stoo', 'Stock val')],
          rows: [
            for (final b in branches)
              ['${b['name']}', _money(b['sales']), _money(b['fundsReceived']), _money(b['customerDebtTotal']), _money(b['stockValuation'])],
          ],
          numericCols: const {1, 2, 3, 4},
        );

      case 'sales_by_branch':
        final note = t('Ulinganisho wa mauzo na makusanyo kwa kila tawi.', 'Comparison of sales and collected funds by branch.');
        return OwnerReportDataset(
          key: reportKey,
          title: title,
          subtitle: subtitle,
          note: note,
          headers: detailed
              ? [t('Tawi', 'Branch'), t('Eneo', 'Location'), t('Mauzo · TSh', 'Sales · TSh'), t('Makusanyo', 'Collected'), t('Bili wazi', 'Open bills'), t('Hali', 'Freshness')]
              : [t('Tawi', 'Branch'), t('Mauzo · TSh', 'Sales · TSh'), t('Makusanyo · TSh', 'Collected · TSh')],
          rows: [
            for (final b in branches)
              detailed
                  ? ['${b['name']}', '${b['officeLocation']}', _money(b['sales']), _money(b['fundsReceived']), '${_int(b['openBills'])}', '${b['freshnessStatus']}']
                  : ['${b['name']}', _money(b['sales']), _money(b['fundsReceived'])],
          ],
          numericCols: detailed ? const {2, 3, 4} : const {1, 2},
        );

      case 'sales_by_category':
        final cats = _list(overview['categoryMix']);
        final prods = _list(perf['products']);
        final note = t('Mchanganuo wa mauzo kwa kundi la bidhaa.', 'Sales breakdown by product category.');
        if (!detailed) {
          return OwnerReportDataset(
            key: reportKey,
            title: title,
            subtitle: subtitle,
            note: note,
            headers: [t('Kundi', 'Category'), t('Idadi', 'Qty sold'), t('Mauzo · TSh', 'Sales · TSh')],
            rows: [for (final c in cats) ['${c['category']}', '${_int(c['qty'])}', _money(c['sales'])]],
            numericCols: const {1, 2},
          );
        }
        return OwnerReportDataset(
          key: reportKey,
          title: title,
          subtitle: subtitle,
          note: note,
          headers: [t('Bidhaa', 'Product'), t('Kundi', 'Category'), t('Idadi', 'Qty'), t('Mapato', 'Revenue'), t('Faida', 'Est. profit')],
          rows: [
            for (final p in prods)
              ['${p['name']}', '${p['category']}', '${_int(p['qtySold'])}', _money(p['revenue']), p['hasCompleteCost'] == true ? _money(p['estimatedGrossProfit']) : t('Gharama haipo', 'Missing cost')],
          ],
          numericCols: const {2, 3, 4},
        );

      case 'collections':
        final cols = _list(money['collections']);
        final note = t('Bili zilizosainiwa na malipo ya madeni ya zamani hayajajumuishwa hapa.', 'Signed bills and old debt payments are reported separately.');
        if (!detailed) {
          final byMethod = <String, double>{};
          for (final c in cols) {
            final k = '${c['method'] ?? 'Cash'}';
            byMethod[k] = (byMethod[k] ?? 0) + _num(c['amount']);
          }
          return OwnerReportDataset(
            key: reportKey,
            title: title,
            subtitle: subtitle,
            note: note,
            headers: [t('Njia ya malipo', 'Payment method'), t('Jumla · TSh', 'Total · TSh')],
            rows: [for (final e in byMethod.entries) [e.key, _money(e.value)]],
            numericCols: const {1},
          );
        }
        return OwnerReportDataset(
          key: reportKey,
          title: title,
          subtitle: subtitle,
          note: note,
          headers: [t('Tawi', 'Branch'), t('Mhudumu', 'Waiter'), t('Njia', 'Method'), t('Kiasi · TSh', 'Amount · TSh'), t('Rejea', 'Ref')],
          rows: [for (final c in cols) ['${c['branchName']}', '${c['waiterName'] ?? ''}', '${c['method']}', _money(c['amount']), '${c['reference'] ?? ''}']],
          numericCols: const {3},
        );

      case 'customer_balances':
        final cust = _list(money['customerDebts']);
        final note = t('Akaunti za wateja (signed bills) — zimetengwa na madeni ya wafanyakazi.', 'Customer signed-bill accounts — strictly separate from staff debts.');
        return OwnerReportDataset(
          key: reportKey,
          title: title,
          subtitle: subtitle,
          note: note,
          headers: detailed
              ? [t('Tawi', 'Branch'), t('Akaunti', 'Account'), t('Bili', 'Bills'), t('Awali', 'Original'), t('Imefutwa', 'Written off'), t('Iliyobaki', 'Remaining')]
              : [t('Tawi', 'Branch'), t('Akaunti', 'Account'), t('Deni · TSh', 'Outstanding · TSh')],
          rows: [
            for (final c in cust)
              detailed
                  ? ['${c['branchName']}', '${c['accountName']}', '${_int(c['billCount'])}', _money(c['originalTotal']), _money(c['writtenOffTotal']), _money(c['remainingTotal'])]
                  : ['${c['branchName']}', '${c['accountName']}', _money(c['remainingTotal'])],
          ],
          numericCols: detailed ? const {2, 3, 4, 5} : const {2},
        );

      case 'staff_debts':
        final debts = _list(money['staffDebts']);
        final note = t('Daftari maalum la madeni ya wafanyakazi.', 'Separate staff debt ledger.');
        return OwnerReportDataset(
          key: reportKey,
          title: title,
          subtitle: subtitle,
          note: note,
          headers: detailed
              ? [t('Tawi', 'Branch'), t('Namba', 'Number'), t('Mfanyakazi', 'Staff'), t('Chanzo', 'Source'), t('Awali', 'Original'), t('Iliyobaki', 'Remaining'), t('Hali', 'Status')]
              : [t('Mfanyakazi', 'Staff'), t('Chanzo', 'Source'), t('Iliyobaki · TSh', 'Remaining · TSh'), t('Hali', 'Status')],
          rows: [
            for (final d in debts)
              detailed
                  ? ['${d['branchName']}', '${d['number']}', '${d['staffName']}', '${d['sourceType']}', _money(d['originalAmountTzs']), _money(d['remainingAmountTzs']), '${d['status']}']
                  : ['${d['staffName']}', '${d['sourceType']}', _money(d['remainingAmountTzs']), '${d['status']}'],
          ],
          numericCols: detailed ? const {4, 5} : const {2},
        );

      case 'expenses':
        final exps = _list(money['expenses']);
        final note = t('Matumizi yaliyoidhinishwa bado hayajapunguza fedha hadi yalipwe.', 'Approved unpaid expenses do not reduce funds until paid.');
        if (!detailed) {
          final byStatus = <String, double>{};
          for (final e in exps) {
            final k = '${e['status']}';
            byStatus[k] = (byStatus[k] ?? 0) + _num(e['amount']);
          }
          return OwnerReportDataset(
            key: reportKey,
            title: title,
            subtitle: subtitle,
            note: note,
            headers: [t('Hali', 'Status'), t('Jumla · TSh', 'Total · TSh')],
            rows: [for (final e in byStatus.entries) [e.key, _money(e.value)]],
            numericCols: const {1},
          );
        }
        return OwnerReportDataset(
          key: reportKey,
          title: title,
          subtitle: subtitle,
          note: note,
          headers: [t('Tawi', 'Branch'), t('Sababu', 'Reason'), t('Aliyeomba', 'Requested by'), t('Kiasi · TSh', 'Amount'), t('Hali', 'Status')],
          rows: [for (final e in exps) ['${e['branchName']}', '${e['reason']}', '${e['requestedByName']}', _money(e['amount']), '${e['status']}']],
          numericCols: const {3},
        );

      case 'stock_valuation':
        final items = _list(stock['stockValue']);
        final note = t('Thamani ya stoo inatumia bei za kununulia zilizorekodiwa.', 'Valuation uses recorded purchase costs.');
        return OwnerReportDataset(
          key: reportKey,
          title: title,
          subtitle: subtitle,
          note: note,
          headers: detailed
              ? [t('Tawi', 'Branch'), t('Msimbo', 'Code'), t('Bidhaa', 'Product'), t('Stoo kuu', 'Main'), t('Outlet', 'Outlet'), t('Gharama', 'Unit cost'), t('Thamani', 'Valuation')]
              : [t('Tawi', 'Branch'), t('Bidhaa', 'Product'), t('Jumla', 'Total units'), t('Thamani · TSh', 'Valuation · TSh')],
          rows: [
            for (final i in items)
              detailed
                  ? ['${i['branchName']}', '${i['code']}', '${i['name']}', '${_int(i['mainStoreUnits'])}', '${_int(i['frontBarUnits'])}', _money(i['costPriceTzs']), _money(i['valuation'])]
                  : ['${i['branchName']}', '${i['name']}', '${_int(i['totalUnits'])} ${i['baseUnit']}', _money(i['valuation'])],
          ],
          numericCols: detailed ? const {3, 4, 5, 6} : const {3},
        );

      case 'approval_decisions':
      default:
        final note = t('Idhini za kila siku zinafanywa na Meneja; Mmiliki anakagua maamuzi yote.', 'Daily approvals are performed by Managers; Owner reviews all decisions read-only.');
        return OwnerReportDataset(
          key: reportKey,
          title: title,
          subtitle: subtitle,
          note: note,
          headers: detailed
              ? [t('Tawi', 'Branch'), t('Chanzo', 'Source'), t('Rejea', 'Ref'), t('Aina', 'Type'), t('Meneja', 'Manager'), t('Hali', 'Status'), t('Sababu', 'Decision')]
              : [t('Chanzo', 'Source'), t('Rejea', 'Ref'), t('Aina', 'Type'), t('Hali', 'Status'), t('Meneja', 'Manager')],
          rows: [
            for (final d in decisions)
              detailed
                  ? ['${d['branchName']}', '${d['source']}', '${d['reference']}', '${d['type']}', '${d['decidedByName'] ?? ''}', '${d['status']}', '${d['decision'] ?? ''}']
                  : ['${d['source']}', '${d['reference']}', '${d['type']}', '${d['status']}', '${d['decidedByName'] ?? ''}'],
          ],
        );
    }
  }
}
