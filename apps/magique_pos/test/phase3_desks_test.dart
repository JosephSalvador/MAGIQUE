import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_bar_ui/magique_bar_ui.dart';
import 'package:magique_bar_ui/widgets/product_catalog_workspace.dart';
import 'package:magique_bar_ui/widgets/stock_emergency_control.dart';
import 'package:magique_bar_ui/widgets/stock_manager_workspace.dart';
import 'package:magique_core/magique_core.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences/shared_preferences.dart';

BarWorkspaceSnapshot _fixture() => BarWorkspaceSnapshot.fromJson({
      'businessUnitId': 'venue-1',
      'stations': [
        {
          'id': 'bar-1',
          'name': 'Main Bar',
          'code': 'BAR1',
          'businessUnitId': 'venue-1',
          'stationType': 'LocalBeerAndSoda',
          'tracksStock': true,
        }
      ],
      'products': [
        {
          'id': 'p1',
          'businessUnitId': 'venue-1',
          'defaultStationId': 'bar-1',
          'name': 'Castle Lite 350ml',
          'code': 'MGL-0020',
          'category': 'BEERS LOCAL',
          'unitType': 'BTL',
          'mainStoreUnits': 240,
          'counterSealedUnits': 48,
          'costPriceTzs': 1650,
          'priceTzs': 2500,
          'stationBalances': [
            {'stationId': 'bar-1', 'sealedUnits': 48}
          ]
        }
      ],
      'activeOrders': [
        {
          'id': 'ord-1',
          'orderNumber': '#101',
          'tableOrTabLabel': 'VIP-01',
          'waiterName': 'Anna',
          'status': 'Open',
          'paymentStatus': 'Unpaid',
          'totalAmountTzs': 10000,
          'paidAmountTzs': 0,
          'balanceDueTzs': 10000,
          'items': [
            {
              'id': 'it-1',
              'itemName': 'Castle Lite 350ml',
              'stationName': 'Main Bar',
              'quantity': 4,
              'unitPriceTzs': 2500,
              'lineTotalTzs': 10000,
            }
          ]
        }
      ],
      'grnReceipts': [
        {
          'id': 'grn-1',
          'grnNumber': 'GRN-231',
          'productName': 'Castle Lite 350ml',
          'supplierName': 'TBL Direct',
          'totalUnits': 24,
          'totalCostTzs': 39600,
          'status': 'Pending',
        }
      ],
    });

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('MagiqueCashierDesk renders all 6 horizontal tabs without left sidebar', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1440, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: MagiqueCashierDesk(
          snapshot: _fixture(),
          isSwahili: false,
          onRefresh: () {},
          onNotify: (_, {isError = false}) {},
        ),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Live Overview'), findsOneWidget);
    expect(find.textContaining('Pending Bills'), findsWidgets);
    expect(find.text('Billing & Checkout'), findsOneWidget);
    expect(find.textContaining('Closed & Signed'), findsWidgets);
    expect(find.text('Customer Prepaids'), findsOneWidget);
    expect(find.text('Attendant Sales & Close Shift'), findsOneWidget);

    await tester.tap(find.text('Billing & Checkout'));
    await tester.pumpAndSettle();
    expect(find.text('Discount Manager'), findsOneWidget);
    expect(find.text('Collect Payment'), findsOneWidget);
    expect(find.byTooltip('Replace Item'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('StockManagerWorkspace renders all 6 modern tabs', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1440, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: StockManagerWorkspace(
            snapshot: _fixture(),
            sw: false,
            refresh: () async {},
            notify: (_, {isError = false}) {},
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Stock Sheet'), findsOneWidget);
    expect(find.text('Receive Stock (GRN)'), findsOneWidget);
    expect(find.text('Transfers'), findsOneWidget);
    expect(find.text('Spoilages'), findsOneWidget);
    expect(find.text('Sales Swap'), findsOneWidget);
    expect(find.text('Catalog & Counts'), findsOneWidget);

    // Modern redesigned Stock Sheet includes 5 KPI cards & Finish & Submit Count
    expect(find.text('Finish & Submit Count'), findsOneWidget);
    expect(find.text('Opening Value'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('StockManagerWorkspace separates GRN approval between Manager and Storekeeper', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1440, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    // Manager sees Approve (PIN) / Reject
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: StockManagerWorkspace(
            snapshot: _fixture(),
            sw: false,
            canApproveStock: true,
            refresh: () async {},
            notify: (_, {isError = false}) {},
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Receive Stock (GRN)'));
    await tester.pumpAndSettle();
    expect(find.text('Pending GRNs Awaiting Approval'), findsOneWidget);
    expect(find.text('Approve (PIN)'), findsOneWidget);
    expect(find.text('Reject'), findsOneWidget);

    // Storekeeper sees Pending Manager Approval pill only
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: StockManagerWorkspace(
            snapshot: _fixture(),
            sw: false,
            canApproveStock: false,
            refresh: () async {},
            notify: (_, {isError = false}) {},
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Pending GRNs Awaiting Approval'), findsOneWidget);
    expect(find.text('Pending Manager Approval'), findsOneWidget);
    expect(find.text('Approve (PIN)'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('MagiqueReportsCenter respects allowedTabs scoping', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1440, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: MagiqueReportsCenter(
          snapshot: _fixture(),
          isSwahili: false,
          allowedTabs: const [1, 2, 3],
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Sales & Item Profit'), findsNothing);
    expect(find.text('Purchases (GRN) & Suppliers'), findsOneWidget);
    expect(find.text('Transfers & Stock Value'), findsOneWidget);
    expect(find.text('Spoilages & Cancellations'), findsOneWidget);
    expect(find.text('Signed Debts & Activity Log'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('StockEmergencyControl hides badge when no active override exists', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: StockEmergencyControl(
          unit: 'venue-1',
          until: null,
          canManage: true,
          sw: false,
          offline: false,
          refresh: () async {},
        ),
      ),
    ));
    expect(find.text('Sales allowed without stock'), findsNothing);
  });

  testWidgets('ProductCatalogWorkspace falls back to snapshot products when catalog API is unavailable', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1440, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: ProductCatalogWorkspace(
            snapshot: _fixture(),
            sw: false,
            refresh: () async {},
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Castle Lite 350ml'), findsOneWidget);
  });

  testWidgets('StockManagerWorkspace shows Manager Approvals title when canApproveStock is true', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1440, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: StockManagerWorkspace(
          snapshot: _fixture(),
          sw: false,
          canApproveStock: true,
          refresh: () async {},
          notify: (_, {isError = false}) {},
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('MANAGER APPROVALS & STOCK'), findsOneWidget);
    expect(find.text('1 Pending'), findsOneWidget);
    expect(find.text('Stock Sheet'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('MagiqueReportsCenter renders all 5 management report tabs', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1440, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: MagiqueReportsCenter(
          snapshot: _fixture(),
          isSwahili: false,
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Sales & Item Profit'), findsOneWidget);
    expect(find.text('Purchases (GRN) & Suppliers'), findsOneWidget);
    expect(find.text('Transfers & Stock Value'), findsOneWidget);
    expect(find.text('Spoilages & Cancellations'), findsOneWidget);
    expect(find.text('Signed Debts & Activity Log'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('AppState multi-role switcher switches active role cleanly', () async {
    await LocalFirstStorageService.initialize();
    final state = AppState(initialLoggedIn: false);
    state.loginWithUserData({
      'id': 'u-multi',
      'fullName': 'Multi Role Manager',
      'role': 'BarOperationsManager',
      'secondaryRoles': ['BarCashier', 'MainStoreManager'],
      'accountStatus': 'Active',
      'scope': 'BusinessUnit',
      'businessUnitId': 'venue-1',
      'businessUnitName': 'Magical Lounge',
    });

    expect(state.hasMultipleRoles, isTrue);
    expect(state.assignedRoles, containsAll(['BarOperationsManager', 'BarCashier', 'MainStoreManager']));
    expect(state.currentRole, UserRole.barOperationsManager);

    state.switchActiveRole('BarCashier');
    expect(state.currentRole, UserRole.barCashier);

    state.switchActiveRole('MainStoreManager');
    expect(state.currentRole, UserRole.mainStoreManager);
  });
}
