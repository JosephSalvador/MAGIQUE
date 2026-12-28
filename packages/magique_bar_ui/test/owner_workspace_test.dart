import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_bar_ui/widgets/owner_workspace.dart';
import 'package:magique_bar_ui/widgets/owner_reports.dart';
import 'package:magique_core/core/models/bar_models.dart';

class FakeOwnerServer {
  final commands = <Map<String, dynamic>>[];

  Map<String, dynamic> workspace() {
    final now = DateTime.now().toIso8601String();
    return {
      'actor': {'id': 'owner-1', 'fullName': 'Group Owner', 'role': 'ExecutiveOwner'},
      'branches': [
        {
          'id': 'b1',
          'code': 'MQ-DAR',
          'name': 'Magical Lounge Dar',
          'officeLocation': 'Dar es Salaam',
          'isActive': true,
          'sales': 500000,
          'fundsReceived': 420000,
          'openBills': 2,
          'stockValuation': 1200000,
          'lowStockCount': 1,
          'pendingApprovals': 2,
          'customerDebtTotal': 80000,
          'staffDebtTotal': 15000,
          'lastActivityUtc': now,
          'freshnessStatus': 'Live',
        },
        {
          'id': 'b2',
          'code': 'MQ-DOD',
          'name': 'Magique Garden Dodoma',
          'officeLocation': 'Dodoma',
          'isActive': true,
          'sales': 300000,
          'fundsReceived': 250000,
          'openBills': 1,
          'stockValuation': 800000,
          'lowStockCount': 0,
          'pendingApprovals': 1,
          'customerDebtTotal': 20000,
          'staffDebtTotal': 0,
          'lastActivityUtc': now,
          'freshnessStatus': 'Stale',
        },
      ],
      'allBranches': [
        {'id': 'b1', 'code': 'MQ-DAR', 'name': 'Magical Lounge Dar', 'officeLocation': 'Dar es Salaam', 'isActive': true},
        {'id': 'b2', 'code': 'MQ-DOD', 'name': 'Magique Garden Dodoma', 'officeLocation': 'Dodoma', 'isActive': true},
      ],
      'overview': {
        'totalSales': 800000,
        'fundsReceived': 670000,
        'customerDebtTotal': 100000,
        'staffDebtTotal': 15000,
        'stockValuation': 2000000,
        'lowStockCount': 1,
        'ownerAlertsCount': 1,
        'pendingManagerApprovals': 3,
        'salesTrend': [{'date': '2026-12-27', 'sales': 800000, 'orders': 12}],
        'branchComparison': [
          {'branchId': 'b1', 'branchName': 'Magical Lounge Dar', 'sales': 500000, 'fundsReceived': 420000},
          {'branchId': 'b2', 'branchName': 'Magique Garden Dodoma', 'sales': 300000, 'fundsReceived': 250000},
        ],
        'shiftComparison': [{'shift': 'Evening/Night (18:00-05:59)', 'sales': 800000, 'orders': 12}],
        'categoryMix': [{'category': 'Beer', 'sales': 500000, 'qty': 100}],
        'hourlySales': [{'hour': 20, 'label': '20:00', 'sales': 400000, 'orders': 6}],
      },
      'ownerAlerts': [
        {'id': 'al-1', 'severity': 'Critical', 'kind': 'HighShortage', 'title': 'Cashier shortage alert', 'branchName': 'Magical Lounge Dar', 'summary': 'Short 15,000', 'amount': 15000, 'createdAt': now}
      ],
      'performance': {
        'periods': [{'label': 'Today', 'sales': 800000, 'orders': 12}],
        'shifts': [{'shift': 'Evening/Night (18:00-05:59)', 'sales': 800000, 'orders': 12}],
        'products': [{'name': 'Safari Lager', 'category': 'Beer', 'branchName': 'Magical Lounge Dar', 'qtySold': 100, 'revenue': 500000, 'costRecorded': 2500, 'estimatedGrossProfit': 250000, 'hasCompleteCost': true}],
        'grossProfit': {'totalRevenue': 800000, 'revenueWithCost': 500000, 'estimatedCostOfGoods': 250000, 'estimatedGrossProfit': 250000, 'grossMarginPct': 50.0, 'itemsWithCostCount': 1, 'itemsMissingCostCount': 1, 'readinessPct': 50.0},
      },
      'moneyAndDebts': {
        'collections': [{'branchName': 'Magical Lounge Dar', 'waiterName': 'Neema', 'method': 'Cash', 'amount': 420000, 'reference': ''}],
        'customerDebts': [{'branchName': 'Magical Lounge Dar', 'accountName': 'ABC Company', 'billCount': 1, 'originalTotal': 100000, 'writtenOffTotal': 0, 'remainingTotal': 100000, 'bills': []}],
        'staffDebts': [{'branchName': 'Magical Lounge Dar', 'number': 'SD-001', 'staffName': 'Peter', 'sourceType': 'CashierShortage', 'originalAmountTzs': 15000, 'paidAmountTzs': 0, 'remainingAmountTzs': 15000, 'status': 'Open', 'entries': []}],
        'debtPayments': [{'branchName': 'Magical Lounge Dar', 'accountName': 'ABC Company', 'method': 'M-Pesa', 'amount': 30000}],
        'expenses': [{'branchName': 'Magical Lounge Dar', 'reason': 'Ice', 'requestedByName': 'Rehema', 'amount': 20000, 'status': 'Approved'}],
        'shortagesExcesses': [{'branchName': 'Magical Lounge Dar', 'waiterName': 'Peter', 'kind': 'Shortage', 'difference': 15000, 'reason': 'Short cash', 'approvalStatus': 'Approved', 'chargedToStaffDebt': true}],
      },
      'stockAndPurchases': {
        'stockValue': [{'branchName': 'Magical Lounge Dar', 'code': 'P01', 'name': 'Safari Lager', 'baseUnit': 'Bottle', 'mainStoreUnits': 100, 'frontBarUnits': 20, 'totalUnits': 120, 'costPriceTzs': 2500, 'minReorderPoint': 24, 'valuation': 300000}],
        'purchases': [{'branchName': 'Magical Lounge Dar', 'number': 'RCV-01', 'supplierName': 'TBL', 'totalCostTzs': 60000, 'status': 'Approved', 'decidedByName': 'Daniel', 'lines': []}],
        'supplierCosts': [{'productName': 'Safari Lager', 'supplierName': 'TBL', 'previousCostTzs': 2400, 'newCostTzs': 2500}],
        'lowStock': [{'branchName': 'Magical Lounge Dar', 'name': 'Safari Lager', 'baseUnit': 'Bottle', 'mainStoreUnits': 10, 'minReorderPoint': 24}],
        'damagesAndCounts': [{'branchName': 'Magical Lounge Dar', 'number': 'DMG-01', 'kind': 'Damage', 'summary': 'Mayai -6', 'value': 2400, 'reason': 'Broken', 'status': 'Approved', 'decidedByName': 'Daniel'}],
      },
      'managerDecisions': [{'branchName': 'Magical Lounge Dar', 'source': 'Storekeeper', 'reference': 'DMG-01', 'type': 'Damage', 'decidedByName': 'Daniel', 'status': 'Approved', 'decision': 'Verified'}],
      'auditTrail': [{'source': 'Owner', 'branchName': 'Group', 'actorName': 'Group Owner', 'action': 'SavePolicies', 'summary': 'Updated alert threshold', 'createdAt': now}],
      'governance': {
        'users': [{'id': 'u1', 'employeeCode': 'EMP-01', 'fullName': 'Daniel', 'email': 'd@magique.co.tz', 'role': 'BarOperationsManager', 'branchName': 'Magical Lounge Dar', 'accountStatus': 'Active'}],
        'rolesMatrix': [{'roleKey': 'Owner', 'displayName': 'Owner / Managing Director', 'scope': 'All branches', 'allowed': ['Overview'], 'restricted': ['Daily approvals']}],
        'policies': {'lowStockAlertUnits': 12, 'shortageAlertTzs': 10000, 'highExpenseAlertTzs': 100000, 'branchStaleMinutes': 60, 'requirePinForManagerApprovals': true, 'requireReasonForUserDisable': true, 'autoLockIdleMinutes': 15},
        'delegation': {'adminCanManageBranches': false, 'adminCanManageUsers': true, 'adminCanConfigurePrinters': true, 'adminCanViewAudit': true, 'notes': ''},
      },
      'snapshotAt': now,
    };
  }

  Future<Map<String, dynamic>> request(String action, Map<String, dynamic> body) async {
    if (action == 'owner/workspace') return workspace();
    commands.add(Map.of(body));
    if (body['operation'] == 'CreateUser') {
      return {
        'success': true,
        'user': {
          'id': 'u-new',
          'employeeCode': body['employeeCode'],
          'fullName': body['fullName'],
          'role': body['role'],
        },
        'initialPassword': body['initialPassword'] ?? 'Mgq@AB1234',
        'initialPin': body['initialPin'] ?? '4829',
      };
    }
    return {'success': true};
  }
}

void main() {
  Future<void> mount(
    WidgetTester tester,
    FakeOwnerServer server, {
    double width = 1400,
    String? businessUnitId = 'b1',
  }) async {
    await tester.binding.setSurfaceSize(Size(width, 1800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: OwnerWorkspace(
            snapshot: BarWorkspaceSnapshot.fromJson(
              businessUnitId == null ? {} : {'businessUnitId': businessUnitId},
            ),
            isSwahili: false,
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

  testWidgets('Owner Overview opens first with all 6 menus, 5 charts, alerts and Details/History inspector', (tester) async {
    await mount(tester, FakeOwnerServer());
    expect(find.text('Overview - charts and KPIs'), findsOneWidget);
    for (final tab in [
      'Overview',
      'Business performance',
      'Money & debts',
      'Stock & purchases',
      'Reports & Audit',
      'Business settings & access',
    ]) {
      expect(find.text(tab), findsWidgets);
    }
    expect(find.text('1. Sales trend'), findsOneWidget);
    expect(find.text('5. Hourly sales (EAT)'), findsOneWidget);
    expect(find.text('Approve'), findsNothing);

    await tapText(tester, 'Cashier shortage alert');
    expect(find.text('Details'), findsWidgets);
    expect(find.text('History'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('All 6 tabs, 9 Owner Reports (Summary & Detailed), and Governance settings work cleanly', (tester) async {
    final server = FakeOwnerServer();
    await mount(tester, server);

    await tapText(tester, 'Business performance');
    await tapText(tester, 'Gross profit estimate');
    expect(find.textContaining('50.0%'), findsWidgets);

    await tapText(tester, 'Money & debts');
    expect(find.text('Customer debts'), findsWidgets);
    expect(find.text('Staff debts'), findsWidgets);
    expect(find.text('Approve'), findsNothing);

    await tapText(tester, 'Stock & purchases');
    expect(find.text('Purchases'), findsWidgets);
    expect(find.text('Supplier costs'), findsWidgets);

    await tapText(tester, 'Reports & Audit');
    expect(find.text('Reports (9)'), findsOneWidget);
    expect(find.text('PDF'), findsOneWidget);
    expect(find.text('Excel'), findsOneWidget);
    expect(find.text('Print A4'), findsOneWidget);
    expect(find.text('Print 80 mm'), findsOneWidget);

    // Verify all 9 reports build Summary and Detailed datasets
    final sample = server.workspace();
    expect(OwnerReports.keys.length, 9);
    for (final k in OwnerReports.keys) {
      for (final d in [false, true]) {
        final ds = OwnerReports.build(
          data: sample,
          reportKey: k,
          detailed: d,
          branchLabel: 'All branches',
          from: DateTime.now().subtract(const Duration(days: 7)),
          to: DateTime.now(),
          sw: false,
        );
        expect(ds.headers, isNotEmpty);
        expect(ds.rows, isNotEmpty);
      }
    }

    await tapText(tester, 'Business settings & access');
    await tapText(tester, 'Business policies');
    await tapText(tester, 'Save policies');
    expect(server.commands.any((c) => c['operation'] == 'SavePolicies'), isTrue);

    await tapText(tester, 'Delegation');
    await tapText(tester, 'Save delegation');
    expect(server.commands.any((c) => c['operation'] == 'SaveDelegation'), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('OwnerWorkspace loads cleanly with null businessUnitId and displays CreateUser initial credentials', (tester) async {
    final server = FakeOwnerServer();
    await mount(tester, server, businessUnitId: null);
    expect(find.text('Overview - charts and KPIs'), findsOneWidget);

    await tapText(tester, 'Business settings & access');
    await tapText(tester, 'Users');
    await tapText(tester, '+ New user');
    await tester.enterText(find.widgetWithText(TextField, 'EMP-099'), 'EMP-200');
    await tester.enterText(find.widgetWithText(TextField, 'Full name'), 'Juma Ali');
    await tester.enterText(find.widgetWithText(TextField, 'name@magique.co.tz'), 'juma@magique.co.tz');
    await tapText(tester, 'Save');

    expect(server.commands.any((c) => c['operation'] == 'CreateUser'), isTrue);
    expect(find.text('Initial sign-in credentials'), findsOneWidget);
    expect(find.textContaining('Mgq@AB1234'), findsOneWidget);
    expect(find.textContaining('4829'), findsOneWidget);
    await tapText(tester, 'Done');
    expect(tester.takeException(), isNull);
  });
}
