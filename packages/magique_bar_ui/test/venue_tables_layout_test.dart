import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_bar_ui/widgets/bar_visual_floor_map.dart';
import 'package:magique_core/magique_core.dart';

void main() {
  testWidgets(
      'BarVisualFloorMap sorts tables naturally, filters live, and toggles Compact mode',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(1100, 820));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final snapshot = BarWorkspaceSnapshot(
      stations: const [],
      zones: const [
        VenueZoneModel(
          id: 'z-1',
          code: 'ZN-MAIN',
          name: 'Main Hall',
          paymentMode: 'OpenTab',
          tables: [
            VenueTableModel(
                id: 't10',
                venueZoneId: 'z-1',
                label: 'T-10',
                capacity: 4,
                hasOpenTab: false,
                activeTabTotalTzs: 0),
            VenueTableModel(
                id: 't2',
                venueZoneId: 'z-1',
                label: 'T-2',
                capacity: 4,
                hasOpenTab: true,
                activeTabTotalTzs: 25000,
                floorStatus: 'Occupied'),
            VenueTableModel(
                id: 't1',
                venueZoneId: 'z-1',
                label: 'T-1',
                capacity: 2,
                hasOpenTab: false,
                activeTabTotalTzs: 0),
          ],
        ),
      ],
      products: const [],
      recipes: const [],
      grnReceipts: const [],
      restockTransfers: const [],
      activeOrders: const [],
      stationTickets: const [],
      breakages: const [],
      recentShifts: const [],
    );

    VenueTableModel? picked;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BarVisualFloorMap(
            snapshot: snapshot,
            isSwahili: false,
            onSelectTable: (t, _) => picked = t,
            onSelectBarCounter: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Natural sort: T-1 and T-2 appear before T-10
    final t2Dx = tester.getTopLeft(find.text('T-2')).dx;
    final t10Dx = tester.getTopLeft(find.text('T-10')).dx;
    expect(t2Dx, lessThan(t10Dx));

    // Toggle Compact view mode cleanly
    await tester.tap(find.text('Compact'));
    await tester.pumpAndSettle();
    expect(find.text('T-10'), findsOneWidget);

    // Search filters live and tapping selects table
    await tester.enterText(find.byType(TextField), '10');
    await tester.pumpAndSettle();
    expect(find.text('T-10'), findsOneWidget);
    expect(find.text('T-2'), findsNothing);

    await tester.tap(find.text('T-10'));
    await tester.pumpAndSettle();
    expect(picked?.label, 'T-10');
  });

  testWidgets('BarVisualFloorMap scrolls tables on short terminal viewports',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final tables = List.generate(
      36,
      (index) => VenueTableModel(
        id: 'table-${index + 1}',
        venueZoneId: 'z-scroll',
        label: 'T-${index + 1}',
        capacity: 4,
        hasOpenTab: false,
        activeTabTotalTzs: 0,
      ),
    );
    final snapshot = BarWorkspaceSnapshot(
      stations: const [],
      zones: [
        VenueZoneModel(
          id: 'z-scroll',
          code: 'ZN-SCROLL',
          name: 'Main Hall',
          paymentMode: 'OpenTab',
          tables: tables,
        ),
      ],
      products: const [],
      recipes: const [],
      grnReceipts: const [],
      restockTransfers: const [],
      activeOrders: const [],
      stationTickets: const [],
      breakages: const [],
      recentShifts: const [],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BarVisualFloorMap(
            snapshot: snapshot,
            isSwahili: false,
            onSelectTable: (_, __) {},
            onSelectBarCounter: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final scrollable = find
        .descendant(
          of: find.byType(SingleChildScrollView),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.text('T-36'),
      240,
      scrollable: scrollable,
    );
    expect(tester.getTopLeft(find.text('T-36')).dy, lessThan(600));
  });
}
