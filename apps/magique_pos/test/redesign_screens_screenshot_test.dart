import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_bar_ui/magique_bar_ui.dart';
import 'package:magique_core/magique_core.dart';
import 'package:magique_pos/widgets/pos_pre_login_settings_dialog.dart';

Future<void> _capture(WidgetTester tester, GlobalKey key, String filename) async {
  await tester.pump(const Duration(milliseconds: 300));
  await tester.runAsync(() async {
  final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
  final image = await boundary.toImage(pixelRatio: 1.0);
  final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
  final outDir = Directory('../../artifacts/ui-screenshots');
  if (!outDir.existsSync()) outDir.createSync(recursive: true);
  File('${outDir.path}/$filename').writeAsBytesSync(byteData!.buffer.asUint8List());
  image.dispose();
  });
}

void main() {
  testWidgets('captures redesigned POS screens at 1366x728 below window controls with zero overflow', (tester) async {
    await tester.runAsync(() async {
      final fontPath = Platform.isWindows ? r'C:\Windows\Fonts\segoeui.ttf' : '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf';
      final font = FontLoader('ScreenshotUI')..addFont(Future.value(ByteData.sublistView(File(fontPath).readAsBytesSync())));
      await font.load();
      final icons = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(File(r'C:\dev\flutter\bin\cache\artifacts\material_fonts\MaterialIcons-Regular.otf').readAsBytesSync())));
      await icons.load();
    });
    tester.view.physicalSize = const Size(1366, 728);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final sampleSnap = BarWorkspaceSnapshot(
      businessUnitId: 'bu-test-1',
      stations: const [
        BarStationModel(id: 'stn-1', businessUnitId: 'bu-test-1', code: 'STN-BAR1', name: 'POS - BAR 1', stationType: 'LocalBeerAndSoda', defaultPaymentMode: 'OpenTab', isIndependentSettlement: false, tracksStock: true),
        BarStationModel(id: 'stn-2', businessUnitId: 'bu-test-1', code: 'STN-KITCH', name: 'POS - KITCHEN', stationType: 'Kitchen', defaultPaymentMode: 'OpenTab', isIndependentSettlement: false, tracksStock: false),
      ],
      zones: const [
        VenueZoneModel(
          id: 'z-1', code: 'ZN-MAIN', name: 'Main Floor', paymentMode: 'OpenTab', zoneMode: 'TableTracked', allowGuestSelfOrder: false,
          tables: [
            VenueTableModel(id: 't-1', venueZoneId: 'z-1', label: '1', capacity: 4, hasOpenTab: true, activeOrderId: 'ord-1', activeTabTotalTzs: 9000, floorStatus: 'Occupied', waiterCallRequested: false, billRequested: false, qrToken: 'QR1'),
            VenueTableModel(id: 't-2', venueZoneId: 'z-1', label: '2', capacity: 4, hasOpenTab: false, activeTabTotalTzs: 0, floorStatus: 'Free', waiterCallRequested: false, billRequested: false, qrToken: 'QR2'),
            VenueTableModel(id: 't-3', venueZoneId: 'z-1', label: '3', capacity: 4, hasOpenTab: false, activeTabTotalTzs: 0, floorStatus: 'Free', waiterCallRequested: false, billRequested: false, qrToken: 'QR3'),
          ],
        ),
      ],
      products: [
        BarCatalogItem(id: 'p-1', businessUnitId: 'bu-test-1', stationName: 'POS - BAR 1', code: 'SAF-500', name: 'Safari Lager 500ml', category: 'BEERS LOCAL', unitType: 'Bottle', trackingMode: 'CrateAndUnit', priceTzs: 3000, costPriceTzs: 2000, mainStoreUnits: 48, counterSealedUnits: 24, minReorderPoint: 6, requiresEmptyBottleReturn: true),
        BarCatalogItem(id: 'p-2', businessUnitId: 'bu-test-1', stationName: 'POS - BAR 1', code: '7UP-350', name: '7UP Citrus 350ml', category: 'SOFT DRINKS', unitType: 'Bottle', trackingMode: 'CrateAndUnit', priceTzs: 1500, costPriceTzs: 900, mainStoreUnits: 60, counterSealedUnits: 30, minReorderPoint: 6, requiresEmptyBottleReturn: false),
        BarCatalogItem(id: 'p-3', businessUnitId: 'bu-test-1', stationName: 'POS - BAR 1', code: '99999', name: '99999', category: 'SOFT DRINKS', unitType: 'Unit', trackingMode: 'CrateAndUnit', priceTzs: 1000, costPriceTzs: 0, mainStoreUnits: 1, counterSealedUnits: 1, minReorderPoint: 1, requiresEmptyBottleReturn: false),
      ],
      recipes: const [],
      grnReceipts: const [],
      restockTransfers: const [],
      activeOrders: const [
        BarOrderModel(
          id: 'ord-1', orderNumber: 'MG-001', tableOrTabLabel: '1', waiterName: 'Attendant A',
          paymentMode: 'OpenTab', paymentStatus: 'Unpaid', status: 'Open',
          totalAmountTzs: 9000, paidAmountTzs: 0, balanceDueTzs: 9000, venueTableId: 't-1',
          items: [
            BarOrderLineModel(id: 'l-1', stationName: 'POS - BAR 1', saleMode: 'WholeUnit', itemName: 'Safari Lager 500ml', quantity: 3, unitPriceTzs: 3000, lineTotalTzs: 9000),
          ],
          tickets: [],
        ),
      ],
      stationTickets: const [],
      breakages: const [],
      recentShifts: const [],
    );

    Future<void> captureWidget(Widget child, String name) async {
      final key = GlobalKey();
      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamily: 'ScreenshotUI'),
        home: RepaintBoundary(key: key, child: Scaffold(body: child)),
      ));
      await _capture(tester, key, name);
      expect(tester.takeException(), isNull, reason: 'Unexpected exception/overflow on $name');
    }

    // 1. Cashier Main Screen (verify unnamed numeric-only "99999" is hidden while "7UP Citrus 350ml" stays)
    await captureWidget(
      CashierSettlementScreen(snapshot: sampleSnap, isSwahili: true, canApproveVoid: false,
        onRefresh: () async {}, onSettings: () {}, onHandover: () {}, onReports: () {}, onPrinters: () {}, onCloseout: () {}),
      '01-cashier-main.png',
    );
    expect(find.textContaining('SEND ORDER'), findsNothing);
    expect(find.textContaining('Onyesha Meza'), findsNothing);
    expect(isValidPosProductName('99999'), isFalse);
    expect(isValidPosProductName('7UP Citrus 350ml'), isTrue);

    // 2. Settings 3x3 Hub
    await captureWidget(
      PosSettingsHubDialog(
        isSwahili: true,
        canManageStock: false,
        canManageStaff: false,
        onAddExpenses: () {},
        onBilling: () {},
        onReceiveDebts: () {},
        onAdvancePayments: () {},
        onRecordStock: () {},
        onViewReports: () {},
        onPassword: () {},
        onDeliveries: () {},
        onSignOut: () {},
        onCashHandover: () {},
        onDeviceSettings: () {},
        onLiveView: () {},
      ),
      '02-settings-hub.png',
    );
    expect(find.textContaining('Record Stock'), findsNothing);
    expect(find.textContaining('Deliveries'), findsNothing);
    expect(find.textContaining('Password'), findsNothing);

    // 3. Pre-Login Settings Dialog
    await captureWidget(
      PosPreLoginSettingsDialog(state: AppState(posMode: true)),
      '03-pre-login-settings.png',
    );

    // 4. Billing Dialog
    await captureWidget(
      PosBillingDialog(snapshot: sampleSnap, isSwahili: true, onRefresh: () async {}, canApproveVoid: true),
      '04-billing.png',
    );

    // 5. Storekeeper GRN Receive Screen
    await captureWidget(
      StoreReceiveGrnScreen(snapshot: sampleSnap, isSwahili: true, actorName: 'Storekeeper', onRefresh: () async {}),
      '05-store-grn.png',
    );

    // 6. Storekeeper Transfer Screen
    await captureWidget(
      StoreTransferScreen(snapshot: sampleSnap, isSwahili: true, actorName: 'Storekeeper', onRefresh: () async {}),
      '06-store-transfer.png',
    );
    await captureWidget(
      StoreStockSheetScreen(snapshot: sampleSnap, isSwahili: true, onJumpPurchase: () {}, onJumpTransfer: () {}),
      '07-stock-sheet.png',
    );
    await captureWidget(
      PosReportsCenterScreen(businessUnitId: 'bu-test-1', stations: sampleSnap.stations, isSwahili: true),
      '08-reports-center.png',
    );

  });
}

