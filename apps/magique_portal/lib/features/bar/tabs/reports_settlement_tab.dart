import 'package:flutter/material.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_bar_ui/magique_bar_ui.dart';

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
        // 1. Balanced Responsive KPI Strip (100% full width edge-to-edge)
        LayoutBuilder(
          builder: (ctx, box) {
            final metrics = [
              _metricBox(sw ? 'MAUZO YA LEO' : 'TOTAL SALES', BarClassic.tzs(r?.totalSalesTzs ?? 0)),
              _metricBox(sw ? 'FEDHA ZILIZOKUSANYWA' : 'COLLECTED', BarClassic.tzs(r?.totalCollectedTzs ?? 0), accent: AppColors.successGreen),
              _metricBox(sw ? 'OPEN TABS (MADAI)' : 'OPEN TABS DUE', BarClassic.tzs(r?.openTabsBalanceTzs ?? 0)),
              _metricBox(
                sw ? 'UPUNGUFU WA SHIFT' : 'SHIFT SHRINKAGE',
                BarClassic.tzs(r?.totalShiftShrinkageCostTzs ?? 0),
                accent: (r?.totalShiftShrinkageCostTzs ?? 0) > 0 ? AppColors.dangerRed : BarClassic.ink,
              ),
              _metricBox(sw ? 'BREAKAGES' : 'APPROVED BREAKAGES', BarClassic.tzs(r?.totalBreakageCostTzs ?? 0)),
            ];
            if (box.maxWidth >= 700) {
              return Row(
                children: [
                  for (int i = 0; i < metrics.length; i++) ...[
                    Expanded(child: metrics[i]),
                    if (i < metrics.length - 1) const SizedBox(width: 10),
                  ],
                ],
              );
            }
            final cardW = box.maxWidth >= 560 ? (box.maxWidth - 10) / 2 : box.maxWidth;
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: metrics.map((m) => SizedBox(width: cardW, child: m)).toList(),
            );
          },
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
        MagiqueDataTable<BarStationSettlementModel>(
          items: r?.stationSettlements ?? const [],
          itemId: (s) => s.stationId.isNotEmpty ? s.stationId : s.stationName,
          title: sw
              ? 'Hesabu Kwa Kila Counter (Station Settlement)'
              : 'Per-Station Revenue & Independent Settlement',
          isSwahili: sw,
          showDensityToggle: true,
          availablePageSizes: const [10, 20, 50],
          initialPageSize: 10,
          emptyTitle: sw
              ? 'Hakuna data ya counters bado.'
              : 'No station settlements recorded yet.',
          searchHint: sw ? 'Tafuta counter au mwendeshaji...' : 'Search station or operator...',
          searchMatcher: (s, q) =>
              s.stationName.toLowerCase().contains(q) ||
              s.stationCode.toLowerCase().contains(q) ||
              (s.operatorOrVendorName != null &&
                  s.operatorOrVendorName!.toLowerCase().contains(q)),
          onRowTap: (s) => _showStationSettlementDrawer(context, s, sw),
          columns: [
            MagiqueTableColumn<BarStationSettlementModel>(
              id: 'station',
              label: sw ? 'COUNTER' : 'STATION',
              sortable: true,
              comparator: (a, b) => a.stationName.compareTo(b.stationName),
              cellBuilder: (ctx, s) => Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.stationName,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: BarClassic.ink,
                    ),
                  ),
                  if (s.operatorOrVendorName != null && s.operatorOrVendorName!.isNotEmpty)
                    Text(
                      s.operatorOrVendorName!,
                      style: const TextStyle(fontSize: 10.5, color: BarClassic.muted),
                    ),
                ],
              ),
            ),
            MagiqueTableColumn<BarStationSettlementModel>(
              id: 'settlement',
              label: sw ? 'HESABU' : 'SETTLEMENT',
              sortable: true,
              comparator: (a, b) => (a.isIndependentSettlement ? 1 : 0)
                  .compareTo(b.isIndependentSettlement ? 1 : 0),
              cellBuilder: (ctx, s) => BarClassic.tag(
                s.isIndependentSettlement
                    ? (sw ? 'Inajitegemea' : 'Independent')
                    : (sw ? 'Bar Kuu' : 'House Bar'),
                bg: s.isIndependentSettlement
                    ? AppColors.primaryBlueTint
                    : BarClassic.subtleSurface,
                fg: s.isIndependentSettlement ? AppColors.primaryBlue : BarClassic.ink,
              ),
            ),
            MagiqueTableColumn<BarStationSettlementModel>(
              id: 'orders',
              label: sw ? 'ODA' : 'ORDERS',
              numeric: true,
              sortable: true,
              comparator: (a, b) => a.ordersCount.compareTo(b.ordersCount),
              cellBuilder: (ctx, s) => Text(
                '${s.ordersCount} (${s.itemsIssuedCount} items)',
                style: AppTypography.tabularStyle(fontSize: 12),
              ),
            ),
            MagiqueTableColumn<BarStationSettlementModel>(
              id: 'revenue',
              label: sw ? 'MAPATO' : 'REVENUE',
              numeric: true,
              sortable: true,
              comparator: (a, b) => a.grossRevenueTzs.compareTo(b.grossRevenueTzs),
              cellBuilder: (ctx, s) => Text(
                BarClassic.tzs(s.grossRevenueTzs),
                style: AppTypography.tabularStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            MagiqueTableColumn<BarStationSettlementModel>(
              id: 'cogs',
              label: sw ? 'GHARAMA (COGS)' : 'COGS',
              numeric: true,
              sortable: true,
              comparator: (a, b) => a.estimatedCogsTzs.compareTo(b.estimatedCogsTzs),
              cellBuilder: (ctx, s) => Text(
                BarClassic.tzs(s.estimatedCogsTzs),
                style: AppTypography.tabularStyle(fontSize: 12, color: BarClassic.muted),
              ),
            ),
            MagiqueTableColumn<BarStationSettlementModel>(
              id: 'margin',
              label: sw ? 'FAIDA' : 'MARGIN',
              numeric: true,
              sortable: true,
              comparator: (a, b) => a.grossMarginTzs.compareTo(b.grossMarginTzs),
              cellBuilder: (ctx, s) => Text(
                BarClassic.tzs(s.grossMarginTzs),
                style: AppTypography.tabularStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.successGreen,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // 4. Real Blind Shift Variance History (MagiqueDataTable + Right Panel Slide-Over)
        MagiqueDataTable<BarShiftSummaryModel>(
          items: shifts,
          itemId: (sh) => sh.id.isNotEmpty ? sh.id : sh.shiftCode,
          title: sw
              ? 'Historia ya Makabidhiano ya Shift & Upungufu'
              : 'Shift Handover & Variance Ledger',
          isSwahili: sw,
          showDensityToggle: true,
          availablePageSizes: const [10, 20, 50],
          initialPageSize: 10,
          emptyTitle: sw
              ? 'Hakuna shift zilizofungwa bado.'
              : 'No closed shift handovers yet.',
          searchHint: sw
              ? 'Tafuta shift, counter, au mfanyakazi...'
              : 'Search shift code, station, or staff...',
          searchMatcher: (sh, q) =>
              sh.shiftCode.toLowerCase().contains(q) ||
              sh.stationName.toLowerCase().contains(q) ||
              sh.outgoingUserName.toLowerCase().contains(q) ||
              (sh.incomingUserName != null &&
                  sh.incomingUserName!.toLowerCase().contains(q)),
          onRowTap: (sh) => _showShiftDetailDrawer(context, sh, sw),
          columns: [
            MagiqueTableColumn<BarShiftSummaryModel>(
              id: 'shift_code',
              label: sw ? 'MSIMBO WA SHIFT & KAUNTA' : 'SHIFT CODE & STATION',
              sortable: true,
              comparator: (a, b) => a.shiftCode.compareTo(b.shiftCode),
              cellBuilder: (ctx, sh) => Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${sh.shiftCode} · ${sh.stationName}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: BarClassic.ink,
                    ),
                  ),
                  Text(
                    '${sh.lineCount} SKUs Audited',
                    style: const TextStyle(fontSize: 11, color: BarClassic.muted),
                  ),
                ],
              ),
            ),
            MagiqueTableColumn<BarShiftSummaryModel>(
              id: 'handover_staff',
              label: sw ? 'MAKABIDHIANO (STAFF)' : 'HANDOVER CUSTODY',
              sortable: true,
              comparator: (a, b) => a.outgoingUserName.compareTo(b.outgoingUserName),
              cellBuilder: (ctx, sh) => Text(
                '${sh.outgoingUserName} → ${sh.incomingUserName ?? "—"}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: BarClassic.ink,
                ),
              ),
            ),
            MagiqueTableColumn<BarShiftSummaryModel>(
              id: 'status',
              label: sw ? 'HALI YA SHIFT' : 'AUDIT STATUS',
              sortable: true,
              comparator: (a, b) => a.status.compareTo(b.status),
              cellBuilder: (ctx, sh) {
                final clean = sh.status == 'ClosedClean';
                return BarClassic.tag(
                  clean ? 'CLEAN' : 'VARIANCE',
                  bg: clean ? AppColors.successBg : AppColors.dangerBg,
                  fg: clean ? AppColors.successGreen : AppColors.dangerRed,
                );
              },
            ),
            MagiqueTableColumn<BarShiftSummaryModel>(
              id: 'variance_cost',
              label: sw ? 'UPUNGUFU (TZS)' : 'VARIANCE LOSS',
              numeric: true,
              sortable: true,
              comparator: (a, b) => a.totalVarianceCostTzs.compareTo(b.totalVarianceCostTzs),
              cellBuilder: (ctx, sh) {
                final clean = sh.status == 'ClosedClean';
                return Text(
                  clean ? '0 TZS' : '-${BarClassic.tzs(sh.totalVarianceCostTzs)}',
                  style: AppTypography.tabularStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: clean ? AppColors.successGreen : AppColors.dangerRed,
                  ),
                );
              },
            ),
          ],
        ),
      ],
    );
  }

  void _showStationSettlementDrawer(
    BuildContext context,
    BarStationSettlementModel s,
    bool sw,
  ) {
    final marginPct = s.grossRevenueTzs > 0
        ? ((s.grossMarginTzs / s.grossRevenueTzs) * 100).toStringAsFixed(1)
        : '0.0';

    MagiqueDetailDrawer.show(
      context,
      title: s.stationName,
      subtitle: s.operatorOrVendorName ?? s.stationCode,
      icon: Icons.storefront_rounded,
      iconColor: AppColors.primaryBlue,
      badge: BarClassic.tag(
        s.isIndependentSettlement
            ? (sw ? 'Inajitegemea' : 'Independent')
            : (sw ? 'Bar Kuu' : 'House Bar'),
        bg: s.isIndependentSettlement ? AppColors.primaryBlueTint : BarClassic.subtleSurface,
        fg: s.isIndependentSettlement ? AppColors.primaryBlue : BarClassic.ink,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MagiqueDetailSection(
            title: sw ? 'Muhtasari wa Mapato & Faida' : 'Station Revenue & Profitability',
            children: [
              MagiqueDetailKeyValueRow(
                label: sw ? 'Idadi ya Oda' : 'Total Orders',
                value: '${s.ordersCount} (${s.itemsIssuedCount} items)',
                isTabular: true,
              ),
              MagiqueDetailKeyValueRow(
                label: sw ? 'Mapato Ghafi (Revenue)' : 'Gross Revenue',
                value: BarClassic.tzs(s.grossRevenueTzs),
                isTabular: true,
              ),
              MagiqueDetailKeyValueRow(
                label: sw ? 'Gharama za Bidhaa (COGS)' : 'Estimated COGS',
                value: BarClassic.tzs(s.estimatedCogsTzs),
                isTabular: true,
              ),
              MagiqueDetailKeyValueRow(
                label: sw ? 'Faida Ghafi (Gross Margin)' : 'Gross Margin',
                value: '${BarClassic.tzs(s.grossMarginTzs)} ($marginPct%)',
                isTabular: true,
                valueColor: AppColors.successGreen,
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showShiftDetailDrawer(
    BuildContext context,
    BarShiftSummaryModel sh,
    bool sw,
  ) {
    final clean = sh.status == 'ClosedClean';
    MagiqueDetailDrawer.show(
      context,
      title: sh.shiftCode,
      subtitle: sh.stationName,
      icon: Icons.fact_check_rounded,
      iconColor: clean ? AppColors.successGreen : AppColors.dangerRed,
      badge: BarClassic.tag(
        clean ? 'CLEAN' : 'VARIANCE',
        bg: clean ? AppColors.successBg : AppColors.dangerBg,
        fg: clean ? AppColors.successGreen : AppColors.dangerRed,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MagiqueDetailSection(
            title: sw ? 'Taarifa za Makabidhiano ya Shift' : 'Blind Shift Handover Audit',
            children: [
              MagiqueDetailKeyValueRow(
                label: sw ? 'Kaunta (Station)' : 'Counter Station',
                value: sh.stationName,
              ),
              MagiqueDetailKeyValueRow(
                label: sw ? 'Mfanyakazi Anayetoka' : 'Outgoing Custodian',
                value: sh.outgoingUserName,
              ),
              MagiqueDetailKeyValueRow(
                label: sw ? 'Mfanyakazi Anayeingia' : 'Incoming Custodian',
                value: sh.incomingUserName ?? '—',
              ),
              MagiqueDetailKeyValueRow(
                label: sw ? 'Bidhaa Zilizohakikiwa' : 'Audited SKUs',
                value: '${sh.lineCount} SKUs',
                isTabular: true,
              ),
              MagiqueDetailKeyValueRow(
                label: sw ? 'Thamani ya Upungufu (Variance)' : 'Total Variance Loss',
                value: clean ? '0 TZS' : '-${BarClassic.tzs(sh.totalVarianceCostTzs)}',
                isTabular: true,
                valueColor: clean ? AppColors.successGreen : AppColors.dangerRed,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _metricBox(String label, String value, {Color accent = BarClassic.ink}) {
    return BarClassic.card(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 0.7, color: BarClassic.muted), overflow: TextOverflow.ellipsis),
          const SizedBox(height: 6),
          Text(value, style: AppTypography.tabularStyle(fontSize: 15, fontWeight: FontWeight.w800, color: accent)),
        ],
      ),
    );
  }
}
