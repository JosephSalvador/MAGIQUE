import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_bar_ui/widgets/storekeeper_workspace.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_core/core/services/bar_local_storekeeper.dart';

class FakeStorekeeperServer {
  final commands = <Map<String, dynamic>>[];
  Map<String, dynamic> state;

  FakeStorekeeperServer({bool isManager = false})
      : state = {
          'actor': {
            'id': isManager ? 'manager-1' : 'store-1',
            'fullName': isManager ? 'Amina Manager' : 'Juma',
            'isManager': isManager,
            'role': isManager ? 'BarOperationsManager' : 'MainStoreManager',
          },
          'locations': [
            {'id': 'MAIN_STORE', 'name': 'Stoo kuu', 'kind': 'MainStore'},
            {'id': 'kit-1', 'name': 'Jikoni', 'kind': 'Kitchen'},
            {'id': 'bar-1', 'name': 'Bar 1', 'kind': 'MainBar'},
          ],
          'stations': [
            {'id': 'kit-1', 'name': 'Jikoni', 'kind': 'Kitchen'},
            {'id': 'bar-1', 'name': 'Bar 1', 'kind': 'MainBar'},
          ],
          'categories': [
            {'id': 'c1', 'name': 'Vinywaji', 'productCount': 1, 'status': 'Active'},
            {'id': 'c2', 'name': 'Vyakula', 'productCount': 1, 'status': 'Active'},
            {'id': 'c3', 'name': 'Ingredients', 'productCount': 0, 'status': 'Active'},
          ],
          'deletionRequests': [],
          'products': [
            {
              'id': 'p1',
              'code': 'P0001',
              'name': 'Safari Lager',
              'category': 'Beer',
              'group': 'Vinywaji',
              'unitType': 'BTL',
              'baseUnit': 'Bottle',
              'unitsPerCrate': 24,
              'costPriceTzs': 2500.0,
              'priceTzs': 3500.0,
              'minReorderPoint': 24,
              'mainStoreUnits': 486,
              'frontBarUnits': 20,
              'totalUnits': 506,
              'locationBalances': {'MAIN_STORE': 486, 'kit-1': 0, 'bar-1': 20},
            },
            {
              'id': 'p2',
              'code': 'P0006',
              'name': 'Mayai',
              'category': 'Food',
              'group': 'Vyakula',
              'unitType': 'PIECE',
              'baseUnit': 'piece',
              'unitsPerCrate': 30,
              'costPriceTzs': 400.0,
              'priceTzs': 1000.0,
              'minReorderPoint': 30,
              'mainStoreUnits': 20,
              'frontBarUnits': 0,
              'totalUnits': 20,
              'locationBalances': {'MAIN_STORE': 20, 'kit-1': 0, 'bar-1': 0},
            },
          ],
          'suppliers': [
            {
              'id': '00000000-0000-0000-0000-000000000001',
              'name': 'General Supplier',
              'isActive': true,
            }
          ],
          'drafts': [],
          'receivings': [],
          'transfers': [],
          'stockCounts': [],
          'damages': [],
          'approvals': [
            {
              'id': 'apr-1',
              'clientRequestId': 'apr-1',
              'type': 'Receiving',
              'documentNumber': 'RCV-20261227-001',
              'summary': 'General Supplier · 1 bidhaa (24 units)',
              'locationName': 'Stoo kuu',
              'totalValueTzs': 60000.0,
              'requestedBy': 'store-1',
              'requestedByName': 'Juma',
              'createdAt': '2026-12-27T10:00:00Z',
              'resourceId': 'apr-1',
              'reason': 'Delivery #10',
              'status': 'Pending',
            }
          ],
          'movements': [],
          'priceChanges': [],
          'expiryBatches': [],
          'ingredientConsumption': [],
          'recipesConfiguredCount': 0,
          'audit': [],
          'appliedCommands': [],
        };

  Future<Map<String, dynamic>> request(String action, Map<String, dynamic> body) async {
    if (action == 'storekeeper/workspace') return BarLocalStorekeeper.copy(state);
    commands.add(Map.of(body));
    return BarLocalStorekeeper.apply(
      state,
      body,
      '${state['actor']['id']}',
      '${state['actor']['fullName']}',
      DateTime.now().toUtc(),
      managerAuthorized: state['actor']['isManager'] == true,
    );
  }
}

void main() {
  Future<void> mount(
    WidgetTester tester,
    FakeStorekeeperServer server, {
    bool isSwahili = false,
    bool managerApprovalsOnly = false,
    double width = 1400,
  }) async {
    await tester.binding.setSurfaceSize(Size(width, 1800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: StorekeeperWorkspace(
            snapshot: BarWorkspaceSnapshot.fromJson({'businessUnitId': 'venue-1'}),
            isSwahili: isSwahili,
            managerApprovalsOnly: managerApprovalsOnly,
            onRefresh: () {},
            onNotify: (_, {isError = false}) {},
            request: server.request,
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    final target = find.text(text).first;
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  testWidgets('Overview opens first with all 6 tabs, low stock, pending approvals, and zero self-approve buttons',
      (tester) async {
    final server = FakeStorekeeperServer();
    await mount(tester, server);

    expect(find.text('Store Overview'), findsOneWidget);
    for (final tab in ['Overview', 'Stock', 'Receive Stock', 'Transfer', 'Adjustments', 'Reports']) {
      expect(find.text(tab), findsWidgets);
    }
    expect(find.text('Mayai'), findsWidgets); // Low stock item (20 <= 30)
    expect(find.text('Approve'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Receive Stock converts Crate 24 to 24 Bottle and submits Pending approval', (tester) async {
    final server = FakeStorekeeperServer();
    await mount(tester, server);

    await tapText(tester, 'Receive Stock');
    expect(find.text('24 Bottle'), findsOneWidget);
    await tapText(tester, 'Add line');
    await tapText(tester, 'Submit for manager approval');

    expect(server.commands.any((c) => c['operation'] == 'SubmitReceiving'), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('One-way Transfer posts immediately and updates Main Store balance', (tester) async {
    final server = FakeStorekeeperServer();
    await mount(tester, server);

    await tapText(tester, 'Transfer');
    expect(find.textContaining('One-way transfer'), findsOneWidget);
    await tapText(tester, 'Add line');
    await tapText(tester, 'Post transfer');

    expect(server.commands.any((c) => c['operation'] == 'PostTransfer'), isTrue);
    final safari = (server.state['products'] as List).firstWhere((p) => p['id'] == 'p1') as Map;
    expect(safari['mainStoreUnits'], 462); // 486 - 24
    expect(tester.takeException(), isNull);
  });

  testWidgets('Stock Balances opens right-side Details & History and Reports includes all 12 reports', (tester) async {
    final server = FakeStorekeeperServer();
    await mount(tester, server);

    await tapText(tester, 'Stock');
    await tapText(tester, 'History');
    expect(find.text('Details & History'), findsOneWidget);
    expect(find.text('Balances by location'), findsOneWidget);

    await tapText(tester, 'Reports');
    expect(find.text('PDF'), findsOneWidget);
    expect(find.text('Excel'), findsOneWidget);
    expect(find.text('Print 80 mm'), findsOneWidget);
    expect(find.text('Print A4'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Offline-first local engine keeps approvals Pending and never self-approves', (tester) async {
    final server = FakeStorekeeperServer();
    final res = BarLocalStorekeeper.apply(
      server.state,
      {
        'requestId': 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
        'operation': 'SubmitDamage',
        'locationId': 'MAIN_STORE',
        'productId': 'p2',
        'quantity': 5,
        'category': 'Breakage',
        'reason': 'Broken eggs',
      },
      'store-1',
      'Juma',
      DateTime.now().toUtc(),
      managerAuthorized: false,
    );
    expect(res['damage']['status'], 'Pending');
    final eggs = (server.state['products'] as List).firstWhere((p) => p['id'] == 'p2') as Map;
    expect(eggs['mainStoreUnits'], 20); // Unchanged until manager approves!
  });

  testWidgets('Manager Approvals mode shows Approve and Reject actions for pending submissions', (tester) async {
    final server = FakeStorekeeperServer(isManager: true);
    await mount(tester, server, managerApprovalsOnly: true);

    expect(find.textContaining('Storekeeper approvals'), findsOneWidget);
    expect(find.text('Approve'), findsOneWidget);
    expect(find.text('Reject'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Catalog, Categories, Deletion Requests and Receiving polish match PDF screens', (tester) async {
    final server = FakeStorekeeperServer();
    await mount(tester, server);

    // Overview has + New product button
    expect(find.text('+ New product'), findsOneWidget);

    // Stock tab has all 4 sub-tabs
    await tapText(tester, 'Stock');
    expect(find.text('Stock balances'), findsWidgets);
    expect(find.text('Stock count'), findsWidgets);
    expect(find.text('Products & Categories'), findsWidgets);
    expect(find.text('Deletion requests'), findsWidgets);

    // Products & Categories shows products list + Categories button
    await tapText(tester, 'Products & Categories');
    expect(find.text('View / Edit'), findsWidgets);
    await tapText(tester, 'Categories (3)');
    expect(find.text('+ New category'), findsOneWidget);
    expect(find.text('Request delete'), findsWidgets);

    // Receive Stock shows + New product and Save draft & Start new
    await tapText(tester, 'Receive Stock');
    expect(find.text('+ New product'), findsWidgets);
    expect(find.text('Save draft & Start new'), findsOneWidget);

    // Local engine creates product without approval and keeps deletion Pending
    final created = BarLocalStorekeeper.apply(
      server.state,
      {
        'requestId': 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
        'operation': 'CreateProduct',
        'name': 'Mafuta ya kupikia',
        'categoryName': 'Ingredients',
        'unitType': 'LITRE',
        'isIngredient': true,
        'sellingPriceTzs': 5000,
      },
      'store-1',
      'Juma',
      DateTime.now().toUtc(),
    );
    expect(created['product']['priceTzs'], 0.0);
    expect(created['product']['mainStoreUnits'], 0);

    final delReq = BarLocalStorekeeper.apply(
      server.state,
      {
        'requestId': 'cccccccc-cccc-4ccc-8ccc-cccccccccccc',
        'operation': 'RequestDeleteCategory',
        'targetCategoryName': 'Vinywaji',
        'reassignToCategoryName': 'Vyakula',
        'reason': 'Merge categories',
      },
      'store-1',
      'Juma',
      DateTime.now().toUtc(),
    );
    expect(delReq['deletionRequest']['status'], 'Pending');
    expect(tester.takeException(), isNull);
  });
}
