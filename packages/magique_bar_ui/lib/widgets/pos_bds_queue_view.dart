import 'dart:async';
import 'package:flutter/material.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';
import 'package:magique_core/core/models/bar_models.dart';
import '../bar_ui_kit.dart';

/// Counter BDS (Bar Display System) Ticket Queue View
class PosBdsQueueView extends StatefulWidget {
  final BarWorkspaceSnapshot snapshot;
  final bool isSwahili;
  final Future<void> Function() onRefresh;
  final void Function(String message, {bool isError}) onNotify;

  const PosBdsQueueView({
    super.key,
    required this.snapshot,
    required this.isSwahili,
    required this.onRefresh,
    required this.onNotify,
  });

  @override
  State<PosBdsQueueView> createState() => _PosBdsQueueViewState();
}

class _PosBdsQueueViewState extends State<PosBdsQueueView> {
  String? _selectedStationId;
  final Map<String, DateTime> _firstSeen = {};
  Timer? _slaTimer;

  @override
  void initState() {
    super.initState();
    if (widget.snapshot.stations.isNotEmpty) {
      _selectedStationId = widget.snapshot.stations.first.id;
    }
    _slaTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _slaTimer?.cancel();
    super.dispose();
  }

  Duration _ticketAge(BarStationTicketModel t) {
    final anchor = t.createdAt ?? (_firstSeen[t.id] ??= DateTime.now());
    final diff = DateTime.now().difference(anchor);
    return diff.isNegative ? Duration.zero : diff;
  }

  Widget _buildSlaBadge(BarStationTicketModel t) {
    if (t.status == 'Issued') {
      return BarClassic.tag('DONE', bg: AppColors.successBg, fg: AppColors.successGreen);
    }
    final mins = _ticketAge(t).inMinutes;
    final Color bg;
    final Color fg;
    if (mins >= 7) {
      bg = AppColors.dangerBg;
      fg = AppColors.dangerRed;
    } else if (mins >= 3) {
      bg = AppColors.warningBg;
      fg = AppColors.warningAmber;
    } else {
      bg = AppColors.successBg;
      fg = AppColors.successGreen;
    }
    return BarClassic.tag('${mins}m SLA', bg: bg, fg: fg, borderColor: fg.withValues(alpha: 0.35));
  }

  @override
  void didUpdateWidget(covariant PosBdsQueueView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_selectedStationId == null && widget.snapshot.stations.isNotEmpty) {
      _selectedStationId = widget.snapshot.stations.first.id;
    }
  }

  Future<void> _issueTicket(BarStationTicketModel ticket) async {
    final res = await ApiService.issueBarStationTicket(ticketId: ticket.id);
    if (res['success'] == true) {
      await widget.onRefresh();
      widget.onNotify(
        widget.isSwahili ? 'Tiketi ${ticket.ticketNumber} imetolewa.' : 'Ticket ${ticket.ticketNumber} issued.',
      );
    } else {
      widget.onNotify(res['error']?.toString() ?? 'Cannot issue ticket', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;
    final tickets = widget.snapshot.stationTickets.where((t) {
      if (_selectedStationId == null) return true;
      return t.stationId == _selectedStationId;
    }).toList();
    final queuedCount = widget.snapshot.stationTickets.where((t) => t.status == 'Queued').length;
    final issuedCount = widget.snapshot.stationTickets.where((t) => t.status == 'Issued').length;
    final awaitingPayCount = widget.snapshot.stationTickets.where((t) => t.status == 'AwaitingPayment').length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MagiqueInteractiveKpiStrip(
          cards: [
            MagiqueInteractiveKpiCard(
              label: sw ? 'Jumla ya Tiketi' : 'All Station Tickets',
              value: '${widget.snapshot.stationTickets.length}',
              icon: Icons.receipt_rounded,
              iconColor: AppColors.primaryBlue,
              iconBg: AppColors.primaryBlueTint,
              isSelected: _selectedStationId == null,
              onTap: () => setState(() => _selectedStationId = null),
            ),
            MagiqueInteractiveKpiCard(
              label: sw ? 'Zinasubiri Kumiminwa' : 'Queued for Pour',
              value: '$queuedCount',
              badgeText: queuedCount > 0 ? (sw ? 'HARAKA' : 'ACTIVE') : null,
              badgeColor: AppColors.warningAmber,
              icon: Icons.hourglass_top_rounded,
              iconColor: AppColors.warningAmber,
              iconBg: AppColors.warningBg,
              isSelected: false,
              onTap: () {},
            ),
            MagiqueInteractiveKpiCard(
              label: sw ? 'Zinasubiri Malipo' : 'Awaiting Payment',
              value: '$awaitingPayCount',
              icon: Icons.payments_outlined,
              iconColor: AppColors.purpleAccent,
              iconBg: AppColors.purpleAccent.withValues(alpha: 0.1),
              isSelected: false,
              onTap: () {},
            ),
            MagiqueInteractiveKpiCard(
              label: sw ? 'Zilizotolewa (Issued)' : 'Dispensed Today',
              value: '$issuedCount',
              icon: Icons.check_circle_outline_rounded,
              iconColor: AppColors.successGreen,
              iconBg: AppColors.successBg,
              isSelected: false,
              onTap: () {},
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.base),

        MagiqueDataTable<BarStationTicketModel>(
          items: tickets,
          itemId: (t) => t.id,
          title: sw ? 'Foleni ya Kaunta (BDS Tickets)' : 'Counter Fulfillment Queue',
          isSwahili: sw,
          searchHint: sw ? 'Tafuta tiketi, meza au kinywaji...' : 'Search ticket #, table or counter...',
          searchMatcher: (t, q) =>
              t.ticketNumber.toLowerCase().contains(q) ||
              t.tableOrTabLabel.toLowerCase().contains(q) ||
              t.stationName.toLowerCase().contains(q) ||
              t.orderNumber.toLowerCase().contains(q),
          filterBar: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    showCheckmark: false,
                    label: Text(sw ? 'Kaunta Zote' : 'All Counters', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                    selected: _selectedStationId == null,
                    onSelected: (_) => setState(() => _selectedStationId = null),
                    selectedColor: AppColors.primaryBlue,
                    labelStyle: TextStyle(color: _selectedStationId == null ? Colors.white : AppColors.textPrimary),
                  ),
                ),
                for (final s in widget.snapshot.stations)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      showCheckmark: false,
                      label: Text(s.name, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                      selected: _selectedStationId == s.id,
                      onSelected: (_) => setState(() => _selectedStationId = s.id),
                      selectedColor: AppColors.primaryBlue,
                      labelStyle: TextStyle(color: _selectedStationId == s.id ? Colors.white : AppColors.textPrimary),
                    ),
                  ),
              ],
            ),
          ),
          onClearExternalFilters: _selectedStationId != null ? () => setState(() => _selectedStationId = null) : null,
          availablePageSizes: const [10, 20, 50],
          initialPageSize: 10,
          emptyTitle: sw ? 'Hakuna tiketi za kumimina kwa sasa.' : 'No queued tickets for this counter.',
          emptySubtitle: sw
              ? 'Oda zinazolipiwa au kutumwa kaunta zitaonekana hapa papo hapo.'
              : 'Released bar and kitchen tickets will appear here immediately.',
          columns: [
            MagiqueTableColumn<BarStationTicketModel>(
              id: 'ticket',
              label: sw ? 'TIKETI / ODA' : 'TICKET / ORDER',
              sortable: true,
              comparator: (a, b) => a.ticketNumber.compareTo(b.ticketNumber),
              cellBuilder: (ctx, t) => Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.ticketNumber, style: AppTypography.tabularStyle(fontSize: 12.5, fontWeight: FontWeight.w800)),
                  Text('${t.orderNumber} · ${t.stationName}', style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                ],
              ),
            ),
            MagiqueTableColumn<BarStationTicketModel>(
              id: 'table',
              label: sw ? 'MEZA / MHUDUMU' : 'TABLE / SERVER',
              cellBuilder: (ctx, t) => Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.tableOrTabLabel, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                  Text(t.waiterName, style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                ],
              ),
            ),
            MagiqueTableColumn<BarStationTicketModel>(
              id: 'items',
              label: sw ? 'VINYWAJI' : 'ITEMS',
              cellBuilder: (ctx, t) => Text(
                t.items.map((i) => '${i.quantity}x ${i.itemName}').join(', '),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: AppColors.textPrimary),
              ),
            ),
            MagiqueTableColumn<BarStationTicketModel>(
              id: 'sla',
              label: 'SLA',
              cellBuilder: (ctx, t) => _buildSlaBadge(t),
            ),
            MagiqueTableColumn<BarStationTicketModel>(
              id: 'status',
              label: sw ? 'HALI' : 'STATUS',
              cellBuilder: (ctx, t) {
                final isQueued = t.status == 'Queued';
                final isIssued = t.status == 'Issued';
                return BarClassic.tag(
                  t.status,
                  bg: isIssued
                      ? AppColors.successBg
                      : (isQueued ? AppColors.warningBg : AppColors.subtleSurface),
                  fg: isIssued
                      ? AppColors.successGreen
                      : (isQueued ? AppColors.warningAmber : AppColors.textSecondary),
                );
              },
            ),
            MagiqueTableColumn<BarStationTicketModel>(
              id: 'actions',
              label: sw ? 'HATUA' : 'ACTIONS',
              isActionColumn: true,
              cellBuilder: (ctx, t) => t.status == 'Queued'
                  ? ElevatedButton.icon(
                      onPressed: () => _issueTicket(t),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryBlue,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        shape: RoundedRectangleBorder(borderRadius: AppRadius.radiusSm),
                      ),
                      icon: const Icon(Icons.check_rounded, size: 14),
                      label: Text(sw ? 'Toa Mzigo' : 'Dispense', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                    )
                  : const Text('—', style: TextStyle(color: AppColors.textMuted)),
            ),
          ],
        ),
      ],
    );
  }
}
