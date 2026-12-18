import 'package:flutter/material.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import '../bar_ui_kit.dart';

/// Enterprise Hospitality Oversight screen covering:
/// 1. Multi-Venue Executive & Group Hospitality Overview + Daily Manager Sign-Off
/// 2. Revenue Protection Centre (live cash-hold alerts, automated scan, investigations)
/// 3. Intelligent Product Sales Trends (fast/slow movers, restock & stock-out ETA)
class BarEnterpriseOversightTab extends StatefulWidget {
  final String? businessUnitId;
  final bool isSwahili;
  final bool darkMode;
  final void Function(String message, {bool isError}) onNotify;

  const BarEnterpriseOversightTab({
    super.key,
    required this.businessUnitId,
    required this.isSwahili,
    this.darkMode = false,
    required this.onNotify,
  });

  @override
  State<BarEnterpriseOversightTab> createState() =>
      _BarEnterpriseOversightTabState();
}

class _BarEnterpriseOversightTabState extends State<BarEnterpriseOversightTab> {
  int _section =
      0; // 0 = Executive Overview, 1 = Revenue Protection, 2 = Product Trends
  bool _loading = false;
  Map<String, dynamic>? _overview;
  Map<String, dynamic>? _protection;
  List<Map<String, dynamic>> _trends = [];

  bool get sw => widget.isSwahili;
  bool get dark => widget.darkMode;
  String t(String kiswahili, String english) => sw ? kiswahili : english;
  String money(num? v) => BarClassic.tzs((v ?? 0).toDouble());

  String _loadErrorMessage(Object? error, String swDefault, String enDefault) {
    final message = error?.toString() ?? '';
    if (message.contains('403') ||
        message.toLowerCase().contains('forbidden') ||
        message.toLowerCase().contains('unauthorized')) {
      return t(
        'Huna ruhusa ya kuona taarifa hizi. Muombe meneja wa kundi akukague ruhusa zako.',
        'You do not have access to this report. Ask your group manager to review your access.',
      );
    }
    return message.isNotEmpty ? message : t(swDefault, enDefault);
  }

  Color get _cardBg => dark ? const Color(0xFF132238) : Colors.white;
  Color get _border => dark ? const Color(0xFF233A59) : AppColors.borderLight;
  Color get _textPrimary => dark ? Colors.white : AppColors.textPrimary;
  Color get _textMuted =>
      dark ? const Color(0xFF9FB3C8) : AppColors.textSecondary;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    setState(() => _loading = true);
    final unit = widget.businessUnitId;
    final futures = await Future.wait([
      ApiService.getHospitalityExecutiveOverview(),
      if (unit != null && unit.isNotEmpty)
        ApiService.getBarRevenueProtection(unit)
      else
        Future.value(<String, dynamic>{}),
      if (unit != null && unit.isNotEmpty)
        ApiService.getBarProductTrends(unit)
      else
        Future.value(<Map<String, dynamic>>[]),
    ]);
    if (!mounted) return;
    setState(() {
      _overview = futures[0] as Map<String, dynamic>;
      _protection = futures[1] as Map<String, dynamic>;
      _trends = futures[2] as List<Map<String, dynamic>>;
      _loading = false;
    });
  }

  Future<void> _runScan() async {
    final unit = widget.businessUnitId;
    if (unit == null) return;
    final res = await ApiService.runBarRevenueProtectionScan(unit);
    if (!mounted) return;
    if (res['success'] == true) {
      widget.onNotify(t(
          'Ukaguzi umekamilika: matukio mapya ${res['createdInvestigations'] ?? 0}',
          'Scan complete: ${res['createdInvestigations'] ?? 0} new investigations'));
      await _loadAll();
    } else {
      widget.onNotify(res['error']?.toString() ?? 'Scan failed', isError: true);
    }
  }

  Future<void> _resolveInvestigation(String id, String title) async {
    final pin = await BarClassic.promptPin(
      context,
      title: t('Funga uchunguzi', 'Resolve investigation'),
      subtitle: title,
      isSwahili: sw,
    );
    if (!mounted || pin == null) return;
    final res = await ApiService.resolveBarInvestigation(id,
        pin: pin, notes: 'Reviewed and resolved');
    if (!mounted) return;
    if (res['success'] == true) {
      widget.onNotify(t('Uchunguzi umefungwa', 'Investigation resolved'));
      await _loadAll();
    } else {
      widget.onNotify(res['error']?.toString() ?? 'Failed', isError: true);
    }
  }

  Future<void> _signOffVenue(String unitId, String venueName) async {
    final pin = await BarClassic.promptPin(
      context,
      title: t('Idhinisha ripoti ya siku', 'Sign off daily report'),
      subtitle: venueName,
      isSwahili: sw,
    );
    if (!mounted || pin == null) return;
    final res = await ApiService.signOffDailyBarReport(unitId, pin: pin);
    if (!mounted) return;
    if (res['success'] == true) {
      widget.onNotify(t('Ripoti imeidhinishwa', 'Daily report signed off'));
      await _loadAll();
    } else {
      widget.onNotify(res['error']?.toString() ?? 'Failed', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.primaryBlue.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.shield_rounded,
                        size: 20, color: AppColors.primaryBlue),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t('Uongozi na Ulinzi wa Mapato',
                            'Enterprise Oversight & Revenue Protection'),
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: _textPrimary),
                      ),
                      Text(
                        t('Muhtasari wa matawi, tahadhari za pesa, na mwenendo wa mauzo',
                            'Multi-venue overview, cash-custody alerts & sales intelligence'),
                        style: TextStyle(fontSize: 12, color: _textMuted),
                      ),
                    ],
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_section == 1)
                    FilledButton.icon(
                      onPressed: _loading ? null : _runScan,
                      icon: const Icon(Icons.radar_rounded, size: 16),
                      label: Text(t('Kagua Sasa', 'Run Scan')),
                    ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: _loading ? null : _loadAll,
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: Text(t('Pakia tena', 'Refresh')),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _navChip(0, Icons.apartment_rounded,
                  t('Muhtasari wa Kundi', 'Executive Overview')),
              _navChip(1, Icons.security_rounded,
                  t('Ulinzi wa Mapato', 'Revenue Protection')),
              _navChip(2, Icons.trending_up_rounded,
                  t('Mwenendo wa Bidhaa', 'Product Trends')),
            ],
          ),
          const SizedBox(height: 14),
          if (_loading)
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: LinearProgressIndicator(minHeight: 3),
            ),
          if (_section == 0) _buildExecutiveOverview(),
          if (_section == 1) _buildRevenueProtection(),
          if (_section == 2) _buildProductTrends(),
        ],
      ),
    );
  }

  Widget _navChip(int index, IconData icon, String label) {
    final active = _section == index;
    return ChoiceChip(
      selected: active,
      onSelected: (_) => setState(() => _section = index),
      avatar: Icon(icon, size: 16, color: active ? Colors.white : _textMuted),
      label: Text(label,
          style: TextStyle(
              fontWeight: FontWeight.w700,
              color: active ? Colors.white : _textPrimary)),
      selectedColor: AppColors.primaryBlue,
      backgroundColor: dark ? const Color(0xFF0E1B2E) : const Color(0xFFF4F6FA),
      side: BorderSide(color: active ? AppColors.primaryBlue : _border),
    );
  }

  Widget _kpiTile(String label, String value, IconData icon, Color accent) {
    return Container(
      width: 210,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF0E1B2E) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: _textMuted)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(value,
              style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: _textPrimary)),
        ],
      ),
    );
  }

  Widget _buildExecutiveOverview() {
    final ov = _overview;
    if (ov == null || ov['error'] != null) {
      return _emptyBox(
          Icons.info_outline_rounded,
          _loadErrorMessage(
            ov?['error'],
            'Hakuna taarifa za muhtasari.',
            'No executive overview data.',
          ));
    }
    final venues = (ov['venues'] as List? ?? []).cast<Map<String, dynamic>>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _kpiTile(
                t('Matawi hai', 'Active venues'),
                '${ov['activeVenues'] ?? 0} / ${ov['totalVenues'] ?? 0}',
                Icons.storefront_rounded,
                AppColors.primaryBlue),
            _kpiTile(
                t('Mauzo ya leo', "Today's sales"),
                money(ov['todaySalesTzs']),
                Icons.point_of_sale_rounded,
                AppColors.successGreen),
            _kpiTile(
                t('Taslimu zilizothibitishwa', 'Cash confirmed'),
                money(ov['cashConfirmedTzs']),
                Icons.payments_rounded,
                AppColors.tealAccent),
            _kpiTile(
                t('Simu zilizothibitishwa', 'Mobile confirmed'),
                money(ov['mobileConfirmedTzs']),
                Icons.phone_android_rounded,
                Colors.indigo),
            _kpiTile(
                t('Pesa mikononi mwa wahudumu', 'Cash with staff'),
                money(ov['cashWithStaffTzs']),
                Icons.account_balance_wallet_rounded,
                AppColors.warningAmber),
            _kpiTile(
                t('Bili wazi', 'Outstanding bills'),
                money(ov['outstandingBillsTzs']),
                Icons.receipt_long_rounded,
                Colors.blueGrey),
            _kpiTile(
                t('Upungufu wa stoo', 'Stock shortage'),
                money(ov['stockShortageAtCostTzs']),
                Icons.inventory_2_outlined,
                Colors.deepOrange),
            _kpiTile(
                t('Tofauti ya pesa', 'Cash discrepancy'),
                money(ov['cashDiscrepancyTzs']),
                Icons.warning_amber_rounded,
                AppColors.dangerRed),
            _kpiTile(
                t('Tahadhari muhimu', 'Critical alerts'),
                '${ov['criticalAlerts'] ?? 0}',
                Icons.gpp_maybe_rounded,
                AppColors.dangerRed),
            _kpiTile(
                t('Ripoti zisizosainiwa', 'Unsigned reports'),
                '${ov['unsignedReports'] ?? 0}',
                Icons.draw_rounded,
                AppColors.warningAmber),
          ],
        ),
        const SizedBox(height: 16),
        Text(t('Hali ya kila tawi', 'Per-venue breakdown'),
            style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: _textPrimary)),
        const SizedBox(height: 8),
        for (final v in venues)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: dark ? const Color(0xFF0E1B2E) : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${v['venueName']} (${v['venueCode']})',
                          style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: _textPrimary)),
                      const SizedBox(height: 4),
                      Text(
                        '${t("Mauzo", "Sales")}: ${money(v['todaySalesTzs'])}  •  '
                        '${t("Taslimu", "Cash")}: ${money(v['cashConfirmedTzs'])}  •  '
                        '${t("Mikononi", "With staff")}: ${money(v['cashWithStaffTzs'])}',
                        style: TextStyle(fontSize: 12, color: _textMuted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                if (v['dailyReportSigned'] == true)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.successGreen.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.verified_rounded,
                            size: 15, color: AppColors.successGreen),
                        const SizedBox(width: 4),
                        Text(t('Imesainiwa', 'Signed'),
                            style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.successGreen)),
                      ],
                    ),
                  )
                else
                  FilledButton.icon(
                    onPressed: () => _signOffVenue(
                        v['businessUnitId'].toString(),
                        v['venueName'].toString()),
                    icon: const Icon(Icons.verified_user_outlined, size: 16),
                    label: Text(t('Saini Ripoti', 'Sign Off')),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildRevenueProtection() {
    final rp = _protection;
    if (rp == null || rp['error'] != null) {
      return _emptyBox(
          Icons.shield_outlined,
          _loadErrorMessage(
            rp?['error'],
            'Chagua tawi kuona ulinzi wa mapato.',
            'Select a venue to view revenue protection.',
          ));
    }
    final liveAlerts =
        (rp['liveCashHoldAlerts'] as List? ?? []).cast<Map<String, dynamic>>();
    final investigations =
        (rp['investigations'] as List? ?? []).cast<Map<String, dynamic>>();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (liveAlerts.isNotEmpty) ...[
          Text(t('Tahadhari za pesa mikononi', 'Live cash-holding alerts'),
              style:
                  TextStyle(fontWeight: FontWeight.w800, color: _textPrimary)),
          const SizedBox(height: 8),
          for (final a in liveAlerts)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: (a['blockedFromFurtherCollection'] == true
                        ? AppColors.dangerRed
                        : AppColors.warningAmber)
                    .withValues(alpha: dark ? 0.2 : 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: a['blockedFromFurtherCollection'] == true
                      ? AppColors.dangerRed
                      : AppColors.warningAmber,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    a['blockedFromFurtherCollection'] == true
                        ? Icons.block_rounded
                        : Icons.warning_amber_rounded,
                    color: a['blockedFromFurtherCollection'] == true
                        ? AppColors.dangerRed
                        : AppColors.warningAmber,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                            '${a['collectorName']} — ${money(a['heldAmountTzs'])}',
                            style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: _textPrimary)),
                        Text(
                            '${a['oldestHeldMinutes']} min • ${a['alertLevel']} (${a['unhandedBillsCount']} bills)',
                            style: TextStyle(fontSize: 12, color: _textMuted)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 12),
        ],
        Text(
            '${t("Rekodi za uchunguzi", "Investigation records")} (${investigations.length})',
            style: TextStyle(fontWeight: FontWeight.w800, color: _textPrimary)),
        const SizedBox(height: 8),
        if (investigations.isEmpty)
          _emptyBox(
              Icons.verified_user_rounded,
              t('Hakuna uchunguzi wazi kwa sasa.',
                  'No open revenue protection investigations.')),
        for (final inv in investigations)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: dark ? const Color(0xFF0E1B2E) : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _border),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  inv['severity'] == 'Critical'
                      ? Icons.error_outline_rounded
                      : Icons.shield_outlined,
                  color: inv['severity'] == 'Critical'
                      ? AppColors.dangerRed
                      : AppColors.warningAmber,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${inv['caseCode']} • ${inv['title']}',
                          style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: _textPrimary)),
                      const SizedBox(height: 3),
                      Text(inv['description']?.toString() ?? '',
                          style: TextStyle(fontSize: 12, color: _textMuted)),
                      const SizedBox(height: 4),
                      Text(
                          '${inv['status']} • ${money(inv['amountImpactTzs'])}',
                          style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: _textPrimary)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (inv['status'] == 'Open')
                  OutlinedButton(
                    onPressed: () => _resolveInvestigation(
                        inv['id'].toString(), inv['title'].toString()),
                    child: Text(t('Funga', 'Resolve')),
                  )
                else
                  Chip(label: Text(inv['status'].toString())),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildProductTrends() {
    if (_trends.isEmpty) {
      return _emptyBox(
          Icons.analytics_outlined,
          t('Hakuna data ya mwenendo wa bidhaa bado.',
              'No product trend data available yet.'));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final item in _trends)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: dark ? const Color(0xFF0E1B2E) : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${item['name']} (${item['stationName']})',
                          style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: _textPrimary)),
                      const SizedBox(height: 4),
                      Text(
                        '7d: ${item['unitsLast7Days']}  •  30d: ${item['unitsLast30Days']}  •  '
                        '${t("Stoo", "Stock")}: ${item['currentStockUnits']}  •  '
                        '${t("Agiza", "Restock")}: ${item['recommendedRestockUnits']}'
                        '${item['estimatedStockOutHours'] != null ? "  •  ETA: ${item['estimatedStockOutHours']}h" : ""}',
                        style: TextStyle(fontSize: 12, color: _textMuted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${((item['trendPercent'] as num?) ?? 0) >= 0 ? "↑" : "↓"} ${item['trendPercent']}%',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: ((item['trendPercent'] as num?) ?? 0) >= 0
                            ? AppColors.successGreen
                            : AppColors.dangerRed,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.primaryBlue.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(item['movementClass'].toString(),
                          style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primaryBlue)),
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _emptyBox(IconData icon, String message) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF0E1B2E) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _border),
      ),
      child: Row(
        children: [
          Icon(icon, color: _textMuted),
          const SizedBox(width: 12),
          Expanded(child: Text(message, style: TextStyle(color: _textMuted))),
        ],
      ),
    );
  }
}
