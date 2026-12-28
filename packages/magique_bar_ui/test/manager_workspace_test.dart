import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_bar_ui/widgets/manager_workspace.dart';
import 'package:magique_bar_ui/widgets/manager_reports.dart';
import 'package:magique_core/core/models/bar_models.dart';

class FakeManagerServer {
  final commands = <Map<String, dynamic>>[];
  final bool isReadOnly;

  FakeManagerServer({this.isReadOnly = false});

  Map<String, dynamic> workspace() {
    final now = DateTime.now().toIso8601String();
    return {
      'actor': {
        'id': isReadOnly ? 'owner-1' : 'mgr-1',
        'fullName': isReadOnly ? 'Director' : 'Daniel',
        'role': isReadOnly ? 'ExecutiveOwner' : 'BarOperationsManager',
        'isReadOnly': isReadOnly,
      },
      'venueName': 'Magical Lounge',
      'locations': [
        {'id': 'MAIN_STORE', 'name': 'Stoo kuu', 'kind': 'MainStore'},
        {'id': 'kit-1', 'name': 'Jikoni', 'kind': 'Kitchen'},
      ],
      'overview': {
        'totalSales': 500000,
        'todaySales': 150000,
        'fundsReceived': 420000,
        'todayFunds': 120000,
        'pendingApprovalsCount': 3,
        'lowStockCount': 1,
        'openBillsCount': 2,
        'staffDebtTotal': 20000,
        'stockValuation': 1200000,
        'salesByDay': [
          {'date': '2026-12-27', 'total': 150000, 'orders': 4}
        ],
        'salesByCategory': [
          {'category': 'Beer', 'total': 100000, 'qty': 20}
        ],
        'topProducts': [
          {'name': 'Safari Lager', 'total': 100000, 'qty': 20}
        ],
        'paymentMix': [
          {'method': 'Cash', 'total': 90000, 'count': 2},
          {'method': 'M-Pesa', 'total': 30000, 'count': 1},
        ],
        'staffPerformance': [
          {'staffId': 'w1', 'name': 'Neema', 'sales': 150000, 'paid': 120000, 'bills': 4}
        ],
      },
      'approvals': [
        {
          'id': 'a-waiter',
          'source': 'Waiter',
          'type': 'VoidItem',
          'reference': 'B001',
          'summary': 'B001 · VoidItem (Safari Lager)',
          'amount': 3500,
          'requestedBy': 'w1',
          'requestedByName': 'Neema',
          'createdAt': now,
          'status': 'Pending',
          'reason': 'Wrong order',
        },
        {
          'id': 'a-cashier',
          'source': 'Cashier',
          'type': 'Difference',
          'reference': 'DIF-01',
          'summary': 'Shortage · Neema',
          'amount': 15000,
          'requestedBy': 'c1',
          'requestedByName': 'Rehema',
          'createdAt': now,
          'status': 'Pending',
          'reason': 'Short cash handover',
          'canChargeStaffDebt': true,
        },
        {
          'id': 'a-own',
          'source': 'Storekeeper',
          'type': 'Damage',
          'reference': 'DMG-01',
          'summary': 'Mayai -6',
          'amount': 2400,
          'requestedBy': isReadOnly ? 'owner-1' : 'mgr-1',
          'requestedByName': 'Daniel',
          'createdAt': now,
          'status': 'Pending',
          'reason': 'Self test',
        },
      ],
      'bills': [
        {
          'id': 'b1',
          'number': 'B001',
          'waiterId': 'w1',
          'waiterName': 'Neema',
          'table': 'T1',
          'status': 'Open',
          'paymentStatus': 'Unpaid',
          'total': 50000,
          'discount': 0,
          'netTotal': 50000,
          'paid': 0,
          'remaining': 50000,
          'createdAt': now,
          'items': [
            {'id': 'i1', 'itemName': 'Safari Lager', 'quantity': 10, 'unitPriceTzs': 5000, 'lineTotalTzs': 50000, 'isVoided': false}
          ],
        }
      ],
      'cashierSummary': {
        'accounts': [
          {'id': 'acc1', 'name': 'ABC Company', 'total': 70000}
        ],
        'receipts': [
          {'id': 'r1', 'kind': 'WaiterPayment', 'method': 'Cash', 'waiterName': 'Neema', 'amount': 90000, 'createdAt': now}
        ],
        'requests': [
          {'id': 'exp1', 'type': 'Expense', 'amount': 20000, 'reason': 'Ice', 'requestedByName': 'Rehema', 'status': 'Approved', 'createdAt': now}
        ],
        'submissions': [],
      },
      'storeSummary': {
        'products': [
          {
            'id': 'p1',
            'code': 'P0001',
            'name': 'Safari Lager',
            'category': 'Beer',
            'baseUnit': 'Bottle',
            'costPriceTzs': 2500,
            'priceTzs': 3500,
            'minReorderPoint': 24,
            'mainStoreUnits': 10,
            'frontBarUnits': 20,
            'totalUnits': 30,
            'locationBalances': {'MAIN_STORE': 10, 'kit-1': 0},
          }
        ],
        'movements': [
          {'id': 'm1', 'barProductId': 'p1', 'productName': 'Safari Lager', 'movementType': 'TransferToFrontBar', 'deltaMainStoreUnits': -24, 'deltaFrontBarUnits': 24, 'referenceCode': 'TRF-1', 'createdAt': now}
        ],
        'expiryBatches': [],
        'priceChanges': [],
      },
      'staffRoster': [
        {
          'id': 'w1',
          'employeeCode': 'EMP-01',
          'fullName': 'Neema',
          'role': 'WaiterFloorStaff',
          'accountStatus': 'Active',
          'isLocked': false,
          'isBarDutyBlocked': false,
          'shiftStatus': 'Active',
          'openBills': 1,
          'todaySales': 150000,
          'staffDebtBalance': 20000,
        }
      ],
      'staffDebts': [
        {
          'id': 'sd1',
          'number': 'SD-20261228-001',
          'staffId': 'w1',
          'staffName': 'Neema',
          'sourceType': 'CashierShortage',
          'originalAmountTzs': 20000,
          'paidAmountTzs': 0,
          'writtenOffAmountTzs': 0,
          'remainingAmountTzs': 20000,
          'status': 'Open',
          'entries': [
            {'id': 'e1', 'kind': 'Charge', 'amountTzs': 20000, 'reason': 'Shortage', 'createdAt': now}
          ],
        }
      ],
      'audit': [
        {'source': 'Manager', 'actorName': 'Daniel', 'action': 'View', 'summary': 'Opened workspace', 'createdAt': now}
      ],
      'snapshotAt': now,
    };
  }

  Future<Map<String, dynamic>> request(String action, Map<String, dynamic> body) async {
    if (action == 'manager/workspace') return workspace();
    commands.add(Map.of(body));
    return {'success': true};
  }
}

void main() {
  Future<void> mount(WidgetTester tester, FakeManagerServer server, {double width = 1400}) async {
    await tester.binding.setSurfaceSize(Size(width, 1800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: ManagerWorkspace(
            snapshot: BarWorkspaceSnapshot.fromJson({'businessUnitId': 'venue-1'}),
            isSwahili: false,
            readOnly: server.isReadOnly,
            onRefresh: () {},
            onNotify: (_, {isError = false}) {},
            request: server.request,
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String label) async {
    final target = find.text(label).first;
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  testWidgets('Overview opens by default with all 6 tabs, 4 KPIs and 5 BI charts', (tester) async {
    await mount(tester, FakeManagerServer());
    expect(find.text('Business Overview'), findsOneWidget);
    for (final tab in ['Overview', 'Approvals (3)', 'Operations', 'Stock oversight', 'Reports & Audit', 'Staff & Shifts']) {
      expect(find.text(tab), findsWidgets);
    }
    expect(find.text('1. Daily sales trend'), findsOneWidget);
    expect(find.text('5. Staff sales performance'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Approvals inbox reviews Cashier shortage with Staff Debt checkbox and blocks self-approval', (tester) async {
    await mount(tester, FakeManagerServer());
    await tapText(tester, 'Approvals (3)');
    expect(find.text('DIF-01'), findsOneWidget);
    expect(find.text('B001'), findsOneWidget);

    // Review cashier shortage -> shows staff debt option
    final reviewBtns = find.text('Review');
    await tester.ensureVisible(reviewBtns.at(1));
    await tester.tap(reviewBtns.at(1));
    await tester.pumpAndSettle();
    expect(find.textContaining('Staff Debt Ledger'), findsOneWidget);

    // Review own request -> blocked
    await tester.ensureVisible(reviewBtns.at(2));
    await tester.tap(reviewBtns.at(2));
    await tester.pumpAndSettle();
    expect(find.text('You cannot approve your own request.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Operations, Stock oversight, Reports (7 types) and Staff & Shifts render cleanly', (tester) async {
    final server = FakeManagerServer();
    await mount(tester, server);

    await tapText(tester, 'Operations');
    expect(find.text('Bills & orders'), findsOneWidget);
    expect(find.text('Cashier & accounts'), findsOneWidget);
    expect(find.text('Expenses oversight'), findsOneWidget);
    await tapText(tester, 'Details');
    expect(find.text('Reprint bill'), findsOneWidget);
    expect(find.text('Void item'), findsOneWidget);

    await tapText(tester, 'Stock oversight');
    expect(find.text('Balances & low stock'), findsOneWidget);
    expect(find.text('Valuation & expiry'), findsOneWidget);

    await tapText(tester, 'Reports & Audit');
    expect(find.text('Show report'), findsOneWidget);
    expect(find.text('PDF'), findsOneWidget);
    expect(find.text('Excel'), findsOneWidget);
    expect(find.text('Print 80 mm'), findsOneWidget);
    expect(find.text('Print A4'), findsOneWidget);

    // Verify all 7 report keys build both Summary and Detailed
    final sample = server.workspace();
    expect(ManagerReports.keys.length, 7);
    for (final k in ManagerReports.keys) {
      for (final d in [false, true]) {
        final ds = ManagerReports.build(
          data: sample,
          reportKey: k,
          detailed: d,
          from: DateTime.now().subtract(const Duration(days: 1)),
          to: DateTime.now(),
          sw: false,
        );
        expect(ds.headers, isNotEmpty);
        expect(ds.rows, isNotEmpty);
      }
    }

    await tapText(tester, 'Staff & Shifts');
    expect(find.text('Automatic shifts'), findsOneWidget);
    expect(find.text('Staff accounts'), findsOneWidget);
    expect(find.text('Staff debts'), findsOneWidget);
    await tapText(tester, 'Staff debts');
    expect(find.text('+ Record staff debt'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Read-only Owner mode shows oversight banner and hides operational mutation controls', (tester) async {
    await mount(tester, FakeManagerServer(isReadOnly: true));
    expect(find.textContaining('Read-only oversight mode'), findsOneWidget);
    await tapText(tester, 'Staff & Shifts');
    expect(find.text('Extend shift'), findsNothing);
    await tapText(tester, 'Staff debts');
    expect(find.text('+ Record staff debt'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
