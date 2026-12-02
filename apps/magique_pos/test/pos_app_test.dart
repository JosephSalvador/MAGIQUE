import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_bar_ui/magique_bar_ui.dart';
import 'package:magique_core/magique_core.dart';
import 'package:magique_pos/main.dart';
import 'package:magique_pos/pos_login_screen.dart';
import 'package:magique_pos/pos_shell.dart';

void main() {
  group('Magique Bar & POS Companion App Tests', () {
    testWidgets('Unauthenticated launch lands on PosLoginScreen with Terminal PIN option', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(initialLoggedIn: false);
      await tester.pumpWidget(MagiquePosApp(initialState: state));
      await tester.pumpAndSettle();

      expect(find.byType(PosLoginScreen), findsOneWidget);
      expect(find.byType(PosShell), findsNothing);
      expect(find.byIcon(Icons.dialpad_rounded), findsOneWidget);
    });

    testWidgets('Role allowlist blocks non-hospitality staff from entering PosShell', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(initialLoggedIn: true);
      state.switchRole(UserRole.assetStoreKeeper);

      await tester.pumpWidget(MagiquePosApp(initialState: state));
      await tester.pumpAndSettle();

      expect(find.byType(PosShell), findsNothing);
      expect(find.text('POS Access Not Permitted'), findsOneWidget);
    });

    testWidgets('WaiterFloorStaff enters PosShell without Shift tab and renders cleanly on Mobile', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(initialLoggedIn: true);
      state.switchRole(UserRole.waiterFloorStaff);

      await tester.pumpWidget(MagiquePosApp(initialState: state));
      await tester.pumpAndSettle();

      expect(find.byType(PosShell), findsOneWidget);
      expect(find.byType(PosCountersTab), findsOneWidget);
      expect(find.text('POS Order'), findsOneWidget);
      expect(find.text('Cashier'), findsOneWidget);
      expect(find.text('Bar Queue'), findsOneWidget);
      expect(find.text('Shift'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('BarOperationsManager sees Shift tab and switches to Cashier & Bar Queue on Tablet', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1024, 768));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(initialLoggedIn: true);
      state.switchRole(UserRole.barOperationsManager);

      await tester.pumpWidget(MagiquePosApp(initialState: state));
      await tester.pumpAndSettle();

      expect(find.byType(PosShell), findsOneWidget);
      expect(find.text('Shift'), findsOneWidget);

      await tester.tap(find.text('Cashier'));
      await tester.pumpAndSettle();
      expect(find.byType(PosCashierView), findsOneWidget);

      await tester.tap(find.text('Bar Queue'));
      await tester.pumpAndSettle();
      expect(find.byType(PosBdsQueueView), findsOneWidget);

      expect(tester.takeException(), isNull);
    });

    testWidgets('Night Bar Mode toggles to Day Mode and renders split-pane POS & BDS SLA pill', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1024, 768));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(initialLoggedIn: true);
      state.switchRole(UserRole.waiterFloorStaff);

      await tester.pumpWidget(MagiquePosApp(initialState: state));
      await tester.pumpAndSettle();

      // Night Bar Mode is active by default (light_mode icon visible to switch back to Day)
      expect(find.byIcon(Icons.light_mode_rounded), findsOneWidget);
      await tester.tap(find.byIcon(Icons.light_mode_rounded));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.dark_mode_rounded), findsOneWidget);

      // Catalog + cart quantity badge works with synthetic snapshot
      final snapshot = BarWorkspaceSnapshot(
        stations: const [],
        zones: const [],
        products: [
          BarCatalogItem(
            id: 'prod-1',
            businessUnitId: 'bu-1',
            code: 'BR-01',
            name: 'Serengeti Lite',
            category: 'Beer',
            stationName: 'Main Bar',
            unitType: 'Bottle',
            trackingMode: 'CrateAndUnit',
            priceTzs: 5000,
            mainStoreUnits: 24,
            counterSealedUnits: 12,
            minReorderPoint: 4,
          ),
        ],
        recipes: const [],
        grnReceipts: const [],
        restockTransfers: const [],
        activeOrders: const [],
        stationTickets: [
          BarStationTicketModel(
            id: 'tkt-1',
            ticketNumber: 'TKT-01',
            orderId: 'ord-1',
            orderNumber: 'ORD-01',
            tableOrTabLabel: 'VIP 1',
            waiterName: 'Asha',
            paymentMode: 'PayFirst',
            paymentStatus: 'Paid',
            stationId: 'st-1',
            stationName: 'Main Bar',
            status: 'Queued',
            items: const [],
            createdAt: DateTime.now().subtract(const Duration(minutes: 5)),
          ),
        ],
        breakages: const [],
        recentShifts: const [],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: PosCountersTab(
                snapshot: snapshot,
                isSwahili: false,
                canVoidItems: false,
                darkMode: true,
                onRefresh: () async {},
                onNotify: (_, {isError = false}) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Serengeti Lite'));
      await tester.pumpAndSettle();
      expect(find.text('1x'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: PosBdsQueueView(
                snapshot: snapshot,
                isSwahili: false,
                onRefresh: () async {},
                onNotify: (_, {isError = false}) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('5m SLA'), findsOneWidget);
    });
  });
}
