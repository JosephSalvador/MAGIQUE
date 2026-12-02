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
  final bool canAcceptRestockDelivery;
  final bool canRequestRestock;
  final Future<void> Function() onRefresh;
  final void Function(String message, {bool isError}) onNotify;

  const PosBdsQueueView({
    super.key,
    required this.snapshot,
    required this.isSwahili,
    this.canAcceptRestockDelivery = false,
    this.canRequestRestock = false,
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

  Future<void> _confirmRestockReceipt(BarRestockModel transfer) async {
    final sw = widget.isSwahili;
    final pin = await BarClassic.promptPin(
      context,
      title: sw ? 'Thibitisha Kupokea Mzigo · ${transfer.transferCode}' : 'Confirm Counter Stock Receipt · ${transfer.transferCode}',
      subtitle: sw
          ? 'Umepokea ${transfer.issuedUnits}x ${transfer.productName} kaunta ya ${transfer.stationName}'
          : 'Confirm physical receipt of ${transfer.issuedUnits}x ${transfer.productName} at ${transfer.stationName}',
      isSwahili: sw,
    );
    if (pin == null || !mounted) return;

    final res = await ApiService.confirmBarRestockReceipt(transferId: transfer.id, pin: pin);
    if (res['success'] == true) {
      await widget.onRefresh();
      widget.onNotify(
        sw
            ? 'Mzigo ${transfer.transferCode} umepokelewa na kuongezwa kaunta!'
            : 'Delivery ${transfer.transferCode} confirmed & credited to counter stock!',
      );
    } else {
      widget.onNotify(res['error']?.toString() ?? 'Could not confirm receipt', isError: true);
    }
  }

  Future<void> _openRequestRestockDialog() async {
    final sw = widget.isSwahili;
    final stockItems = widget.snapshot.products.where((p) => !p.isPortion).toList();
    final stockStations = widget.snapshot.stations.where((s) => s.tracksStock).toList();
    if (stockItems.isEmpty || stockStations.isEmpty) {
      widget.onNotify(sw ? 'Hakuna kaunta au bidhaa za kuomba restock.' : 'No stock-tracked items or counters available.', isError: true);
      return;
    }

    var selectedProduct = stockItems.first;
    final qtyCtrl = TextEditingController(text: '${selectedProduct.isCrateAndUnit ? selectedProduct.unitsPerCrate : 6}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          backgroundColor: BarClassic.surface,
          title: Text(sw ? 'Omba Mzigo Kutoka Stoo' : 'Request Stock from Main Store', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<BarCatalogItem>(
                  value: selectedProduct,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: sw ? 'Chagua Kinywaji' : 'Select Product',
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
                  ),
                  items: stockItems
                      .map((p) => DropdownMenuItem(
                            value: p,
                            child: Text('${p.name} (Kaunta: ${p.counterSealedUnits})', overflow: TextOverflow.ellipsis),
                          ))
                      .toList(),
                  onChanged: (val) {
                    if (val == null) return;
                    setDlgState(() {
                      selectedProduct = val;
                      qtyCtrl.text = '${val.isCrateAndUnit ? val.unitsPerCrate : 6}';
                    });
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: qtyCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: sw ? 'Idadi ya Chupa Zinazohitajika' : 'Requested Units',
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(sw ? 'Ghairi' : 'Cancel')),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryBlue, foregroundColor: Colors.white),
              child: Text(sw ? 'Tuma Ombi' : 'Send Request'),
            ),
          ],
        ),
      ),
    );

    if (ok == true) {
      final qty = int.tryParse(qtyCtrl.text.trim()) ?? 0;
      final stationId = selectedProduct.defaultStationId ?? stockStations.first.id;
      final res = await ApiService.createBarRestockRequest(
        barStationId: stationId,
        barProductId: selectedProduct.id,
        requestedUnits: qty,
      );
      if (res['success'] == true) {
        await widget.onRefresh();
        widget.onNotify(sw ? 'Ombi la restock limetumwa kwa Store / Meneja.' : 'Restock request sent to Main Store / Bar Manager.');
      } else {
        widget.onNotify(res['error']?.toString() ?? 'Restock request failed', isError: true);
      }
    }
    qtyCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;
    final tickets = widget.snapshot.stationTickets.where((t) {
      if (_selectedStationId == null) return true;
      return t.stationId == _selectedStationId;
    }).toList();
    final incomingDeliveries = widget.snapshot.restockTransfers.where((r) {
      if (r.status != 'Dispatched') return false;
      if (_selectedStationId == null) return true;
      return r.barStationId == _selectedStationId;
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

        if (incomingDeliveries.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.cardSurface,
              borderRadius: AppRadius.radiusLg,
              border: Border.all(
                color: (widget.canAcceptRestockDelivery ? AppColors.successGreen : AppColors.warningAmber)
                    .withValues(alpha: 0.45),
              ),
              boxShadow: AppShadows.card,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.local_shipping_outlined,
                      size: 18,
                      color: widget.canAcceptRestockDelivery ? AppColors.successGreen : AppColors.warningAmber,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        sw
                            ? 'Mzigo Unaoingia Kaunta (${incomingDeliveries.length} Unasubiri Uthibitisho)'
                            : 'Incoming Counter Stock Deliveries (${incomingDeliveries.length} In Transit)',
                        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                for (final r in incomingDeliveries)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: AppColors.workspaceBg,
                        borderRadius: AppRadius.radiusMd,
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: Row(
                        children: [
                          BarClassic.tag('IN TRANSIT', bg: AppColors.warningBg, fg: AppColors.warningAmber),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${r.productName} · ${r.issuedUnits > 0 ? r.issuedUnits : r.requestedUnits} units → ${r.stationName}',
                                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                                ),
                                Text(
                                  '${r.transferCode}${r.dispatchedByName != null ? ' · Dispatched by ${r.dispatchedByName}' : ''}',
                                  style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (widget.canAcceptRestockDelivery)
                            ElevatedButton.icon(
                              onPressed: () => _confirmRestockReceipt(r),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.successGreen,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                shape: RoundedRectangleBorder(borderRadius: AppRadius.radiusSm),
                              ),
                              icon: const Icon(Icons.verified_outlined, size: 15),
                              label: Text(
                                sw ? 'Kubali Nimepokea (PIN)' : 'Accept Stock (PIN)',
                                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
                              ),
                            )
                          else
                            BarClassic.tag(
                              sw ? 'Inasubiri Bartender' : 'Awaiting Bartender',
                              bg: AppColors.warningBg,
                              fg: AppColors.warningAmber,
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.base),
        ],

        MagiqueDataTable<BarStationTicketModel>(
          items: tickets,
          itemId: (t) => t.id,
          title: sw ? 'Foleni ya Kaunta (BDS Tickets)' : 'Counter Fulfillment Queue',
          isSwahili: sw,
          toolbarActions: widget.canRequestRestock
              ? [
                  OutlinedButton.icon(
                    onPressed: _openRequestRestockDialog,
                    style: OutlinedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: AppColors.textPrimary,
                      side: const BorderSide(color: AppColors.borderLight),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.add_shopping_cart_rounded, size: 15),
                    label: Text(
                      sw ? 'Omba Restock' : 'Request Restock',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ),
                ]
              : const [],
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
