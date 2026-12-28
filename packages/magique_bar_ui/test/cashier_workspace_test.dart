import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_bar_ui/widgets/cashier_workspace.dart';
import 'package:magique_bar_ui/widgets/cashier_reports.dart';
import 'package:magique_core/core/models/bar_models.dart';

class CashierServer {
  final commands = <Map<String, dynamic>>[];
  double debt = 100000;
  Map<String, dynamic> workspace() => {
        'actor': {'id': 'cashier', 'fullName': 'Rehema', 'isManager': false},
        'waiters': [
          {'id': 'waiter', 'name': 'Asha', 'total': 500000, 'remaining': 80000}
        ],
        'bills': [
          {
            'id': 'bill',
            'number': '#1042',
            'waiterId': 'waiter',
            'waiterName': 'Asha',
            'table': 'T1',
            'total': 50000,
            'remaining': 50000,
            'pendingSigned': false
          }
        ],
        'accounts': [
          {
            'id': 'account',
            'name': 'ABC Company',
            'total': debt,
            'bills': [
              {
                'id': 'credit',
                'orderId': '#0990',
                'original': 100000,
                'remaining': debt
              }
            ]
          }
        ],
        'requests': [
          {
            'id': 'request',
            'type': 'Expense',
            'amount': 20000,
            'reason': 'Ice',
            'requestedBy': 'cashier',
            'requestedByName': 'Rehema',
            'status': 'Pending',
            'createdAt': DateTime.now().toIso8601String()
          }
        ],
        'receipts': [],
        'submissions': [],
        'closures': [],
        'audit': [],
        'payments': [],
      };
  Future<Map<String, dynamic>> request(
      String action, Map<String, dynamic> body) async {
    if (action == 'cashier/workspace') return workspace();
    commands.add(Map.of(body));
    if (body['operation'] == 'PayDebt')
      debt -= (body['amount'] as num).toDouble();
    return {'success': true};
  }
}

Finder field(String label) => find.byWidgetPredicate(
    (w) => w is TextField && w.decoration?.labelText == label);

void main() {
  Future<void> mount(WidgetTester tester, CashierServer server,
      {double width = 1400, bool manager = false}) async {
    await tester.binding.setSurfaceSize(Size(width, 1800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                child: CashierWorkspace(
      snapshot: BarWorkspaceSnapshot.fromJson({'businessUnitId': 'venue'}),
      isSwahili: false,
      managerApprovalsOnly: manager,
      onRefresh: () {},
      onNotify: (_, {isError = false}) {},
      request: server.request,
    )))));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String label) async {
    final target = find.text(label).first;
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  testWidgets(
      'Overview is the default and all cashier activities remain visible',
      (tester) async {
    final server = CashierServer();
    await mount(tester, server);
    expect(find.text('Cashier overview'), findsOneWidget);
    for (final label in [
      'Overview',
      'Waiter cashout',
      'Bills & receipts',
      'Signed accounts',
      'Debt payments',
      'Expenses',
      'My requests',
      'Reports',
      'Close / Settings'
    ]) {
      expect(find.text(label), findsWidgets);
    }
    expect(find.text('Approve'), findsNothing);
    expect(find.textContaining('drawer'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
      'Cashout lists waiter name and amount and accepts optional reference',
      (tester) async {
    final server = CashierServer();
    await mount(tester, server);
    await tap(tester, 'Waiter cashout');
    expect(find.text('Asha'), findsWidgets);
    expect(find.text('80,000'), findsWidgets);
    await tester.enterText(field('Amount received · TSh'), '30000');
    await tap(tester, 'Record payment');
    await tap(tester, 'Confirm');
    expect(server.commands.single['operation'], 'AddPayment');
    expect(server.commands.single['reference'], '');
    expect(server.commands.single['amount'], 30000);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
      'Account debt shows total, supports partial and full balance without reference',
      (tester) async {
    final server = CashierServer();
    await mount(tester, server);
    await tap(tester, 'Debt payments');
    expect(find.text('Total account debt: TSh 100,000'), findsOneWidget);
    await tester.enterText(field('Amount received'), '30000');
    await tester.pump();
    expect(find.text('Balance after payment: TSh 70,000'), findsOneWidget);
    await tap(tester, 'Review & receive payment');
    await tap(tester, 'Confirm');
    expect(server.commands.single['operation'], 'PayDebt');
    expect(server.commands.single['reference'], '');
    expect(find.text('Total account debt: TSh 70,000'), findsOneWidget);
    await tap(tester, 'Pay full balance');
    expect(find.text('Balance after payment: TSh 0'), findsOneWidget);
    await tap(tester, 'Review & receive payment');
    await tap(tester, 'Confirm');
    expect(server.debt, 0);
    expect(find.text('Total account debt: TSh 0'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
      'Signed bill requires actual bill selection and offers existing or new account',
      (tester) async {
    final server = CashierServer();
    await mount(tester, server);
    await tap(tester, 'Waiter cashout');
    await tap(tester, 'Signed bill');
    expect(find.text('Account responsible for debt'), findsOneWidget);
    expect(find.text('ABC Company'), findsOneWidget);
    await tap(tester, 'Submit signed bills for approval');
    expect(server.commands, isEmpty);
    final billCheckbox = find.byType(Checkbox).last;
    await tester.ensureVisible(billCheckbox);
    await tester.tap(billCheckbox);
    await tester.pumpAndSettle();
    await tap(tester, 'Submit signed bills for approval');
    expect(server.commands.single['operation'], 'SignBills');
    expect(server.commands.single['orderIds'], ['bill']);
    expect(server.commands.single['accountId'], 'account');
    expect(tester.takeException(), isNull);
  });
  testWidgets(
      'Cashier requests cannot approve and reports offer all output formats',
      (tester) async {
    final server = CashierServer();
    await mount(tester, server);
    await tap(tester, 'My requests');
    expect(find.text('Approve'), findsNothing);
    expect(find.text('Reject'), findsNothing);
    expect(find.textContaining('Approval and rejection belong to managers'),
        findsOneWidget);
    await tap(tester, 'Reports');
    for (final label in ['PDF', 'Excel', 'Print 80 mm', 'Summary']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });
  testWidgets('Overview, cashout and debt payment fit a phone width',
      (tester) async {
    final server = CashierServer();
    await mount(tester, server, width: 390);
    expect(tester.takeException(), isNull);
    await tap(tester, 'Waiter cashout');
    expect(tester.takeException(), isNull);
    await tap(tester, 'Debt payments');
    expect(tester.takeException(), isNull);
  });
  testWidgets(
      'Offline-first workspace shows pending sync badge, localPending entries and conflicts cleanly',
      (tester) async {
    final server = CashierServer();
    Future<Map<String, dynamic>> offlineRequest(
        String action, Map<String, dynamic> body) async {
      final base = await server.request(action, body);
      if (action == 'cashier/workspace') {
        base['localSync'] = {
          'localFirst': true,
          'pendingCount': 2,
          'conflicts': [
            {'id': 'c1', 'error': 'Waiter balance changed on office server.'}
          ],
          'state': 'review',
        };
        base['receipts'] = [
          {
            'id': 'r1',
            'kind': 'WaiterPayment',
            'method': 'Cash',
            'waiterId': 'waiter',
            'waiterName': 'Asha',
            'amount': 30000,
            'localPending': true,
            'createdAt': DateTime.now().toIso8601String(),
          }
        ];
      }
      return base;
    }

    await tester.binding.setSurfaceSize(const Size(390, 1800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: CashierWorkspace(
            snapshot: BarWorkspaceSnapshot.fromJson({'businessUnitId': 'venue'}),
            isSwahili: false,
            onRefresh: () {},
            onNotify: (_, {isError = false}) {},
            request: offlineRequest,
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Sync review (1)'), findsOneWidget);
    expect(find.textContaining('Waiter balance changed on office server.'),
        findsOneWidget);
    expect(find.textContaining('Saved locally'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tap(tester, 'Waiter cashout');
    expect(find.text('Pending sync'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('All 8 Cashier Reports build Summary and Detailed cleanly with context-aware filters',
      (tester) async {
    final now = DateTime.now();
    final sample = {
      'actor': {'id': 'cashier', 'fullName': 'Rehema', 'isManager': false},
      'waiters': [
        {'id': 'w1', 'name': 'Asha', 'total': 1080000, 'remaining': 660000},
      ],
      'bills': [
        {
          'id': 'b1',
          'number': '#1042',
          'waiterId': 'w1',
          'waiterName': 'Asha',
          'table': 'T1',
          'total': 50000,
          'remaining': 50000,
          'pendingSigned': false,
          'createdAt': now.toIso8601String(),
        }
      ],
      'accounts': [
        {
          'id': 'a1',
          'name': 'ABC Company',
          'total': 70000,
          'bills': [
            {'id': 'c1', 'number': '#0990', 'original': 100000, 'remaining': 70000, 'writtenOff': 0}
          ]
        }
      ],
      'receipts': [
        {
          'id': 'r1',
          'kind': 'WaiterPayment',
          'method': 'Cash',
          'waiterId': 'w1',
          'waiterName': 'Asha',
          'amount': 300000,
          'createdAt': now.toIso8601String(),
        },
        {
          'id': 'r2',
          'kind': 'WaiterPayment',
          'method': 'M-Pesa',
          'waiterId': 'w1',
          'waiterName': 'Asha',
          'amount': 120000,
          'reference': 'MPX78214',
          'createdAt': now.toIso8601String(),
        },
        {
          'id': 'r3',
          'kind': 'DebtPayment',
          'method': 'Cash',
          'accountId': 'a1',
          'accountName': 'ABC Company',
          'amount': 30000,
          'createdAt': now.toIso8601String(),
        },
      ],
      'requests': [
        {
          'id': 'req1',
          'type': 'Expense',
          'amount': 20000,
          'reason': 'Ice delivery',
          'requestedByName': 'Rehema',
          'status': 'Approved',
          'decidedByName': 'Daniel',
          'createdAt': now.toIso8601String(),
        },
        {
          'id': 'req2',
          'type': 'Difference',
          'submissionId': 'sub1',
          'amount': 10000,
          'reason': 'Fedha hazikutosha',
          'status': 'Pending',
          'createdAt': now.toIso8601String(),
        },
      ],
      'submissions': [
        {
          'id': 'sub1',
          'waiterId': 'w1',
          'waiterName': 'Asha',
          'difference': 10000,
          'status': 'PendingReview',
          'createdAt': now.toIso8601String(),
        }
      ],
    };

    expect(CashierReports.keys.length, 8);
    for (final key in CashierReports.keys) {
      for (final detailed in [false, true]) {
        final ds = CashierReports.build(
          data: sample,
          reportKey: key,
          detailed: detailed,
          from: now,
          to: now,
          sw: false,
        );
        expect(ds.headers, isNotEmpty);
        expect(ds.note, isNotEmpty);
        expect(ds.rows, isNotEmpty);
      }
    }

    // Shift summary separates waiter funds + debt payments (450,000) and does NOT deduct unpaid approved expense (20,000)
    final shift = CashierReports.build(
      data: sample,
      reportKey: 'shift_summary',
      detailed: false,
      from: now,
      to: now,
      sw: false,
    );
    expect(shift.rows.any((r) => r[0] == 'Total funds received' && r[1] == '450,000'), isTrue);
    expect(shift.rows.any((r) => r[0] == 'Funds received less paid expenses' && r[1] == '450,000'), isTrue);

    // Mount UI and verify Reports tab shows Shift summary + Show report + pagination
    final server = CashierServer();
    await mount(tester, server);
    await tap(tester, 'Reports');
    expect(find.text('Shift summary'), findsWidgets);
    expect(find.text('Show report'), findsOneWidget);
    expect(find.text('Previous'), findsOneWidget);
    expect(find.text('Next'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Default bar staff accounts (Owner to Waiter) show role labels and filter cleanly', (tester) async {
    final server = _StaffAccountsCashierServer();
    await mount(tester, server);

    await tap(tester, 'Signed accounts');
    expect(find.text('Boss Owner'), findsWidgets);
    expect(find.text('Owner'), findsWidgets);
    expect(find.text('Daniel Mgr'), findsWidgets);
    expect(find.text('Manager'), findsWidgets);
    expect(find.text('Asha Waiter'), findsWidgets);
    expect(find.text('Waiter'), findsWidgets);
    expect(find.text('ABC Company'), findsWidgets);

    // Filter to Bar Staff only -> hides external company
    await tap(tester, 'Bar Staff');
    expect(find.text('Boss Owner'), findsWidgets);
    expect(find.text('ABC Company'), findsNothing);

    // Filter to With debt -> shows only ABC Company & Boss Owner (who has debt 25,000)
    await tap(tester, 'With debt');
    expect(find.text('Boss Owner'), findsWidgets);
    expect(find.text('ABC Company'), findsWidgets);
    expect(find.text('Asha Waiter'), findsNothing);

    // Search by name/role
    await tap(tester, 'All');
    await tester.enterText(find.byType(TextField).last, 'Daniel');
    await tester.pumpAndSettle();
    expect(find.text('Daniel Mgr'), findsWidgets);
    expect(find.text('Boss Owner'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

class _StaffAccountsCashierServer extends CashierServer {
  @override
  Map<String, dynamic> workspace() {
    final base = super.workspace();
    base['accounts'] = [
      {'id': 'boss-1', 'name': 'Boss Owner', 'isStaff': true, 'role': 'ExecutiveOwner', 'roleLabel': 'Owner', 'total': 25000, 'bills': []},
      {'id': 'mgr-1', 'name': 'Daniel Mgr', 'isStaff': true, 'role': 'BarOperationsManager', 'roleLabel': 'Manager', 'total': 0, 'bills': []},
      {'id': 'waiter-1', 'name': 'Asha Waiter', 'isStaff': true, 'role': 'WaiterFloorStaff', 'roleLabel': 'Waiter', 'total': 0, 'bills': []},
      {'id': 'account', 'name': 'ABC Company', 'isStaff': false, 'total': debt, 'bills': []},
    ];
    return base;
  }
}
