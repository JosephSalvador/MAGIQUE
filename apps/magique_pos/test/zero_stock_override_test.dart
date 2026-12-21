import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_bar_ui/magique_bar_ui.dart';
import 'package:magique_bar_ui/tabs/bar_floor_and_cockpit_screen.dart';
import 'package:magique_bar_ui/widgets/pos_product_tile.dart';
import 'package:magique_core/magique_core.dart';

BarWorkspaceSnapshot fixture(String id, DateTime? until) => BarWorkspaceSnapshot.fromJson({
  'businessUnitId': id,
  'stockOverrideUntilUtc': until?.toIso8601String(),
  'products': [{'id': id, 'name': 'Zero Stock Drink', 'priceTzs': 3500, 'counterSealedUnits': 0}],
  'zones': [{'id': 'zone', 'name': 'Test Floor', 'tables': [{'id': 'table-$id', 'label': 'TEST-01', 'venueZoneId': 'zone'}]}],
});

void main() {
  testWidgets('search and categories remain visible while scrolling a large menu', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1440, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final data = BarWorkspaceSnapshot.fromJson({
      'products': List.generate(100, (i) => {'id': 'item-$i', 'name': 'Drink $i', 'category': 'Drinks', 'counterSealedUnits': 20}),
      'zones': [{'id': 'z', 'name': 'Main Floor', 'tables': [{'id': 't', 'label': 'TEST-01'}]}],
    });
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: BarFloorAndCockpitScreen(
      snapshot: data, isSwahili: false, canPlaceOrder: true,
      onRefresh: () async {}, onNotify: (_, {isError = false}) {}))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('TEST-01'));
    await tester.pumpAndSettle();
    final search = find.widgetWithText(TextField, 'Search drinks or food');
    final top = tester.getTopLeft(search);
    await tester.drag(find.byKey(const ValueKey('pos-product-grid')), const Offset(0, -1600));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(search), top);
    expect(find.text('Drinks').hitTestable(), findsOneWidget);
    await tester.enterText(search, 'Drink 99');
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.byType(PosProductTile), matching: find.text('Drink 99')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  for (final floor in [true, false]) {
    for (final mode in ['active', 'expired', 'off']) {
      testWidgets('${floor ? 'Table' : 'Counter'} cart respects $mode zero-stock override', (tester) async {
        await tester.binding.setSurfaceSize(const Size(1440, 1000));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final until = mode == 'off' ? null : DateTime.now().toUtc().add(Duration(minutes: mode == 'active' ? 20 : -20));
        final snapshot = fixture('$floor-$mode', until);
        final Widget screen = floor
          ? BarFloorAndCockpitScreen(snapshot: snapshot, isSwahili: false, canPlaceOrder: true, onRefresh: () async {}, onNotify: (_, {isError = false}) {})
          : SingleChildScrollView(child: PosCountersTab(snapshot: snapshot, isSwahili: false, canVoidItems: false, onRefresh: () async {}, onNotify: (_, {isError = false}) {}));
        await tester.pumpWidget(MaterialApp(home: Scaffold(body: screen)));
        await tester.pumpAndSettle();
        if (floor) {
          await tester.tap(find.text('TEST-01'));
          await tester.pumpAndSettle();
        }
        final tile = find.byType(PosProductTile);
        if (mode == 'active') {
          expect(tile, findsOneWidget);
          await tester.ensureVisible(tile);
          await tester.tap(find.text('Zero Stock Drink').first);
          await tester.pumpAndSettle();
          expect(tester.widget<PosProductTile>(tile).inCartQuantity, 1);
        } else {
          expect(tile, findsNothing);
        }
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  }
}
