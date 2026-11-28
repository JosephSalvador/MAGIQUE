import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_business_os/core/localization/app_strings.dart';
import 'package:magique_business_os/core/models/app_models.dart';
import 'package:magique_business_os/core/state/app_state.dart';
import 'package:magique_business_os/features/hub/system_hub_screen.dart';

void main() {
  group('Intelligent Role-Based Workspace Visibility Tests', () {
    testWidgets('Managing Director sees consolidated Group Holding metrics and all authorized apps', (tester) async {
      final state = AppState(initialLoggedIn: true);
      state.switchRole(UserRole.managingDirector);

      await tester.pumpWidget(MaterialApp(home: Scaffold(body: SystemHubScreen(state: state))));
      await tester.pumpAndSettle();

      final s = AppStrings.of(state.currentLanguage);
      expect(find.text(s.hubTitle), findsOneWidget); // Workspace Apps / Mifumo ya Kazi
      expect(find.textContaining('Managing Director'), findsOneWidget);
      expect(find.textContaining('Consolidated Global Scope'), findsOneWidget);

      // Group Executive KPIs
      expect(find.text('Group Assets (Total)'), findsOneWidget);
      expect(find.text('Bar SKU Registry'), findsOneWidget);
      expect(find.text('Collected Revenue'), findsOneWidget);
      expect(find.text('Staff Accounts'), findsOneWidget);

      // Authorized App Tiles
      expect(find.text('Executive Dashboard'), findsOneWidget);
      expect(find.text('Asset Management'), findsOneWidget);
      expect(find.text('Bar Stock (Soon)'), findsOneWidget);
      expect(find.text('Invoices (Soon)'), findsOneWidget);
      expect(find.text('Users & Access'), findsOneWidget);
    });

    testWidgets('Asset Store Keeper sees warehouse & equipment metrics only', (tester) async {
      final state = AppState(initialLoggedIn: true);
      state.switchRole(UserRole.assetStoreKeeper);

      await tester.pumpWidget(MaterialApp(home: Scaffold(body: SystemHubScreen(state: state))));
      await tester.pumpAndSettle();

      expect(find.textContaining('Asset Store Keeper'), findsOneWidget);
      expect(find.textContaining('Magique Media & Film Studios Ltd'), findsOneWidget);

      // Intelligent Gear KPIs
      expect(find.text('Warehouse Available'), findsOneWidget);
      expect(find.text('Deployed in Use'), findsOneWidget);
      expect(find.text('Pending Requisitions'), findsOneWidget);
      expect(find.text('Workshop Repair'), findsOneWidget);

      // Irrelevant modules should NOT appear
      expect(find.text('Executive Dashboard'), findsNothing);
      expect(find.text('Bar Stock (Soon)'), findsNothing);
      expect(find.text('Invoices (Soon)'), findsNothing);
      expect(find.text('Users & Access'), findsNothing);

      // Authorized App Tile
      expect(find.text('Asset Management'), findsOneWidget);
      expect(find.text('Settings'), findsOneWidget);
    });

    testWidgets('Bar Operations Manager sees beverage & shift metrics only', (tester) async {
      final state = AppState(initialLoggedIn: true);
      state.switchRole(UserRole.barOperationsManager);

      await tester.pumpWidget(MaterialApp(home: Scaffold(body: SystemHubScreen(state: state))));
      await tester.pumpAndSettle();

      expect(find.textContaining('Bar Operations Manager'), findsOneWidget);
      expect(find.textContaining('Magique Luxury Lounge Ltd'), findsOneWidget);

      // Intelligent Bar KPIs
      expect(find.text('Active Bar SKUs'), findsOneWidget);
      expect(find.text('Bottles in Stock'), findsOneWidget);
      expect(find.text('Low Stock Reorder'), findsOneWidget);
      expect(find.text('Shift Station'), findsOneWidget);

      // Irrelevant modules should NOT appear
      expect(find.text('Executive Dashboard'), findsNothing);
      expect(find.text('Asset Management'), findsNothing);
      expect(find.text('Invoices (Soon)'), findsNothing);
      expect(find.text('Users & Access'), findsNothing);

      // Authorized App Tile
      expect(find.text('Bar Stock (Soon)'), findsOneWidget);
      expect(find.text('Settings'), findsOneWidget);
    });

    testWidgets('Accountant sees billing & settlement metrics only', (tester) async {
      final state = AppState(initialLoggedIn: true);
      state.switchRole(UserRole.accountantBilling);

      await tester.pumpWidget(MaterialApp(home: Scaffold(body: SystemHubScreen(state: state))));
      await tester.pumpAndSettle();

      expect(find.textContaining('Accountant / Billing'), findsOneWidget);

      // Intelligent Finance KPIs
      expect(find.text('Collected Settlements'), findsOneWidget);
      expect(find.text('Pending Invoices'), findsOneWidget);
      expect(find.text('Total Invoices'), findsOneWidget);
      expect(find.text('Ledger Status'), findsOneWidget);

      // Irrelevant modules should NOT appear
      expect(find.text('Executive Dashboard'), findsNothing);
      expect(find.text('Asset Management'), findsNothing);
      expect(find.text('Bar Stock (Soon)'), findsNothing);

      // Authorized App Tile
      expect(find.text('Invoices (Soon)'), findsOneWidget);
      expect(find.text('Settings'), findsOneWidget);
    });

    testWidgets('Swahili mode displays Nyumbani and Mifumo ya Kazi', (tester) async {
      final state = AppState(initialLoggedIn: true);
      state.setLanguage(AppLanguage.swahili);

      await tester.pumpWidget(MaterialApp(home: Scaffold(body: SystemHubScreen(state: state))));
      await tester.pumpAndSettle();

      final s = AppStrings.of(state.currentLanguage);
      expect(s.menuSystemHub, 'Nyumbani');
      expect(s.hubEyebrow, contains('NYUMBANI'));
      expect(find.text(s.hubTitle), findsOneWidget); // Mifumo ya Kazi
    });
  });
}
