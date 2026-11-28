import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_business_os/core/localization/app_strings.dart';
import 'package:magique_business_os/core/models/app_models.dart';
import 'package:magique_business_os/core/state/app_state.dart';
import 'package:magique_business_os/features/assets/presentation/components/asset_card_item.dart';
import 'package:magique_business_os/features/assets/presentation/tabs/asset_master_tab.dart';

void main() {
  group('Screen 3.1: Master Asset Inventory Hub Tests', () {
    testWidgets('Renders standalone header, interactive 4 KPI cards, and universal search bar', (tester) async {
      final state = AppState(initialLoggedIn: true);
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
      expect(find.text(s.assetMasterTitle), findsOneWidget); // Master Equipment Registry
      expect(find.text(s.assetMasterEyebrow), findsOneWidget); // MAGIQUE BUSINESS OS • ASSET OPERATIONS

      // Verify 4 KPI Cards
      expect(find.text('Total Equipment'), findsOneWidget);
      expect(find.text('In Store (Available)'), findsOneWidget);
      expect(find.text('Deployed (In Use)'), findsOneWidget);
      expect(find.text('Workshop Repair'), findsOneWidget);

      // Verify Search field
      expect(find.byType(TextField), findsWidgets);
    });

    testWidgets('Tapping KPI cards filters catalog interactively', (tester) async {
      final state = AppState(initialLoggedIn: true);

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

      // Tap 'In Store (Available)' card
      await tester.tap(find.text('In Store (Available)'));
      await tester.pumpAndSettle();

      // Only Available should be visible
      expect(find.text('Sony FX6 Camera'), findsOneWidget);
      expect(find.text('Shure Wireless Mic'), findsNothing);
      expect(find.text('Aputure 600d Light'), findsNothing);

      // Tap 'Deployed (In Use)' card
      await tester.tap(find.text('Deployed (In Use)'));
      await tester.pumpAndSettle();

      // Only Deployed should be visible
      expect(find.text('Sony FX6 Camera'), findsNothing);
      expect(find.text('Shure Wireless Mic'), findsOneWidget);
      expect(find.text('Aputure 600d Light'), findsNothing);

      // Tap 'Workshop Repair' card
      await tester.tap(find.text('Workshop Repair'));
      await tester.pumpAndSettle();

      // Only Repair should be visible
      expect(find.text('Sony FX6 Camera'), findsNothing);
      expect(find.text('Shure Wireless Mic'), findsNothing);
      expect(find.text('Aputure 600d Light'), findsOneWidget);

      // Tap 'Total Equipment' to reset
      await tester.tap(find.text('Total Equipment'));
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
      expect(find.text('Katalogi Kuu ya Vifaa'), findsOneWidget);
      expect(find.text('Jumla ya Vifaa'), findsOneWidget);
      expect(find.text('Stoo / Tayari'), findsOneWidget);
      expect(find.text('Kazini / Gigs'), findsOneWidget);
      expect(find.text('Karakana / Fundi'), findsOneWidget);

      // Mobile defaults to Card View
      expect(find.byType(AssetCardItem), findsWidgets);
    });
  });
}
