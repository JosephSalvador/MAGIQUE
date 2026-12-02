import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_portal/features/assets/presentation/tabs/quick_register_tab.dart';

void main() {
  group('QuickRegisterTab Zero-Mzigo Registration Tests', () {
    testWidgets('Registers a single asset with only Item Name and Category (no shelf or cost forced)', (tester) async {
      final state = AppState(initialLoggedIn: true);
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

      // Should not enforce or display "Shelf" or "Custom Barcode Tag"
      expect(find.textContaining('Shelf'), findsNothing);
      expect(find.text('Custom Barcode Tag'), findsNothing);

      // Enter only Item Name and save immediately
      await tester.enterText(find.byType(TextFormField).first, 'LG Beverage Display Fridge');
      await tester.tap(find.text('Save Asset'));
      await tester.pumpAndSettle();

      expect(registeredCalled, isTrue);
      expect(state.assets.length, 1);

      final saved = state.assets.first;
      expect(saved.name, 'LG Beverage Display Fridge');
      expect(saved.shortTag, 'MQ-0101'); // Numbers 1..100 reserved; system tags start at 101
      expect(saved.serialNumber, 'N/A');
      expect(saved.storageLocationNote, isNull);
      expect(saved.valueTzs, 0.0);
      // Must NOT inject fake pre-filled tech specs
      expect(saved.classAttributes, isEmpty);
    });

    testWidgets('Supports Multiple / Bulk quantity and Save & Add Another without losing category', (tester) async {
      final state = AppState(initialLoggedIn: true);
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

      // Switch to Multiple / Bulk
      await tester.tap(find.text('Multiple / Bulk'));
      await tester.pumpAndSettle();

      // Change Category to Furniture & Fixtures
      await tester.tap(find.byType(DropdownButtonFormField<String>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Furniture & Fixtures').last);
      await tester.pumpAndSettle();

      // Fill Name and Quantity (fields: Name, Qty, Serial, Place)
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'White Banquet Chair');
      await tester.enterText(fields.at(1), '120');

      await tester.tap(find.text('Save & Add Another'));
      await tester.pumpAndSettle();

      expect(completedCount, 0); // Keeps form open for next item
      expect(state.assets.length, 1);
      final chair = state.assets.first;
      expect(chair.trackingType, AssetTrackingType.bulkQuantity);
      expect(chair.assetClass, AssetClass.bulkAndConsumables);
      expect(chair.shortTag, 'MQ-FUR-101'); // Reserved 1..100 skipped
      expect(chair.totalQuantity, 120);
      expect(chair.availableQuantity, 120);
    });
  });
}
