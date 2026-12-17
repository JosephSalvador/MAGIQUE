import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_core/core/localization/app_strings.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_portal/features/hub/system_hub_screen.dart';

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
      expect(find.text(s.allCompaniesHolding), findsOneWidget);

      // Authorized App Tiles & Executive KPIs
      expect(find.text(s.menuExecutiveDashboard), findsOneWidget);
      expect(find.text(s.menuAssetManagement), findsNWidgets(3)); // KPI + Filter Pill + App Card
      expect(find.text(s.menuBarStock), findsNWidgets(3)); // KPI + Filter Pill + App Card
      expect(find.text(s.menuInvoices), findsNWidgets(2)); // KPI + App Card
      expect(find.text(s.menuUsersAccess), findsNWidgets(2)); // KPI + App Card
      expect(find.text(s.menuSettings), findsOneWidget);
    });

    testWidgets('Asset Store Keeper sees warehouse & equipment metrics only', (tester) async {
      final state = AppState(initialLoggedIn: true);
      state.switchRole(UserRole.assetStoreKeeper);

      await tester.pumpWidget(MaterialApp(home: Scaffold(body: SystemHubScreen(state: state))));
      await tester.pumpAndSettle();

      final s = AppStrings.of(state.currentLanguage);
      expect(find.textContaining('Asset Store Keeper'), findsOneWidget);
      expect(find.textContaining('Magique Media & Film Studios Ltd'), findsOneWidget);

      // Intelligent Gear KPIs
      expect(find.text(s.statusInStore), findsOneWidget);
      expect(find.text(s.statusAtEvent), findsOneWidget);
      expect(find.text(s.gearRequestLabel), findsOneWidget);
      expect(find.text(s.statusInRepair), findsOneWidget);

      // Irrelevant modules should NOT appear
      expect(find.text(s.menuExecutiveDashboard), findsNothing);
      expect(find.text(s.menuBarStock), findsNothing);
      expect(find.text(s.menuInvoices), findsNothing);
      expect(find.text(s.menuUsersAccess), findsNothing);

      // Authorized App Tiles
      expect(find.text(s.menuAssetManagement), findsNWidgets(2)); // Filter Pill + App Card
      expect(find.text(s.menuSettings), findsOneWidget);
    });

    testWidgets('Bar Operations Manager sees beverage & shift metrics only', (tester) async {
      final state = AppState(initialLoggedIn: true);
      state.setLanguage(AppLanguage.english);
      state.switchRole(UserRole.barOperationsManager);

      await tester.pumpWidget(MaterialApp(home: Scaffold(body: SystemHubScreen(state: state))));
      await tester.pumpAndSettle();

      final s = AppStrings.of(state.currentLanguage);
      expect(find.textContaining('Bar Operations Manager'), findsOneWidget);
      expect(find.textContaining('Magique Luxury Lounge Ltd'), findsOneWidget);

      // Intelligent Bar KPIs
      expect(find.text(s.barStockTab), findsOneWidget);
      expect(find.text('Total Bottles'), findsOneWidget);
      expect(find.text('Low Stock'), findsOneWidget);
      expect(find.text(s.barShiftTab), findsOneWidget);

      // Irrelevant modules should NOT appear
      expect(find.text(s.menuExecutiveDashboard), findsNothing);
      expect(find.text(s.menuAssetManagement), findsNothing);
      expect(find.text(s.menuInvoices), findsNothing);
      expect(find.text(s.menuUsersAccess), findsNothing);

      // Authorized App Tiles
      expect(find.text(s.menuBarStock), findsNWidgets(2)); // Filter Pill + App Card
      expect(find.text(s.menuSettings), findsOneWidget);
    });

    testWidgets('Accountant sees billing & settlement metrics only', (tester) async {
      final state = AppState(initialLoggedIn: true);
      state.switchRole(UserRole.accountantBilling);

      await tester.pumpWidget(MaterialApp(home: Scaffold(body: SystemHubScreen(state: state))));
      await tester.pumpAndSettle();

      final s = AppStrings.of(state.currentLanguage);
      expect(find.textContaining('Accountant / Billing'), findsOneWidget);

      // Intelligent Finance KPIs
      expect(find.text(s.statusPaid), findsOneWidget);
      expect(find.text(s.unpaidBillsLabel), findsOneWidget);
      expect(find.text(s.invoicesTitle), findsNWidgets(2)); // KPI + App Card

      // Irrelevant modules should NOT appear
      expect(find.text(s.menuExecutiveDashboard), findsNothing);
      expect(find.text(s.menuAssetManagement), findsNothing);
      expect(find.text(s.menuBarStock), findsNothing);

      // Authorized App Tiles
      expect(find.text(s.menuInvoices), findsNWidgets(2));
      expect(find.text(s.menuSettings), findsOneWidget);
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
