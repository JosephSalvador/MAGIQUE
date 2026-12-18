import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_portal/features/bar/tabs/bar_venue_setup_tab.dart';
import 'package:magique_portal/features/bar/tabs/reports_settlement_tab.dart';

void main() {
  testWidgets('ReportsSettlementTab renders Peak Hours & Counter Prep Speed card', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1100, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    const reports = BarReportsModel(
      totalSalesTzs: 250000,
      totalCollectedTzs: 200000,
      openTabsBalanceTzs: 50000,
      totalBreakageCostTzs: 0,
      totalShiftShrinkageCostTzs: 0,
      paymentBreakdown: [
        BarPaymentBreakdownModel(paymentMethod: 'M-Pesa', transactionCount: 5, totalAmountTzs: 200000),
      ],
      stationSettlements: [],
      recentShifts: [],
      hourlyBreakdown: [
        BarHourlyBreakdownModel(hour: 21, orderCount: 8, revenueTzs: 180000),
        BarHourlyBreakdownModel(hour: 22, orderCount: 4, revenueTzs: 70000),
      ],
      stationSlaStats: [
        BarStationSlaModel(stationId: 's1', stationName: 'Main Bar', ticketsIssued: 12, avgPrepMinutes: 2.4),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ReportsSettlementTab(
              reports: reports,
              fallbackShifts: [],
              isSwahili: false,
              selectedRange: DateTimeRange(
                start: DateTime(2026, 1, 1),
                end: DateTime(2026, 1, 1),
              ),
              isRefreshing: false,
              onRangeChanged: (_) {},
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Detailed'));
    await tester.pumpAndSettle();
    expect(find.text('PEAK HOURS'), findsOneWidget);
    expect(find.text('Peak: 21:00 (8)'), findsOneWidget);
    expect(find.text('Main Bar: 12 · 2.4m'), findsOneWidget);
  });

  testWidgets('BarVenueSetupTab allows adding and minimizing tables on existing zones', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1300, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    const snapshot = BarWorkspaceSnapshot(
      businessUnitId: 'bu-1',
      stations: [],
      zones: [
        VenueZoneModel(
          id: 'z-vip',
          code: 'ZN-VIP',
          name: 'VIP Lounge',
          paymentMode: 'OpenTab',
          tables: [
            VenueTableModel(id: 't1', venueZoneId: 'z-vip', label: 'VIP-01', capacity: 4, hasOpenTab: true, activeTabTotalTzs: 50000),
            VenueTableModel(id: 't2', venueZoneId: 'z-vip', label: 'VIP-02', capacity: 4, hasOpenTab: false, activeTabTotalTzs: 0),
            VenueTableModel(id: 't3', venueZoneId: 'z-vip', label: 'VIP-03', capacity: 4, hasOpenTab: false, activeTabTotalTzs: 0),
          ],
        ),
      ],
      products: [],
      recipes: [],
      grnReceipts: [],
      restockTransfers: [],
      activeOrders: [],
      stationTickets: [],
      breakages: [],
      recentShifts: [],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: BarVenueSetupTab(
              snapshot: snapshot,
              isSwahili: false,
              canManageSetup: true,
              onRefresh: () async {},
              onNotify: (_, {isError = false}) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('VIP Lounge'), findsOneWidget);
    expect(find.text('Add'), findsOneWidget);
    expect(find.text('Minimize'), findsOneWidget);

    // Open Add Tables dialog
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(find.text('Add Tables · VIP Lounge'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    // Open Minimize Tables dialog — only 2 idle tables removable (VIP-01 has open tab)
    await tester.tap(find.text('Minimize'));
    await tester.pumpAndSettle();
    expect(find.text('Minimize Tables · VIP Lounge'), findsOneWidget);
    expect(find.textContaining('Idle & removable: 2'), findsOneWidget);
    expect(find.text('VIP-03'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    // Open Manage All Tables panel
    await tester.tap(find.byIcon(Icons.tune_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Manage Tables · VIP Lounge'), findsOneWidget);
    expect(find.text('+1'), findsOneWidget);
    expect(find.text('+5'), findsOneWidget);
    expect(find.text('-1'), findsOneWidget);
    expect(find.text('-5'), findsOneWidget);
  });
}
