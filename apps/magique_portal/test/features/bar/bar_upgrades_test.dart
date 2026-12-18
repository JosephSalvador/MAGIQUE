import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_core/core/models/bar_models.dart';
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
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ReportsSettlementTab(
              reports: reports,
              fallbackShifts: [],
              isSwahili: false,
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
}
