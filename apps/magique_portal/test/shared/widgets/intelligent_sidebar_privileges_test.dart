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
      state.setLanguage(AppLanguage.english);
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

    testWidgets('Employee / Requester only sees With Me and All Gear in Equipment', (tester) async {
      state.switchRole(UserRole.employeeRequester);
      state.navigateToModule(AppModule.assetManagement);

      await tester.pumpWidget(buildSidebarTest(state));
      await tester.pumpAndSettle();

      // Employee sees With Me and All Gear
      expect(find.text('With Me'), findsOneWidget);
      expect(find.text('All Assets'), findsOneWidget);

      // Employee MUST NOT see storekeeper or administrative privileged sub-items
      expect(find.text('Asset Requests'), findsNothing);
      expect(find.text('Check Out'), findsNothing);
      expect(find.text('Quick Return'), findsNothing);
      expect(find.text('In Repair'), findsNothing);
      expect(find.text('Print Tags'), findsNothing);
      expect(find.text('Book Value'), findsNothing);
    });

    testWidgets('Asset Store Keeper sees operational sub-items but NOT financial Book Value', (tester) async {
      state.switchRole(UserRole.assetStoreKeeper);
      state.navigateToModule(AppModule.assetManagement);

      await tester.pumpWidget(buildSidebarTest(state));
      await tester.pumpAndSettle();

      // Storekeeper operational sub-items are present
      expect(find.text('All Assets'), findsOneWidget);
      expect(find.text('Asset Requests'), findsOneWidget);
      expect(find.text('Check Out'), findsOneWidget);
      expect(find.text('Quick Return'), findsOneWidget);
      expect(find.text('In Repair'), findsOneWidget);
      expect(find.text('Print Tags'), findsOneWidget);

      // Financial Book Value is restricted to Finance & MD
      expect(find.text('Book Value'), findsNothing);
    });

    testWidgets('Front Bar Bartender has no portal Bar operation links (printer-only station role)', (tester) async {
      state.switchRole(UserRole.frontBarBartender);
      state.navigateToModule(AppModule.barInventory);

      await tester.pumpWidget(buildSidebarTest(state));
      await tester.pumpAndSettle();

      // Under v2.5.0+ RolePermissionMatrix policy, FrontBarBartender is printer-only (no Bar portal permissions).
      expect(find.text('Order'), findsNothing);
      expect(find.text('Bar Queue'), findsNothing);
      expect(find.text('Cashier'), findsNothing);
      expect(find.text('Storekeeper'), findsNothing);
      expect(find.text('Manager'), findsNothing);
      expect(find.text('Owner'), findsNothing);
    });

    testWidgets('Inventory Auditor sees reports only, not cashier or floor operations', (tester) async {
      state.switchRole(UserRole.inventoryAuditor);
      state.navigateToModule(AppModule.barInventory);

      await tester.pumpWidget(buildSidebarTest(state));
      await tester.pumpAndSettle();

      // Auditor reviews variance reports without operating the till or shift.
      expect(find.text('Manager'), findsOneWidget);
      expect(find.text('Order'), findsNothing);
      expect(find.text('Cashier'), findsNothing);
      expect(find.text('Bar Queue'), findsNothing);
      expect(find.text('Close Shift'), findsNothing);

      // Auditor cannot approve stock replenishment transfers
      expect(find.text('Storekeeper'), findsNothing);
    });

    testWidgets('Cashier sees only the cashier workspace in the Bar menu', (tester) async {
      state.switchRole(UserRole.barCashier);
      state.navigateToModule(AppModule.barInventory);

      await tester.pumpWidget(buildSidebarTest(state));
      await tester.pumpAndSettle();

      expect(find.text('Cashier'), findsOneWidget);
      expect(find.text('Order'), findsNothing);
      expect(find.text('Bar Queue'), findsNothing);
      expect(find.text('Storekeeper'), findsNothing);
      expect(find.text('Manager'), findsNothing);
      expect(find.text('Owner'), findsNothing);
    });

    testWidgets('Managing Director sees Owner workspace, not POS operation screens', (tester) async {
      state.switchRole(UserRole.managingDirector);
      state.navigateToModule(AppModule.barInventory);

      await tester.pumpWidget(buildSidebarTest(state));
      await tester.pumpAndSettle();

      expect(find.text('Owner'), findsOneWidget);
      expect(find.text('Order'), findsNothing);
      expect(find.text('Cashier'), findsNothing);
      expect(find.text('Bar Queue'), findsNothing);
      expect(find.text('Storekeeper'), findsNothing);
    });

    testWidgets('Bar Operations Manager sees the tools needed to run the venue', (tester) async {
      state.switchRole(UserRole.barOperationsManager);
      state.navigateToModule(AppModule.barInventory);

      await tester.pumpWidget(buildSidebarTest(state));
      await tester.pumpAndSettle();

      expect(find.text('Order'), findsOneWidget);
      expect(find.text('Cashier'), findsOneWidget);
      expect(find.text('Bar Queue'), findsOneWidget);
      expect(find.text('Storekeeper'), findsOneWidget);
      expect(find.text('Receive Stock'), findsNothing);
      expect(find.text('Close Shift'), findsNothing);
      expect(find.text('Manager'), findsOneWidget);
      expect(find.text('Guests'), findsOneWidget);
      expect(find.text('Floor & Counters'), findsOneWidget);
    });

    testWidgets('Managing Director has unrestricted access to all modules and sub-items', (tester) async {
      state.switchRole(UserRole.managingDirector);
      state.navigateToModule(AppModule.assetManagement);

      await tester.pumpWidget(buildSidebarTest(state));
      await tester.pumpAndSettle();

      // MD sees all Equipment sub-items including Book Value
      expect(find.text('All Assets'), findsOneWidget);
      expect(find.text('Asset Requests'), findsOneWidget);
      expect(find.text('Check Out'), findsOneWidget);
      expect(find.text('Quick Return'), findsOneWidget);
      expect(find.text('In Repair'), findsOneWidget);
      expect(find.text('Print Tags'), findsOneWidget);
      expect(find.text('Book Value'), findsOneWidget);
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
      expect(find.text('Quick Return'), findsOneWidget);
    });
  });
}
