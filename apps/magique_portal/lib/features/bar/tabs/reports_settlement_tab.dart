import 'package:flutter/material.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_bar_ui/magique_bar_ui.dart';

/// Shift Cash, Station Totals & Shift History — with Summary (Muhtasari) & Detailed (Undani) modes.
class ReportsSettlementTab extends StatefulWidget {
  final BarReportsModel? reports;
  final List<BarShiftSummaryModel> fallbackShifts;
  final bool isSwahili;
  final DateTimeRange selectedRange;
  final bool isRefreshing;
  final ValueChanged<DateTimeRange> onRangeChanged;

  const ReportsSettlementTab({
    super.key,
    required this.reports,
    required this.fallbackShifts,
    required this.isSwahili,
    required this.selectedRange,
    required this.isRefreshing,
    required this.onRangeChanged,
  });

  @override
  State<ReportsSettlementTab> createState() => _ReportsSettlementTabState();
}

class _ReportsSettlementTabState extends State<ReportsSettlementTab> {
  int _viewMode = 0; // 0 = Muhtasari (Summary), 1 = Undani (Detailed)

  String _formatRange(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    final start = localizations.formatMediumDate(widget.selectedRange.start);
    final end = localizations.formatMediumDate(widget.selectedRange.end);
    return start == end ? start : '$start – $end';
  }

  Future<void> _chooseRange(String choice) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    late DateTimeRange range;
    switch (choice) {
      case 'today':
        range = DateTimeRange(start: today, end: now);
        break;
      case 'yesterday':
        final yesterday = today.subtract(const Duration(days: 1));
        range = DateTimeRange(start: yesterday, end: today.subtract(const Duration(milliseconds: 1)));
        break;
      case '7days':
        range = DateTimeRange(start: today.subtract(const Duration(days: 6)), end: now);
        break;
      case '30days':
        range = DateTimeRange(start: today.subtract(const Duration(days: 29)), end: now);
        break;
      default:
        final selected = await showDateRangePicker(
          context: context,
          firstDate: DateTime(2018),
          lastDate: today,
          initialDateRange: DateTimeRange(
            start: widget.selectedRange.start,
            end: widget.selectedRange.end.isAfter(today) ? today : widget.selectedRange.end,
          ),
          helpText: widget.isSwahili ? 'Chagua kipindi cha ripoti' : 'Choose report period',
          saveText: widget.isSwahili ? 'TUMIA' : 'APPLY',
        );
        if (selected == null) return;
        range = DateTimeRange(
          start: DateTime(selected.start.year, selected.start.month, selected.start.day),
          end: DateTime(selected.end.year, selected.end.month, selected.end.day, 23, 59, 59, 999),
        );
    }
    widget.onRangeChanged(range);
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;
    final r = widget.reports;
    final shifts = r?.recentShifts ?? widget.fallbackShifts;
    final openTabs = r?.openTabsBalanceTzs ?? 0;
    final shortage = r?.totalShiftShrinkageCostTzs ?? 0;
    final breakage = r?.totalBreakageCostTzs ?? 0;
    final totalSales = r?.totalSalesTzs ?? 0;
    final totalCollected = r?.totalCollectedTzs ?? 0;

    final bool hasShortage = shortage > 0;
    final bool hasAttention = !hasShortage && (openTabs > 0 || breakage > 0);
    final Color healthBg = hasShortage
        ? AppColors.dangerBg
        : hasAttention
            ? AppColors.warningBg
            : AppColors.successBg;
    final Color healthFg = hasShortage
        ? AppColors.dangerRed
        : hasAttention
            ? AppColors.warningAmber
            : AppColors.successGreen;
    final IconData healthIcon = hasShortage
        ? Icons.error_rounded
        : hasAttention
            ? Icons.warning_amber_rounded
            : Icons.verified_rounded;
    final String healthTitle = hasShortage
        ? (sw ? '🔴 Kuna Upungufu: ${BarClassic.tzs(shortage)}' : '🔴 Shortage Detected: ${BarClassic.tzs(shortage)}')
        : hasAttention
            ? (sw
                ? '🟡 Angalia Kidogo: Bili Mezani ${BarClassic.tzs(openTabs)}'
                : '🟡 Attention: Open Tabs ${BarClassic.tzs(openTabs)}')
            : (sw ? '🟢 Hali ya Siku: SAWA KABISA' : '🟢 Daily Status: ALL CLEAN');
    final String healthSub = hasShortage
        ? (sw
            ? 'Bonyeza "Undani" kukagua zamu na bidhaa zenye tofauti.'
            : 'Switch to "Detailed" to inspect affected shifts and items.')
        : hasAttention
            ? (sw
                ? 'Kuna bili za meza ambazo bado hazijafungwa au chupa zilizovunjika.'
                : 'Some table bills are still open or breakage was recorded.')
            : (sw
                ? 'Mauzo, fedha na stoo zote zinalingana vizuri.'
                : 'Sales, cash collections, and stock counts all match.');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            PopupMenuButton<String>(
              onSelected: _chooseRange,
              itemBuilder: (_) => [
                PopupMenuItem(value: 'today', child: Text(sw ? 'Leo' : 'Today')),
                PopupMenuItem(value: 'yesterday', child: Text(sw ? 'Jana' : 'Yesterday')),
                PopupMenuItem(value: '7days', child: Text(sw ? 'Siku 7 zilizopita' : 'Last 7 days')),
                PopupMenuItem(value: '30days', child: Text(sw ? 'Siku 30 zilizopita' : 'Last 30 days')),
                PopupMenuItem(value: 'custom', child: Text(sw ? 'Chagua tarehe…' : 'Choose dates…')),
              ],
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.borderLight),
                  borderRadius: BorderRadius.circular(10),
                  color: Theme.of(context).colorScheme.surface,
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.date_range_outlined, size: 18),
                  const SizedBox(width: 8),
                  Text('${sw ? 'Kipindi' : 'Period'}: ${_formatRange(context)}'),
                  const SizedBox(width: 4),
                  const Icon(Icons.arrow_drop_down, size: 20),
                ]),
              ),
            ),
            if (widget.isRefreshing)
              const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
          ],
        ),
        const SizedBox(height: 12),
        if (r != null && r.receipts.isNotEmpty)
          ExpansionTile(
            leading: const Icon(Icons.receipt_long),
            title: Text(sw ? 'Oda na risiti' : 'Orders and receipts'),
            children: [
              SizedBox(
                height: 300,
                child: ListView.builder(
                  primary: false,
                  itemCount: r.receipts.length,
                  itemBuilder: (_, index) {
                    final row = r.receipts[index];
                    return ListTile(
                      title: Text(row['reference'].toString()),
                      subtitle: Text("${row['venue']} · ${row['label']} · ${row['paymentStatus']}"),
                      trailing: Text(BarClassic.tzs(row['amountTzs'] as num)),
                      onTap: () => showDialog<void>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          scrollable: true,
                          title: SelectableText(row['reference'].toString()),
                          content: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text("${row['venue']} · ${row['label']}"),
                              const Divider(),
                              for (final item in row['items'] ?? const [])
                                Text("${item['quantity']} × ${item['itemName']}   ${BarClassic.tzs(item['lineTotalTzs'])}"),
                              const Divider(),
                              Text("${sw ? 'Punguzo' : 'Discount'}  ${BarClassic.tzs(row['discount'] ?? 0)}"),
                              Text("${sw ? 'Jumla' : 'Total'}  ${BarClassic.tzs(row['amountTzs'])}"),
                              Text("${sw ? 'Imelipwa' : 'Paid'}  ${BarClassic.tzs(row['paid'] ?? 0)}"),
                            ],
                          ),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(sw ? 'Funga' : 'Close')),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        // 0. Mode Switcher: Muhtasari (Summary) vs Undani (Detailed)
        Wrap(
          spacing: 10,
          runSpacing: 8,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SegmentedButton<int>(
              segments: [
                ButtonSegment(
                  value: 0,
                  icon: const Icon(Icons.dashboard_outlined, size: 16),
                  label: Text(sw ? 'Muhtasari (Summary)' : 'Summary'),
                ),
                ButtonSegment(
                  value: 1,
                  icon: const Icon(Icons.table_chart_outlined, size: 16),
                  label: Text(sw ? 'Undani (Detailed)' : 'Detailed'),
                ),
              ],
              selected: {_viewMode},
              onSelectionChanged: (sel) => setState(() => _viewMode = sel.first),
            ),
            Text(
              sw
                  ? '${shifts.length} zamu · ${(r?.stationSettlements.length ?? 0)} kaunta'
                  : '${shifts.length} shifts · ${(r?.stationSettlements.length ?? 0)} counters',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: BarClassic.muted),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Traffic-Light Daily Health Banner
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: healthBg,
            borderRadius: AppRadius.radiusMd,
            border: Border.all(color: healthFg.withValues(alpha: 0.35)),
          ),
          child: Row(
            children: [
              Icon(healthIcon, color: healthFg, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      healthTitle,
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: healthFg),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      healthSub,
                      style: const TextStyle(fontSize: 12, color: BarClassic.ink),
                    ),
                  ],
                ),
              ),
              if (_viewMode == 0)
                TextButton(
                  onPressed: () => setState(() => _viewMode = 1),
                  child: Text(
                    sw ? 'Angalia Undani →' : 'View Detailed →',
                    style: TextStyle(fontWeight: FontWeight.w800, color: healthFg),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 1. Balanced Responsive KPI Strip
        LayoutBuilder(
          builder: (ctx, box) {
            final metrics = [
              _metricBox(sw ? 'JUMLA YA MAUZO' : 'TOTAL SALES', BarClassic.tzs(totalSales)),
              _metricBox(
                sw ? 'FEDHA ZILIZOPOKELEWA' : 'COLLECTED',
                BarClassic.tzs(totalCollected),
                accent: TrafficLightTone.green.foreground,
              ),
              _metricBox(
                sw ? 'BILI MEZANI' : 'OPEN TABS',
                BarClassic.tzs(openTabs),
                accent: openTabs > 0 ? TrafficLightTone.amber.foreground : BarClassic.ink,
              ),
              _metricBox(
                sw ? 'UPUNGUFU' : 'SHORTAGE',
                BarClassic.tzs(shortage),
                accent: shortage > 0 ? TrafficLightTone.red.foreground : TrafficLightTone.green.foreground,
              ),
              if (_viewMode == 1)
                _metricBox(
                  sw ? 'ZIMEVUNJIKA' : 'BREAKAGE',
                  BarClassic.tzs(breakage),
                  accent: breakage > 0 ? TrafficLightTone.red.foreground : BarClassic.ink,
                ),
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

        if (r != null && r.staffSummary.isNotEmpty) ...[
          BarClassic.card(
            padding: const EdgeInsets.all(12),
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              leading: const Icon(Icons.people_outline),
              title: Text(sw ? 'Hesabu za wafanyakazi' : 'Staff balances'),
              subtitle: Text(sw
                  ? 'Malipo kwa mpokeaji. Bili za kipindi hiki kwa mhudumu.'
                  : 'Payments by cashier. Unpaid bills opened this period by waiter.'),
              children: [
                for (final row in r.staffSummary)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(row.name),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${sw ? "Taslimu" : "Cash"}  ${BarClassic.tzs(row.cash)}'),
                        Text('${sw ? "Malipo mengine" : "Other payments"}  ${BarClassic.tzs(row.other)}'),
                        if (row.outstanding > 0)
                          Text('${sw ? "Bili wazi" : "Unpaid bills"}  ${BarClassic.tzs(row.outstanding)}',
                              style: const TextStyle(fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],

        // 2. Shift Cash / Payment Breakdown (with simple progress bars in Summary)
        BarClassic.card(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BarClassic.sectionLabel(sw ? 'Mgawanyo wa Malipo' : 'Payment Breakdown'),
              if (r == null || r.paymentBreakdown.isEmpty)
                Text(
                  sw ? 'Hakuna malipo bado.' : 'No payments yet.',
                  style: const TextStyle(fontSize: 12.5, color: BarClassic.muted),
                )
              else
                ...r.paymentBreakdown.map((p) {
                  final ratio = totalCollected > 0 ? (p.totalAmountTzs / totalCollected).clamp(0.0, 1.0) : 0.0;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${p.paymentMethod} (${p.transactionCount})',
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: BarClassic.ink),
                            ),
                            Text(
                              BarClassic.tzs(p.totalAmountTzs),
                              style: AppTypography.tabularStyle(fontSize: 13, fontWeight: FontWeight.w800),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: ratio,
                            minHeight: 6,
                            backgroundColor: BarClassic.subtleSurface,
                            valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primaryBlue),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // SUMMARY MODE: Clean Station Cards + Latest Shift Pill
        if (_viewMode == 0) ...[
          if (r != null && r.stationSettlements.isNotEmpty) ...[
            BarClassic.card(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  BarClassic.sectionLabel(sw ? 'Muhtasari wa Kaunta' : 'Counter Summary'),
                  const SizedBox(height: 6),
                  ...r.stationSettlements.map((st) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            const Icon(Icons.storefront_outlined, size: 17, color: AppColors.primaryBlue),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${st.stationName} (${st.ordersCount} ${sw ? "oda" : "orders"})',
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: BarClassic.ink),
                              ),
                            ),
                            Text(
                              BarClassic.tzs(st.grossRevenueTzs),
                              style: AppTypography.tabularStyle(fontSize: 13, fontWeight: FontWeight.w800),
                            ),
                          ],
                        ),
                      )),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],
          if (shifts.isNotEmpty)
            BarClassic.card(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const Icon(Icons.history_rounded, size: 18, color: AppColors.primaryBlue),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${sw ? "Zamu ya Mwisho" : "Latest Shift"}: ${shifts.first.shiftCode} · ${shifts.first.stationName}',
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: BarClassic.ink),
                        ),
                        Text(
                          '${shifts.first.outgoingUserName} → ${shifts.first.incomingUserName ?? "—"}',
                          style: const TextStyle(fontSize: 11.5, color: BarClassic.muted),
                        ),
                      ],
                    ),
                  ),
                  MagiqueStatusBadge.trafficLight(
                    status: shifts.first.status == 'ClosedClean'
                        ? (sw ? 'SAWA' : 'CLEAN')
                        : (sw ? 'UPUNGUFU' : 'SHORTAGE'),
                    tone: shifts.first.status == 'ClosedClean'
                        ? TrafficLightTone.green
                        : TrafficLightTone.red,
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: () => setState(() => _viewMode = 1),
                    child: Text(sw ? 'Undani' : 'Details'),
                  ),
                ],
              ),
            ),
        ] else ...[
          // DETAILED MODE: Peak Hours + Full Station Table + Full Shift History Table
          if (r != null) ...[
            _buildPeakHoursCard(r, sw),
            const SizedBox(height: 14),
          ],

          // 3. Per-Station Totals Table
        MagiqueDataTable<BarStationSettlementModel>(
          items: r?.stationSettlements ?? const [],
          itemId: (s) => s.stationId.isNotEmpty ? s.stationId : s.stationName,
          title: sw ? 'Hesabu za Kaunta' : 'Station Totals',
          isSwahili: sw,
          showDensityToggle: true,
          availablePageSizes: const [10, 20, 50],
          initialPageSize: 10,
          emptyTitle: sw ? 'Hakuna data bado.' : 'No station data yet.',
          searchHint: sw ? 'Tafuta kaunta...' : 'Search station...',
          searchMatcher: (s, q) =>
              s.stationName.toLowerCase().contains(q) ||
              s.stationCode.toLowerCase().contains(q) ||
              (s.operatorOrVendorName != null &&
                  s.operatorOrVendorName!.toLowerCase().contains(q)),
          onRowTap: (s) => _showStationSettlementDrawer(context, s, sw),
          columns: [
            MagiqueTableColumn<BarStationSettlementModel>(
              id: 'station',
              label: sw ? 'KAUNTA' : 'STATION',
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
              label: sw ? 'AINA' : 'TYPE',
              sortable: true,
              comparator: (a, b) => (a.isIndependentSettlement ? 1 : 0)
                  .compareTo(b.isIndependentSettlement ? 1 : 0),
              cellBuilder: (ctx, s) => MagiqueStatusBadge.trafficLight(
                status: s.isIndependentSettlement
                    ? (sw ? 'Inajitegemea' : 'Separate')
                    : (sw ? 'Bar Kuu' : 'House'),
                tone: s.isIndependentSettlement ? TrafficLightTone.amber : TrafficLightTone.green,
              ),
            ),
            MagiqueTableColumn<BarStationSettlementModel>(
              id: 'orders',
              label: sw ? 'ODA' : 'ORDERS',
              numeric: true,
              sortable: true,
              comparator: (a, b) => a.ordersCount.compareTo(b.ordersCount),
              cellBuilder: (ctx, s) => Text(
                '${s.ordersCount} (${s.itemsIssuedCount})',
                style: AppTypography.tabularStyle(fontSize: 12),
              ),
            ),
            MagiqueTableColumn<BarStationSettlementModel>(
              id: 'revenue',
              label: sw ? 'MAUZO' : 'SALES',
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
              id: 'cost',
              label: sw ? 'GHARAMA' : 'COST',
              numeric: true,
              sortable: true,
              comparator: (a, b) => a.estimatedCogsTzs.compareTo(b.estimatedCogsTzs),
              cellBuilder: (ctx, s) => Text(
                BarClassic.tzs(s.estimatedCogsTzs),
                style: AppTypography.tabularStyle(fontSize: 12, color: BarClassic.muted),
              ),
            ),
            MagiqueTableColumn<BarStationSettlementModel>(
              id: 'profit',
              label: sw ? 'FAIDA' : 'PROFIT',
              numeric: true,
              sortable: true,
              comparator: (a, b) => a.grossMarginTzs.compareTo(b.grossMarginTzs),
              cellBuilder: (ctx, s) => Text(
                BarClassic.tzs(s.grossMarginTzs),
                style: AppTypography.tabularStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: s.grossMarginTzs >= 0
                      ? TrafficLightTone.green.foreground
                      : TrafficLightTone.red.foreground,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // 4. Shift History
        MagiqueDataTable<BarShiftSummaryModel>(
          items: shifts,
          itemId: (sh) => sh.id.isNotEmpty ? sh.id : sh.shiftCode,
          title: sw ? 'Kumbukumbu za Zamu' : 'Shift History',
          isSwahili: sw,
          showDensityToggle: true,
          availablePageSizes: const [10, 20, 50],
          initialPageSize: 10,
          emptyTitle: sw ? 'Hakuna zamu bado.' : 'No shifts yet.',
          searchHint: sw ? 'Tafuta zamu...' : 'Search shift...',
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
              label: sw ? 'ZAMU' : 'SHIFT',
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
                    '${sh.lineCount} ${sw ? 'bidhaa' : 'items'}',
                    style: const TextStyle(fontSize: 11, color: BarClassic.muted),
                  ),
                ],
              ),
            ),
            MagiqueTableColumn<BarShiftSummaryModel>(
              id: 'handover_staff',
              label: sw ? 'WAHUSIKA' : 'STAFF',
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
              label: sw ? 'HALI' : 'STATUS',
              sortable: true,
              comparator: (a, b) => a.status.compareTo(b.status),
              cellBuilder: (ctx, sh) {
                final clean = sh.status == 'ClosedClean';
                return MagiqueStatusBadge.trafficLight(
                  status: clean ? (sw ? 'SAWA' : 'CLEAN') : (sw ? 'UPUNGUFU' : 'SHORTAGE'),
                  tone: clean ? TrafficLightTone.green : TrafficLightTone.red,
                );
              },
            ),
            MagiqueTableColumn<BarShiftSummaryModel>(
              id: 'variance_cost',
              label: sw ? 'UPUNGUFU' : 'SHORTAGE',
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
                    color: clean ? TrafficLightTone.green.foreground : TrafficLightTone.red.foreground,
                  ),
                );
              },
            ),
          ],
        ),
        ],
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
      badge: MagiqueStatusBadge.trafficLight(
        status: s.isIndependentSettlement
            ? (sw ? 'Inajitegemea' : 'Separate')
            : (sw ? 'Bar Kuu' : 'House'),
        tone: s.isIndependentSettlement ? TrafficLightTone.amber : TrafficLightTone.green,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MagiqueDetailSection(
            title: sw ? 'Muhtasari' : 'Summary',
            children: [
              MagiqueDetailKeyValueRow(
                label: sw ? 'Oda' : 'Orders',
                value: '${s.ordersCount} (${s.itemsIssuedCount})',
                isTabular: true,
              ),
              MagiqueDetailKeyValueRow(
                label: sw ? 'Mauzo' : 'Sales',
                value: BarClassic.tzs(s.grossRevenueTzs),
                isTabular: true,
              ),
              MagiqueDetailKeyValueRow(
                label: sw ? 'Gharama' : 'Stock Cost',
                value: BarClassic.tzs(s.estimatedCogsTzs),
                isTabular: true,
              ),
              MagiqueDetailKeyValueRow(
                label: sw ? 'Faida' : 'Profit',
                value: '${BarClassic.tzs(s.grossMarginTzs)} ($marginPct%)',
                isTabular: true,
                valueColor: s.grossMarginTzs >= 0
                    ? TrafficLightTone.green.foreground
                    : TrafficLightTone.red.foreground,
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
      iconColor: clean ? TrafficLightTone.green.foreground : TrafficLightTone.red.foreground,
      badge: MagiqueStatusBadge.trafficLight(
        status: clean ? (sw ? 'SAWA' : 'CLEAN') : (sw ? 'UPUNGUFU' : 'SHORTAGE'),
        tone: clean ? TrafficLightTone.green : TrafficLightTone.red,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MagiqueDetailSection(
            title: sw ? 'Zamu' : 'Shift Details',
            children: [
              MagiqueDetailKeyValueRow(
                label: sw ? 'Kaunta' : 'Counter',
                value: sh.stationName,
              ),
              MagiqueDetailKeyValueRow(
                label: sw ? 'Aliyetoka' : 'Out Staff',
                value: sh.outgoingUserName,
              ),
              MagiqueDetailKeyValueRow(
                label: sw ? 'Aliyeingia' : 'In Staff',
                value: sh.incomingUserName ?? '—',
              ),
              MagiqueDetailKeyValueRow(
                label: sw ? 'Bidhaa' : 'Items',
                value: '${sh.lineCount}',
                isTabular: true,
              ),
              MagiqueDetailKeyValueRow(
                label: sw ? 'Upungufu' : 'Shortage',
                value: clean ? '0 TZS' : '-${BarClassic.tzs(sh.totalVarianceCostTzs)}',
                isTabular: true,
                valueColor: clean ? TrafficLightTone.green.foreground : TrafficLightTone.red.foreground,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPeakHoursCard(BarReportsModel r, bool sw) {
    final activeHours = r.hourlyBreakdown.where((h) => h.orderCount > 0 || h.revenueTzs > 0).toList();
    final maxRev = activeHours.isEmpty
        ? 1.0
        : activeHours.map((h) => h.revenueTzs).reduce((a, b) => a > b ? a : b).clamp(1.0, double.infinity);
    final peak = activeHours.isEmpty
        ? null
        : activeHours.reduce((a, b) => a.revenueTzs >= b.revenueTzs ? a : b);

    return BarClassic.card(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: BarClassic.sectionLabel(
                  sw ? 'Saa za Kilele' : 'Peak Hours',
                ),
              ),
              if (peak != null)
                MagiqueStatusBadge.trafficLight(
                  status: '${sw ? 'Kilele' : 'Peak'}: ${peak.hour.toString().padLeft(2, '0')}:00 (${peak.orderCount})',
                  tone: TrafficLightTone.green,
                ),
            ],
          ),
          if (activeHours.isEmpty)
            Text(
              sw ? 'Hakuna mauzo bado.' : 'No hourly sales yet.',
              style: const TextStyle(fontSize: 12.5, color: BarClassic.muted),
            )
          else ...[
            const SizedBox(height: 8),
            SizedBox(
              height: 120,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: activeHours.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (ctx, i) {
                  final h = activeHours[i];
                  final ratio = (h.revenueTzs / maxRev).clamp(0.08, 1.0);
                  final isPeak = peak != null && h.hour == peak.hour;
                  return Tooltip(
                    message: '${h.hour.toString().padLeft(2, '0')}:00 · ${h.orderCount} · ${BarClassic.tzs(h.revenueTzs)}',
                    child: SizedBox(
                      width: 38,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text('${h.orderCount}', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: BarClassic.ink)),
                          const SizedBox(height: 4),
                          Expanded(
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: Container(
                                width: 22,
                                height: 74 * ratio,
                                decoration: BoxDecoration(
                                  color: isPeak ? AppColors.primaryBlue : AppColors.primaryBlue.withValues(alpha: 0.45),
                                  borderRadius: BorderRadius.circular(5),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text('${h.hour.toString().padLeft(2, '0')}h',
                              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: BarClassic.muted)),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
          if (r.stationSlaStats.isNotEmpty) ...[
            const Divider(height: 22, color: BarClassic.border),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: r.stationSlaStats.map((s) {
                final tone = s.avgPrepMinutes <= 5
                    ? TrafficLightTone.green
                    : (s.avgPrepMinutes <= 10 ? TrafficLightTone.amber : TrafficLightTone.red);
                return MagiqueStatusBadge.trafficLight(
                  status: '${s.stationName}: ${s.ticketsIssued} · ${s.avgPrepMinutes}m',
                  tone: tone,
                );
              }).toList(),
            ),
          ],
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
