import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_core/core/localization/app_strings.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ops_ui/magique_ops_ui.dart';
import 'package:magique_portal/features/assets/presentation/tabs/asset_master_tab.dart';

void main() {
  group('Screen 3.1: Master Asset Inventory Hub Tests', () {
    testWidgets('Renders standalone header, interactive 4 KPI cards, and universal search bar', (tester) async {
      final state = AppState(initialLoggedIn: true);
      state.setLanguage(AppLanguage.english);
      final s = AppStrings.of(state.currentLanguage);

      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: AssetMasterTab(
                state: state,
                onPrintLabel: (_) {},
                onQuickDispatch: (_) {},
                onRequest: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify Header
      expect(find.text(s.assetMasterTitle), findsWidgets); // All Gear (title + KPI card)

      // Verify 4 KPI Cards (traffic-light & concise everyday labels)
      expect(find.text('In Store'), findsOneWidget);
      expect(find.text('At Event'), findsOneWidget);
      expect(find.text('In Repair'), findsOneWidget);

      // Verify Search field
      expect(find.byType(TextField), findsWidgets);
    });

    testWidgets('Tapping KPI cards filters catalog interactively', (tester) async {
      final state = AppState(initialLoggedIn: true);
      state.setLanguage(AppLanguage.english);

      // Add controlled assets
      state.assets.clear();
      state.assets.addAll([
        const AssetItem(
          id: 'test-avail',
          code: 'AST-001',
          shortTag: 'MQ-001',
          name: 'Sony FX6 Camera',
          serialNumber: 'SN-001',
          category: 'Camera',
          status: 'Available',
          valueTzs: 12000000,
        ),
        const AssetItem(
          id: 'test-dep',
          code: 'AST-002',
          shortTag: 'MQ-002',
          name: 'Shure Wireless Mic',
          serialNumber: 'SN-002',
          category: 'Audio',
          status: 'In Use',
          valueTzs: 2000000,
        ),
        const AssetItem(
          id: 'test-rep',
          code: 'AST-003',
          shortTag: 'MQ-003',
          name: 'Aputure 600d Light',
          serialNumber: 'SN-003',
          category: 'Lighting',
          status: 'Workshop Repair',
          valueTzs: 4500000,
        ),
      ]);

      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: AssetMasterTab(
                state: state,
                onPrintLabel: (_) {},
                onQuickDispatch: (_) {},
                onRequest: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Initially all 3 appear
      expect(find.text('Sony FX6 Camera'), findsOneWidget);
      expect(find.text('Shure Wireless Mic'), findsOneWidget);
      expect(find.text('Aputure 600d Light'), findsOneWidget);

      // Tap 'In Store' card
      await tester.tap(find.text('In Store').first);
      await tester.pumpAndSettle();

      // Only Available should be visible
      expect(find.text('Sony FX6 Camera'), findsOneWidget);
      expect(find.text('Shure Wireless Mic'), findsNothing);
      expect(find.text('Aputure 600d Light'), findsNothing);

      // Tap 'At Event' card
      await tester.tap(find.text('At Event').first);
      await tester.pumpAndSettle();

      // Only Deployed should be visible
      expect(find.text('Sony FX6 Camera'), findsNothing);
      expect(find.text('Shure Wireless Mic'), findsOneWidget);
      expect(find.text('Aputure 600d Light'), findsNothing);

      // Tap 'In Repair' card
      await tester.tap(find.text('In Repair').first);
      await tester.pumpAndSettle();

      // Only Repair should be visible
      expect(find.text('Sony FX6 Camera'), findsNothing);
      expect(find.text('Shure Wireless Mic'), findsNothing);
      expect(find.text('Aputure 600d Light'), findsOneWidget);

      // Tap 'All Assets' KPI card to reset
      await tester.tap(find.text('All Assets').last);
      await tester.pumpAndSettle();

      expect(find.text('Sony FX6 Camera'), findsOneWidget);
      expect(find.text('Shure Wireless Mic'), findsOneWidget);
      expect(find.text('Aputure 600d Light'), findsOneWidget);
    });

    testWidgets('Renders gracefully on Small Mobile (360x800) with Card View and Search', (tester) async {
      final state = AppState(initialLoggedIn: true);
      state.setLanguage(AppLanguage.swahili);
      state.assets.addAll([
        const AssetItem(
          id: 'test-avail',
          code: 'AST-001',
          shortTag: 'MQ-001',
          name: 'Sony FX6 Camera',
          serialNumber: 'SN-001',
          category: 'Camera',
          status: 'Available',
          valueTzs: 12000000,
        ),
      ]);

      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(size: Size(360, 800)),
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(12),
                child: AssetMasterTab(
                  state: state,
                  onPrintLabel: (_) {},
                  onQuickDispatch: (_) {},
                  onRequest: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Vifaa Vyote'), findsWidgets);
      expect(find.text('Kipo Stoo'), findsNWidgets(2));
      expect(find.text('Kwenye Kazi'), findsOneWidget);
      expect(find.text('Matengenezo'), findsOneWidget);

      // Mobile defaults to Card View
      expect(find.byType(AssetCardItem), findsWidgets);
    });
  });
}
