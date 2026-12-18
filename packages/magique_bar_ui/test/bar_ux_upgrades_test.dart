import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_bar_ui/magique_bar_ui.dart';
import 'package:magique_core/magique_core.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';

void main() {
  group('Bar UX Upgrades Widget Tests', () {
    testWidgets('PosTablePicker shows Walk-In option even with zero tables and renders VIP statuses', (tester) async {
      await tester.binding.setSurfaceSize(const Size(900, 760));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final zones = [
        VenueZoneModel(
          id: 'z-reg',
          code: 'ZN-REG',
          name: 'Regular Floor',
          paymentMode: 'PayFirst',
          zoneMode: 'TableFree',
          tables: const [],
        ),
        VenueZoneModel(
          id: 'z-vip',
          code: 'ZN-VIP',
          name: 'VIP Lounge',
          paymentMode: 'OpenTab',
          zoneMode: 'TableTracked',
          tables: [
            VenueTableModel(
              id: 't1',
              venueZoneId: 'z-vip',
              label: 'VIP-01',
              capacity: 6,
              hasOpenTab: true,
              activeOrderId: 'ord-1',
              activeTabTotalTzs: 48000,
              floorStatus: 'Occupied',
              waiterCallRequested: true,
              activeTabs: [
                ActiveTabSummaryModel(
                  orderId: 'ord-1',
                  orderNumber: 'ORD-0001',
                  tabLabel: 'VIP-01',
                  totalAmountTzs: 48000,
                  balanceDueTzs: 48000,
                ),
              ],
            ),
            const VenueTableModel(
              id: 't2',
              venueZoneId: 'z-vip',
              label: 'VIP-02',
              capacity: 4,
              hasOpenTab: false,
              activeTabTotalTzs: 0,
              floorStatus: 'NeedsClearing',
            ),
          ],
        ),
      ];

      String? pickedLabel;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () => PosTablePicker.show(
                  ctx,
                  zones: zones,
                  selectedTableId: null,
                  isSwahili: false,
                  canManageTables: true,
                  onSelected: (_, label, __) => pickedLabel = label,
                ),
                child: const Text('Open Floor'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Floor'));
      await tester.pumpAndSettle();

      expect(find.text('Floor Map'), findsOneWidget);
      expect(find.text('Walk-In Counter'), findsOneWidget);
      expect(find.text('VIP-01'), findsOneWidget);
      expect(find.text('VIP-02'), findsOneWidget);
      expect(find.text('Mark Clean'), findsOneWidget);

      await tester.tap(find.text('Use Walk-In'));
      await tester.pumpAndSettle();
      expect(pickedLabel, 'Walk-In');
    });

    testWidgets('BarSetupStationTableDialog 30-second setup toggles Walk-In vs VIP Tables with MagiqueQuickStepper', (tester) async {
      await tester.binding.setSurfaceSize(const Size(900, 760));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BarSetupStationTableDialog(
              businessUnitId: 'bu-1',
              isSwahili: false,
              onSuccess: () async {},
              onNotify: (_, {bool isError = false}) {},
            ),
          ),
        ),
      );

      await tester.tap(find.text('Zone & Tables'));
      await tester.pumpAndSettle();

      expect(find.text('Quick Preset'), findsOneWidget);
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.byWidgetPredicate((w) => w is MagiqueStatusBadge && w.status == 'VIP-01'), findsOneWidget);
      expect(find.byType(MagiqueQuickStepper), findsOneWidget);

      await tester.tap(find.text('Back'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('🚶 Walk-In'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.byWidgetPredicate((w) => w is MagiqueStatusBadge && w.status == 'VIP-01'), findsNothing);
      expect(find.text('Walk-In Mode'), findsOneWidget);
    });

    testWidgets('PosCartTape shows Open Tab badge, + Guest, Repeat Round, and MagiqueQuickStepper for cart items', (tester) async {
      bool repeatTapped = false;
      bool guestTapped = false;
      int qtyDelta = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PosCartTape(
              tableLabel: 'VIP-01',
              paymentMode: 'OpenTab',
              activeTabOrderNumber: 'ORD-2026-0012',
              cart: const {},
              isSwahili: false,
              submitting: false,
              canRepeatLastRound: true,
              onRepeatLastRound: () => repeatTapped = true,
              onAttachGuest: () => guestTapped = true,
              onUpdateQty: (_, __) {},
              onClear: () {},
              onPayAndPour: ([_]) {},
              onSendToTab: () {},
            ),
          ),
        ),
      );

      expect(find.text('Open Tab'), findsOneWidget);
      expect(find.text('ORD-2026-0012'), findsOneWidget);
      expect(find.text('+ Guest'), findsOneWidget);
      expect(find.text('Repeat Round'), findsOneWidget);

      await tester.tap(find.text('Repeat Round'));
      await tester.tap(find.text('+ Guest'));
      expect(repeatTapped, isTrue);
      expect(guestTapped, isTrue);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PosCartTape(
              tableLabel: 'VIP-01',
              paymentMode: 'OpenTab',
              cart: {
                'p1::WholeUnit': PosCartLineItem(
                  key: 'p1::WholeUnit',
                  productId: 'p1',
                  saleMode: 'WholeUnit',
                  label: 'Serengeti Lite',
                  stationName: 'Main Bar',
                  unitPriceTzs: 4000,
                  quantity: 2,
                ),
              },
              isSwahili: false,
              submitting: false,
              onUpdateQty: (_, d) => qtyDelta = d,
              onClear: () {},
              onPayAndPour: ([_]) {},
              onSendToTab: () {},
            ),
          ),
        ),
      );

      expect(find.byType(MagiqueQuickStepper), findsOneWidget);
      await tester.tap(find.byIcon(Icons.add_rounded));
      expect(qtyDelta, 1);
    });

    testWidgets('AddBarProductDialog separates item identity from pricing and opening stock', (tester) async {
      await tester.binding.setSurfaceSize(const Size(900, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AddBarProductDialog(
              businessUnitId: 'bu-1',
              stations: const [],
              isSwahili: false,
              onSuccess: () async {},
              onNotify: (_, {bool isError = false}) {},
            ),
          ),
        ),
      );

      expect(find.text('Add Menu Item'), findsOneWidget);
      expect(find.text('Item Name *'), findsOneWidget);
      expect(find.text('Sell Price (TZS) *'), findsNothing);
      await tester.enterText(find.byType(TextField).first, 'Serengeti');
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Sell Price (TZS) *'), findsOneWidget);
      expect(find.text('Starting Main Store Stock'), findsOneWidget);
    });

    testWidgets('BarGrnDialog uses non-invoice Delivery Receipt # and MagiqueQuickStepper', (tester) async {
      await tester.binding.setSurfaceSize(const Size(900, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final item = BarCatalogItem(
        id: 'p1',
        businessUnitId: 'bu-1',
        code: 'BR-01',
        name: 'Serengeti Lite',
        category: 'Beer',
        stationName: 'Main Bar',
        unitType: 'BTL',
        trackingMode: 'CrateAndUnit',
        priceTzs: 4000,
        costPriceTzs: 2200,
        mainStoreUnits: 24,
        counterSealedUnits: 12,
        minReorderPoint: 6,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BarGrnDialog(
              products: [item],
              isSwahili: false,
              onSuccess: () async {},
              onNotify: (_, {bool isError = false}) {},
            ),
          ),
        ),
      );

      expect(find.byType(MagiqueQuickStepper), findsNWidgets(2));
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Delivery Receipt #'), findsOneWidget);
      expect(find.textContaining('Invoice'), findsNothing);

      // Verify Swahili label
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BarGrnDialog(
              products: [item],
              isSwahili: true,
              onSuccess: () async {},
              onNotify: (_, {bool isError = false}) {},
            ),
          ),
        ),
      );
      expect(find.text('Risiti ya Mzigo'), findsOneWidget);
    });

    test('PosStockGuard blocks out-of-stock and over-stock POS sales', () {
      BarCatalogItem item({
        required String id,
        required int counterSealedUnits,
        double counterOpenFraction = 0,
        String trackingMode = 'CrateAndUnit',
      }) {
        return BarCatalogItem(
          id: id,
          businessUnitId: 'bu-1',
          code: 'BR-$id',
          name: 'Serengeti Lite',
          category: 'Beer',
          stationName: 'Main Bar',
          unitType: 'BTL',
          trackingMode: trackingMode,
          totsPerBottle: 25,
          priceTzs: 4000,
          mainStoreUnits: 24,
          counterSealedUnits: counterSealedUnits,
          counterOpenFraction: counterOpenFraction,
        );
      }

      final outOfStock = item(id: 'out', counterSealedUnits: 0);
      expect(outOfStock.isOutOfStock, isTrue);
      expect(PosStockGuard.availableUnits(outOfStock), 0);
      expect(
        PosStockGuard.canAdd(
          product: outOfStock,
          saleMode: 'SingleTot',
          quantity: 1,
          alreadyCommitted: 0,
        ),
        isFalse,
      );

      final oneLeft = item(id: 'one', counterSealedUnits: 1);
      expect(oneLeft.isOutOfStock, isFalse);
      expect(PosStockGuard.unitsForSale(oneLeft, 'SingleTot', 25), 1.0);
      expect(
        PosStockGuard.canAdd(
          product: oneLeft,
          saleMode: 'DoubleTot',
          quantity: 26,
          alreadyCommitted: 0,
        ),
        isFalse,
      );
      expect(
        PosStockGuard.canAdd(
          product: oneLeft,
          saleMode: 'SingleTot',
          quantity: 1,
          alreadyCommitted: 0,
        ),
        isTrue,
      );

      final portion = item(
        id: 'portion',
        counterSealedUnits: 0,
        trackingMode: 'PortionOrService',
      );
      expect(portion.isOutOfStock, isFalse);
      expect(
        PosStockGuard.canAdd(
          product: portion,
          saleMode: 'WholeUnit',
          quantity: 10,
          alreadyCommitted: 0,
        ),
        isTrue,
      );
    });

    testWidgets('PosProductTile cannot sell an out-of-stock product', (tester) async {
      bool tapped = false;
      final outOfStock = BarCatalogItem(
        id: 'p-out',
        businessUnitId: 'bu-1',
        code: 'BR-OUT',
        name: 'Serengeti Lite',
        category: 'Beer',
        stationName: 'Main Bar',
        unitType: 'BTL',
        trackingMode: 'CrateAndUnit',
        priceTzs: 4000,
        mainStoreUnits: 24,
        counterSealedUnits: 0,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PosProductTile(
              product: outOfStock,
              isSwahili: true,
              onTap: () => tapped = true,
            ),
          ),
        ),
      );

      expect(find.text('IMEISHA'), findsOneWidget);
      await tester.tap(find.byType(PosProductTile));
      await tester.pump();
      expect(tapped, isFalse);
    });

    testWidgets('BottleLevelSlider uses consistent single-language labels in En and Sw', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BottleLevelSlider(
              fraction: 0.5,
              isSwahili: false,
              onChanged: (_) {},
            ),
          ),
        ),
      );

      expect(find.text('Empty'), findsOneWidget);
      expect(find.text('Full'), findsOneWidget);
      expect(find.text('Tupu'), findsNothing);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BottleLevelSlider(
              fraction: 0.5,
              isSwahili: true,
              onChanged: (_) {},
            ),
          ),
        ),
      );

      expect(find.text('Tupu'), findsOneWidget);
      expect(find.text('Imejaa'), findsOneWidget);
      expect(find.text('Full'), findsNothing);
    });
  });
}
