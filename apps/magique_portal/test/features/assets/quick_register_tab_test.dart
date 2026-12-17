import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_portal/features/assets/presentation/tabs/quick_register_tab.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';

void main() {
  group('QuickRegisterTab 30-Second Intake Tests', () {
    testWidgets('Registers a single asset with only Item Name and Category (More Specs collapsed)', (tester) async {
      final state = AppState(initialLoggedIn: true);
      state.setLanguage(AppLanguage.english);
      state.assets.clear();
      bool registeredCalled = false;

      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: QuickRegisterTab(
                state: state,
                onRegistrationSuccess: () => registeredCalled = true,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Specialist fields must be collapsed behind "More Specs" by default
      expect(find.text('More Specs'), findsOneWidget);
      expect(find.text('Serial #'), findsNothing);
      expect(find.textContaining('Shelf'), findsNothing);
      expect(find.byType(MagiqueQuickStepper), findsOneWidget);

      // Enter only Item Name and save immediately
      await tester.enterText(find.byType(TextFormField).first, 'LG Beverage Display Fridge');
      final saveBtn = find.text('Save');
      await tester.ensureVisible(saveBtn);
      await tester.pumpAndSettle();
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(registeredCalled, isTrue);
      expect(state.assets.length, 1);

      final saved = state.assets.first;
      expect(saved.name, 'LG Beverage Display Fridge');
      expect(saved.shortTag, 'MQ-0101');
      expect(saved.serialNumber, 'N/A');
      expect(saved.storageLocationNote, isNull);
      expect(saved.valueTzs, 0.0);
      expect(saved.classAttributes, isEmpty);
    });

    testWidgets('Supports Bulk quantity via MagiqueQuickStepper, Place chip, and Save & Add', (tester) async {
      final state = AppState(initialLoggedIn: true);
      state.setLanguage(AppLanguage.english);
      state.assets.clear();
      int completedCount = 0;

      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: QuickRegisterTab(
                state: state,
                onRegistrationSuccess: () => completedCount++,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Switch to Bulk
      await tester.tap(find.text('Bulk'));
      await tester.pumpAndSettle();

      // Tap Furniture category chip
      await tester.tap(find.text('Furniture'));
      await tester.pumpAndSettle();

      // Enter Name
      await tester.enterText(find.byType(TextFormField).first, 'White Banquet Chair');

      // Use MagiqueQuickStepper preset chips (+10 and +5 => 1 + 10 + 5 = 16)
      await tester.tap(find.text('+10'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('+5'));
      await tester.pumpAndSettle();

      // Tap a Place chip
      await tester.tap(find.text('Main Store'));
      await tester.pumpAndSettle();

      final saveAndAddBtn = find.text('Save & Add');
      await tester.ensureVisible(saveAndAddBtn);
      await tester.pumpAndSettle();
      await tester.tap(saveAndAddBtn);
      await tester.pumpAndSettle();

      expect(completedCount, 0); // Keeps form open for next item
      expect(state.assets.length, 1);
      final chair = state.assets.first;
      expect(chair.trackingType, AssetTrackingType.bulkQuantity);
      expect(chair.assetClass, AssetClass.bulkAndConsumables);
      expect(chair.shortTag, 'MQ-FUR-101');
      expect(chair.totalQuantity, 16);
      expect(chair.availableQuantity, 16);
      expect(chair.storageLocationNote, 'Main Store');
    });

    testWidgets('More Specs expands specialist fields on demand', (tester) async {
      final state = AppState(initialLoggedIn: true);
      state.setLanguage(AppLanguage.english);

      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: QuickRegisterTab(
                state: state,
                onRegistrationSuccess: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Serial #'), findsNothing);
      final moreSpecsBtn = find.text('More Specs');
      await tester.ensureVisible(moreSpecsBtn);
      await tester.pumpAndSettle();
      await tester.tap(moreSpecsBtn);
      await tester.pumpAndSettle();
      expect(find.text('Serial #'), findsOneWidget);
      expect(find.text('Value (TZS)'), findsOneWidget);
    });
  });
}
