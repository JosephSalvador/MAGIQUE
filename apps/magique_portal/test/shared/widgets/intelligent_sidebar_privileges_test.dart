import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ui/shared/widgets/app_sidebar.dart';

void main() {
  group('Intelligent Role-Based Sidebar Privilege Tests', () {
    late AppState state;

    setUp(() {
      state = AppState();
    });

    Widget buildSidebarTest(AppState testState) {
      return MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 280,
            height: 900,
            child: AppSidebar(state: testState, isCollapsed: false),
          ),
        ),
      );
    }

    testWidgets('Employee / Requester only sees My Equipment and Store Catalog in Asset Management', (tester) async {
      state.switchRole(UserRole.employeeRequester);
      state.navigateToModule(AppModule.assetManagement);

      await tester.pumpWidget(buildSidebarTest(state));
      await tester.pumpAndSettle();

      // Employee sees My Equipment and Store Catalog
      expect(find.text('My Equipment'), findsOneWidget);
      expect(find.text('Store Catalog'), findsOneWidget);

      // Employee MUST NOT see storekeeper or administrative privileged sub-items
      expect(find.text('Requisitions'), findsNothing);
      expect(find.text('Check Out'), findsNothing);
      expect(find.text('Receive Returns'), findsNothing);
      expect(find.text('Workshop Repairs'), findsNothing);
      expect(find.text('Sticker Studio'), findsNothing);
      expect(find.text('Portfolio Valuation'), findsNothing);
    });

    testWidgets('Asset Store Keeper sees operational sub-items but NOT financial portfolio valuation', (tester) async {
      state.switchRole(UserRole.assetStoreKeeper);
      state.navigateToModule(AppModule.assetManagement);

      await tester.pumpWidget(buildSidebarTest(state));
      await tester.pumpAndSettle();

      // Storekeeper operational sub-items are present
      expect(find.text('Asset Directory'), findsOneWidget);
      expect(find.text('Requisitions'), findsOneWidget);
      expect(find.text('Check Out'), findsOneWidget);
      expect(find.text('Receive Returns'), findsOneWidget);
      expect(find.text('Workshop Repairs'), findsOneWidget);
      expect(find.text('Sticker Studio'), findsOneWidget);

      // Financial Portfolio Valuation is restricted to Finance & MD
      expect(find.text('Portfolio Valuation'), findsNothing);
    });

    testWidgets('Front Bar Bartender only sees POS & Counter Queue in Bar module', (tester) async {
      state.switchRole(UserRole.frontBarBartender);
      state.navigateToModule(AppModule.barInventory);

      await tester.pumpWidget(buildSidebarTest(state));
      await tester.pumpAndSettle();

      // Bartender operates POS Terminal, Cashier & Counter Queue view
      expect(find.text('POS Terminal'), findsOneWidget);
      expect(find.text('Cashier & Payments'), findsOneWidget);
      expect(find.text('Counter Queue (BDS)'), findsOneWidget);

      // Bartender cannot approve restocks, see Z-report variance, or conduct independent audits
      expect(find.text('Stock, Items & GRN'), findsNothing);
      expect(find.text('Close Shift & Breakage'), findsNothing);
      expect(find.text('Z-Report & Settlement'), findsNothing);
    });

    testWidgets('Inventory Auditor sees Shift & Z-Report Settlement but NOT Stock & Restock approvals', (tester) async {
      state.switchRole(UserRole.inventoryAuditor);
      state.navigateToModule(AppModule.barInventory);

      await tester.pumpWidget(buildSidebarTest(state));
      await tester.pumpAndSettle();

      // Auditor sees POS Terminal, Shift & Breakage, and Z-Report & Settlement
      expect(find.text('POS Terminal'), findsOneWidget);
      expect(find.text('Close Shift & Breakage'), findsOneWidget);
      expect(find.text('Z-Report & Settlement'), findsOneWidget);

      // Auditor cannot approve stock replenishment transfers
      expect(find.text('Stock, Items & GRN'), findsNothing);
    });

    testWidgets('Managing Director has unrestricted access to all modules and sub-items', (tester) async {
      state.switchRole(UserRole.managingDirector);
      state.navigateToModule(AppModule.assetManagement);

      await tester.pumpWidget(buildSidebarTest(state));
      await tester.pumpAndSettle();

      // MD sees all Asset Management sub-items including Portfolio Valuation
      expect(find.text('Asset Directory'), findsOneWidget);
      expect(find.text('Requisitions'), findsOneWidget);
      expect(find.text('Check Out'), findsOneWidget);
      expect(find.text('Receive Returns'), findsOneWidget);
      expect(find.text('Workshop Repairs'), findsOneWidget);
      expect(find.text('Sticker Studio'), findsOneWidget);
      expect(find.text('Portfolio Valuation'), findsOneWidget);
    });

    testWidgets('Backend session for Kelvin Lema (AssetStoreKeeper) retains dispatch capability', (tester) async {
      state.loginWithUserData({
        'role': 'AssetStoreKeeper',
        'roleTitle': 'AssetStoreKeeper',
        'fullName': 'Kelvin Lema',
        'initials': 'KL',
        'email': 'kelvin@magicalnetwork.co.tz',
        'department': 'Operations',
        'authorizedModules': ['systemHub', 'assetManagement', 'settings'],
        'scope': 'BusinessUnit',
        'status': 'Active',
      });

      expect(state.currentPersona.hasCapability(UserCapability.dispatchAssets), isTrue);
      expect(state.currentPersona.hasCapability(UserCapability.checkInAssets), isTrue);
      expect(state.currentPersona.hasCapability(UserCapability.createAssets), isTrue);

      state.navigateToModule(AppModule.assetManagement);
      await tester.pumpWidget(buildSidebarTest(state));
      await tester.pumpAndSettle();

      expect(find.text('Check Out'), findsOneWidget);
      expect(find.text('Receive Returns'), findsOneWidget);
    });
  });
}
