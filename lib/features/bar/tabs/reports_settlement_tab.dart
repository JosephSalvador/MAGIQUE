import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens/design_tokens.dart';
import '../bar_models.dart';
import '../bar_ui_kit.dart';

/// Tab 3: Minimalist Classic Z-Report, Independent Station Settlement (Jiko / Chipsi / Shisha) & Shift Variance Ledger
class ReportsSettlementTab extends StatelessWidget {
  final BarReportsModel? reports;
  final List<BarShiftSummaryModel> fallbackShifts;
  final bool isSwahili;

  const ReportsSettlementTab({
    super.key,
    required this.reports,
    required this.fallbackShifts,
    required this.isSwahili,
  });

  @override
  Widget build(BuildContext context) {
    final sw = isSwahili;
    final r = reports;
    final shifts = r?.recentShifts ?? fallbackShifts;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Minimalist Classic KPI Ledger Strip
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _metricBox(sw ? 'MAUZO YA LEO' : 'TOTAL SALES', BarClassic.tzs(r?.totalSalesTzs ?? 0)),
            _metricBox(sw ? 'FEDHA ZILIZOKUSANYWA' : 'COLLECTED', BarClassic.tzs(r?.totalCollectedTzs ?? 0), accent: AppColors.successGreen),
            _metricBox(sw ? 'OPEN TABS (MADAI)' : 'OPEN TABS DUE', BarClassic.tzs(r?.openTabsBalanceTzs ?? 0)),
            _metricBox(
              sw ? 'UPUNGUFU WA SHIFT' : 'SHIFT SHRINKAGE',
              BarClassic.tzs(r?.totalShiftShrinkageCostTzs ?? 0),
              accent: (r?.totalShiftShrinkageCostTzs ?? 0) > 0 ? AppColors.dangerRed : BarClassic.ink,
            ),
            _metricBox(sw ? 'BREAKAGES' : 'APPROVED BREAKAGES', BarClassic.tzs(r?.totalBreakageCostTzs ?? 0)),
          ],
        ),
        const SizedBox(height: 16),

        // 2. Payment Method Breakdown (Cash vs Lipa Namba / M-Pesa / Card)
        BarClassic.card(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BarClassic.sectionLabel(sw ? 'Mgawanyo wa Malipo (Z-Report)' : 'Payment Method Breakdown (Z-Report)'),
              if (r == null || r.paymentBreakdown.isEmpty)
                Text(sw ? 'Hakuna malipo yaliyorekodiwa bado.' : 'No settled payments recorded in this period.', style: const TextStyle(fontSize: 12.5, color: BarClassic.muted))
              else
                ...r.paymentBreakdown.map((p) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('${p.paymentMethod} (${p.transactionCount} tx)', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: BarClassic.ink)),
                          Text(BarClassic.tzs(p.totalAmountTzs), style: AppTypography.tabularStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                        ],
                      ),
                    )),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 3. Per-Station Settlement Table (Separating Beer, Spirits, Cocktail, Jiko, Chipsi, Shisha)
        BarClassic.card(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BarClassic.sectionLabel(sw ? 'Hesabu Kwa Kila Counter (Station Settlement)' : 'Per-Station Revenue & Independent Settlement'),
              if (r == null || r.stationSettlements.isEmpty)
                Text(sw ? 'Hakuna data ya counters bado.' : 'No station settlements recorded yet.', style: const TextStyle(fontSize: 12.5, color: BarClassic.muted))
              else
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    headingRowHeight: 36,
                    dataRowMinHeight: 44,
                    dataRowMaxHeight: 50,
                    columnSpacing: 22,
                    headingTextStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: BarClassic.muted),
                    columns: [
                      DataColumn(label: Text(sw ? 'COUNTER' : 'STATION')),
                      DataColumn(label: Text(sw ? 'HESABU' : 'SETTLEMENT')),
                      DataColumn(label: Text(sw ? 'ODA' : 'ORDERS'), numeric: true),
                      DataColumn(label: Text(sw ? 'MAPATO' : 'REVENUE'), numeric: true),
                      DataColumn(label: Text(sw ? 'GHARAMA (COGS)' : 'COGS'), numeric: true),
                      DataColumn(label: Text(sw ? 'FAIDA' : 'MARGIN'), numeric: true),
                    ],
                    rows: r.stationSettlements.map((s) {
                      return DataRow(cells: [
                        DataCell(Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s.stationName, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: BarClassic.ink)),
                            if (s.operatorOrVendorName != null && s.operatorOrVendorName!.isNotEmpty)
                              Text(s.operatorOrVendorName!, style: const TextStyle(fontSize: 10.5, color: BarClassic.muted)),
                          ],
                        )),
                        DataCell(BarClassic.tag(
                          s.isIndependentSettlement ? (sw ? 'Inajitegemea' : 'Independent') : (sw ? 'Bar Kuu' : 'House Bar'),
                          bg: s.isIndependentSettlement ? AppColors.primaryBlueTint : BarClassic.subtleSurface,
                          fg: s.isIndependentSettlement ? AppColors.primaryBlue : BarClassic.ink,
                        )),
                        DataCell(Text('${s.ordersCount} (${s.itemsIssuedCount} items)', style: AppTypography.tabularStyle(fontSize: 12))),
                        DataCell(Text(BarClassic.tzs(s.grossRevenueTzs), style: AppTypography.tabularStyle(fontSize: 12.5, fontWeight: FontWeight.w800))),
                        DataCell(Text(BarClassic.tzs(s.estimatedCogsTzs), style: AppTypography.tabularStyle(fontSize: 12, color: BarClassic.muted))),
                        DataCell(Text(BarClassic.tzs(s.grossMarginTzs), style: AppTypography.tabularStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppColors.successGreen))),
                      ]);
                    }).toList(),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 4. Real Blind Shift Variance History (Zero mocks!)
        BarClassic.card(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BarClassic.sectionLabel(sw ? 'Historia ya Makabidhiano ya Shift & Upungufu' : 'Shift Handover & Variance Ledger'),
              if (shifts.isEmpty)
                Text(sw ? 'Hakuna shift zilizofungwa bado.' : 'No closed shift handovers yet.', style: const TextStyle(fontSize: 12.5, color: BarClassic.muted))
              else
                ...shifts.map((sh) {
                  final clean = sh.status == 'ClosedClean';
                  return Container(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9)))),
                    child: Row(
                      children: [
                        BarClassic.tag(
                          clean ? 'CLEAN' : 'VARIANCE',
                          bg: clean ? AppColors.successBg : AppColors.dangerBg,
                          fg: clean ? AppColors.successGreen : AppColors.dangerRed,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${sh.shiftCode} · ${sh.stationName}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: BarClassic.ink)),
                              Text('${sh.outgoingUserName} → ${sh.incomingUserName ?? '—'} · ${sh.lineCount} SKUs', style: const TextStyle(fontSize: 11, color: BarClassic.muted)),
                            ],
                          ),
                        ),
                        Text(
                          clean ? '0 TZS' : '-${BarClassic.tzs(sh.totalVarianceCostTzs)}',
                          style: AppTypography.tabularStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: clean ? AppColors.successGreen : AppColors.dangerRed,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
            ],
          ),
        ),
      ],
    );
  }

  Widget _metricBox(String label, String value, {Color accent = BarClassic.ink}) {
    return SizedBox(
      width: 205,
      child: BarClassic.card(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 0.7, color: BarClassic.muted)),
            const SizedBox(height: 6),
            Text(value, style: AppTypography.tabularStyle(fontSize: 15, fontWeight: FontWeight.w800, color: accent)),
          ],
        ),
      ),
    );
  }
}
