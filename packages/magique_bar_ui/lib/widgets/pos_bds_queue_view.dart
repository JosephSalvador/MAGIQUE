import 'dart:async';
import 'package:flutter/foundation.dart';
import 'counter_desk.dart';
import 'package:magique_hardware/services/bar_bill.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';
import '../bar_ui_kit.dart';

/// Counter Drink & Kitchen Queue View.
class PosBdsQueueView extends StatefulWidget {
  final BarWorkspaceSnapshot snapshot;
  final String? venueName;
  final bool isSwahili;
  final bool canAcceptRestockDelivery;
  final bool canRequestRestock;
  final bool canIssueTickets;
  final String initialStationFilterMode;
  final Future<void> Function() onRefresh;
  final void Function(String message, {bool isError}) onNotify;

  const PosBdsQueueView({
    super.key,
    required this.snapshot,
    this.venueName,
    required this.isSwahili,
    this.canAcceptRestockDelivery = false,
    this.canRequestRestock = false,
    this.canIssueTickets = true,
    this.initialStationFilterMode = 'ALL',
    required this.onRefresh,
    required this.onNotify,
  });

  @override
  State<PosBdsQueueView> createState() => _PosBdsQueueViewState();
}

class _PosBdsQueueViewState extends State<PosBdsQueueView> {
  String? _selectedStationId;
  late String _stationFilterMode;
  final Map<String, DateTime> _firstSeen = {};
  Timer? _waitTimer;
  Timer? _pollTimer;
  bool _polling = false;
  int _lastQueuedCount = 0;

  @override
  void initState() {
    super.initState();
    _stationFilterMode = widget.initialStationFilterMode;
    if (_stationFilterMode == 'ALL' && widget.snapshot.stations.isNotEmpty) {
      _selectedStationId = widget.snapshot.stations.first.id;
    }
    _lastQueuedCount = widget.snapshot.stationTickets.where((t) => t.status == 'Queued').length;
    _waitTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) setState(() {});
    });
    _pollTimer = Timer.periodic(const Duration(seconds: 12), (_) async {
      if (!mounted || _polling) return;
      _polling = true;
      try {
        await widget.onRefresh();
      } finally {
        _polling = false;
      }
    });
  }

  @override
  void dispose() {
    _waitTimer?.cancel();
    _pollTimer?.cancel();
    super.dispose();
  }

  Duration _ticketAge(BarStationTicketModel t) {
    final anchor = t.createdAt ?? (_firstSeen[t.id] ??= DateTime.now());
    final diff = DateTime.now().difference(anchor);
    return diff.isNegative ? Duration.zero : diff;
  }

  Widget _buildWaitBadge(BarStationTicketModel t, bool sw) {
    if (t.status == 'Issued') {
      return MagiqueStatusBadge.trafficLight(
        status: sw ? 'Tayari' : 'Ready',
        tone: TrafficLightTone.green,
      );
    }
    final mins = _ticketAge(t).inMinutes;
    final TrafficLightTone tone;
    if (mins >= 7) {
      tone = TrafficLightTone.red;
    } else if (mins >= 3) {
      tone = TrafficLightTone.amber;
    } else {
      tone = TrafficLightTone.green;
    }
    return MagiqueStatusBadge.trafficLight(status: '${mins}m', tone: tone);
  }

  @override
  void didUpdateWidget(covariant PosBdsQueueView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_selectedStationId == null && widget.snapshot.stations.isNotEmpty) {
      _selectedStationId = widget.snapshot.stations.first.id;
    }
    final nextQueued = widget.snapshot.stationTickets.where((t) => t.status == 'Queued').length;
    if (nextQueued > _lastQueuedCount) {
      SystemSound.play(SystemSoundType.alert);
    }
    _lastQueuedCount = nextQueued;
  }

  Future<void> _issueTicket(BarStationTicketModel ticket) async {
    final pin = await BarClassic.promptPin(
      context,
      title: widget.isSwahili ? 'Thibitisha kutoa bidhaa' : 'Confirm item issue',
      subtitle: ticket.orderNumber,
      isSwahili: widget.isSwahili,
    );
    if (pin == null || !mounted) return;
    final res = await ApiService.issueBarStationTicket(ticketId: ticket.id, pin: pin);
    if (res['success'] == true) {
      final venue=widget.snapshot.businessUnitId;
      if(venue!=null && BarBill.windows){
        unawaited(BarBill.dispatch(venue,ticket.stationId).catchError((Object e){
          if(mounted) widget.onNotify('Kagua printa / Check printer',isError:true);
        }));
      }
      await widget.onRefresh();
      widget.onNotify(
        widget.isSwahili ? '${shortOrder(ticket.orderNumber)} tayari' : '${shortOrder(ticket.orderNumber)} ready',
      );
    } else {
      widget.onNotify(
        res['error']?.toString() ?? (widget.isSwahili ? 'Imeshindwa' : 'Failed'),
        isError: true,
      );
    }
  }

  Future<void> _printTicket(BarStationTicketModel ticket) async {
    try {
      final printer = await BarBill.stationPrinter(ticket.stationId);
      if (printer == null) throw StateError('Printer unavailable');
      await BarBill.printStationTicket(ticket, printer, venueName: widget.venueName);
      if (mounted) widget.onNotify(widget.isSwahili ? 'Oda imetumwa kwa printer.' : 'Ticket sent to printer.');
    } catch (_) {
      if (mounted) widget.onNotify(widget.isSwahili ? 'Kagua printer iliyowekwa kwenye POS.' : 'Check the POS printer setup.', isError: true);
    }
  }

  Future<void> _confirmRestockReceipt(BarRestockModel transfer) async {
    final sw = widget.isSwahili;
    final pin = await BarClassic.promptPin(
      context,
      title: sw ? 'Pokea Mzigo' : 'Accept Stock',
      subtitle: '${transfer.issuedUnits}x ${transfer.productName}',
      isSwahili: sw,
    );
    if (pin == null || !mounted) return;

    final res = await ApiService.confirmBarRestockReceipt(transferId: transfer.id, pin: pin);
    if (res['success'] == true) {
      await widget.onRefresh();
      widget.onNotify(sw ? 'Mzigo umepokelewa' : 'Stock accepted');
    } else {
      widget.onNotify(
        res['error']?.toString() ?? (sw ? 'Imeshindwa' : 'Failed'),
        isError: true,
      );
    }
  }

  Future<void> _openRequestRestockDialog() async {
    final sw = widget.isSwahili;
    final s = BarClassic.strings(sw);
    final stockItems = widget.snapshot.products.where((p) => !p.isPortion).toList();
    final stockStations = widget.snapshot.stations.where((st) => st.tracksStock).toList();
    if (stockItems.isEmpty || stockStations.isEmpty) {
      widget.onNotify(sw ? 'Hakuna bidhaa' : 'No items', isError: true);
      return;
    }

    var selectedProduct = stockItems.first;
    var requestedQty = selectedProduct.isCrateAndUnit ? selectedProduct.unitsPerCrate : 6;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          backgroundColor: BarClassic.surface,
          title: Text(sw ? 'Omba Mzigo' : 'Request Stock', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<BarCatalogItem>(
                  value: selectedProduct,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: sw ? 'Kinywaji' : 'Item',
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
                  ),
                  items: stockItems
                      .map((p) => DropdownMenuItem(
                            value: p,
                            child: Text('${p.name} (${p.counterSealedUnits})', overflow: TextOverflow.ellipsis),
                          ))
                      .toList(),
                  onChanged: (val) {
                    if (val == null) return;
                    setDlgState(() {
                      selectedProduct = val;
                      requestedQty = val.isCrateAndUnit ? val.unitsPerCrate : 6;
                    });
                  },
                ),
                const SizedBox(height: 12),
                MagiqueQuickStepper(
                  value: requestedQty,
                  min: 1,
                  presets: const [6, 12, 24],
                  label: sw ? 'Idadi' : 'Quantity',
                  onChanged: (v) => setDlgState(() => requestedQty = v),
                ),
              ],
            ),
          ),
          actions: [
            SizedBox(
              height: 48,
              child: TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.cancelLabel)),
            ),
            SizedBox(
              height: 48,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryBlue, foregroundColor: Colors.white),
                child: Text(sw ? 'Tuma' : 'Send'),
              ),
            ),
          ],
        ),
      ),
    );

    if (ok == true) {
      final stationId = selectedProduct.defaultStationId ?? stockStations.first.id;
      final res = await ApiService.createBarRestockRequest(
        barStationId: stationId,
        barProductId: selectedProduct.id,
        requestedUnits: requestedQty,
      );
      if (res['success'] == true) {
        await widget.onRefresh();
        widget.onNotify(sw ? 'Ombi limetumwa' : 'Request sent');
      } else {
        widget.onNotify(
          res['error']?.toString() ?? (sw ? 'Imeshindwa' : 'Failed'),
          isError: true,
        );
      }
    }
  }

  bool _matchesStationMode(String stationId) {
    if (_stationFilterMode == 'ALL') return true;
    final st = widget.snapshot.stations.where((s) => s.id == stationId).firstOrNull;
    if (st == null) return true;
    final combined = '${st.stationType} ${st.name}'.toLowerCase();
    final isKitchen = combined.contains('kitchen') ||
        combined.contains('jikoni') ||
        combined.contains('food') ||
        combined.contains('grill');
    return _stationFilterMode == 'KITCHEN' ? isKitchen : !isKitchen;
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;
    final s = BarClassic.strings(sw);
    final tickets = widget.snapshot.stationTickets.where((t) {
      if (_selectedStationId != null) return t.stationId == _selectedStationId;
      return _matchesStationMode(t.stationId);
    }).toList();
    final incomingDeliveries = widget.snapshot.restockTransfers.where((r) {
      if (r.status != 'Dispatched') return false;
      if (_selectedStationId != null) return r.barStationId == _selectedStationId;
      return _matchesStationMode(r.barStationId);
    }).toList();
    final queuedCount = widget.snapshot.stationTickets.where((t) => t.status == 'Queued').length;
    final issuedCount = widget.snapshot.stationTickets.where((t) => t.status == 'Issued').length;
    final awaitingPayCount = widget.snapshot.stationTickets.where((t) => t.status == 'AwaitingPayment').length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.sm),
        if(kIsWeb&&widget.canIssueTickets&&widget.snapshot.businessUnitId!=null&&widget.snapshot.stations.isNotEmpty)
          CounterDesk(key:ValueKey(widget.snapshot.businessUnitId),snapshot:widget.snapshot,sw:sw,refresh:widget.onRefresh),
        MagiqueInteractiveKpiStrip(
          cards: [
            MagiqueInteractiveKpiCard(
              label: sw ? 'Tiketi Zote' : 'All Tickets',
              value: '${widget.snapshot.stationTickets.length}',
              icon: Icons.receipt_rounded,
              iconColor: AppColors.primaryBlue,
              iconBg: AppColors.primaryBlueTint,
              isSelected: _selectedStationId == null,
              onTap: () => setState(() => _selectedStationId = null),
            ),
            MagiqueInteractiveKpiCard(
              label: sw ? 'Zinasubiri' : 'Waiting',
              value: '$queuedCount',
              badgeText: queuedCount > 0 ? (sw ? 'SASA' : 'NOW') : null,
              badgeColor: AppColors.warningAmber,
              icon: Icons.hourglass_top_rounded,
              iconColor: AppColors.warningAmber,
              iconBg: AppColors.warningBg,
              isSelected: false,
              onTap: () {},
            ),
            MagiqueInteractiveKpiCard(
              label: sw ? 'Haijalipwa' : 'Unpaid',
              value: '$awaitingPayCount',
              icon: Icons.payments_outlined,
              iconColor: AppColors.dangerRed,
              iconBg: AppColors.dangerBg,
              isSelected: false,
              onTap: () {},
            ),
            MagiqueInteractiveKpiCard(
              label: sw ? 'Tayari' : 'Ready',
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
              color: Theme.of(context).brightness == Brightness.dark
                  ? Theme.of(context).colorScheme.surface
                  : AppColors.cardSurface,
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
                            ? 'Mzigo Mpya (${incomingDeliveries.length})'
                            : 'Incoming Stock (${incomingDeliveries.length})',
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
                          MagiqueStatusBadge.trafficLight(
                            status: sw ? 'Njiani' : 'In Transit',
                            tone: TrafficLightTone.amber,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${r.productName} · ${r.issuedUnits > 0 ? r.issuedUnits : r.requestedUnits}x → ${r.stationName}',
                                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                                ),
                                Text(
                                  r.transferCode,
                                  style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (widget.canAcceptRestockDelivery)
                            SizedBox(
                              height: 48,
                              child: ElevatedButton.icon(
                                onPressed: () => _confirmRestockReceipt(r),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.successGreen,
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  padding: const EdgeInsets.symmetric(horizontal: 14),
                                  shape: RoundedRectangleBorder(borderRadius: AppRadius.radiusSm),
                                ),
                                icon: const Icon(Icons.verified_outlined, size: 16),
                                label: Text(
                                  sw ? 'Pokea (PIN)' : 'Accept (PIN)',
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                                ),
                              ),
                            )
                          else
                            MagiqueStatusBadge.trafficLight(
                              status: sw ? 'Inasubiri' : 'Pending',
                              tone: TrafficLightTone.amber,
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
          title: s.barQueueTab,
          isSwahili: sw,
          toolbarActions: widget.canRequestRestock
              ? [
                  SizedBox(
                    height: 48,
                    child: OutlinedButton.icon(
                      onPressed: _openRequestRestockDialog,
                      style: OutlinedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: AppColors.textPrimary,
                        side: const BorderSide(color: AppColors.borderLight),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      icon: const Icon(Icons.add_shopping_cart_rounded, size: 16),
                      label: Text(
                        sw ? 'Omba Mzigo' : 'Request Stock',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ]
              : const [],
          searchHint: sw ? 'Tafuta tiketi au meza...' : 'Search ticket or table...',
          searchMatcher: (t, q) =>
              t.ticketNumber.toLowerCase().contains(q) ||
              t.tableOrTabLabel.toLowerCase().contains(q) ||
              t.stationName.toLowerCase().contains(q) ||
              shortOrder(t.orderNumber).contains(q) || t.orderNumber.toLowerCase().contains(q),
          filterBar: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    showCheckmark: false,
                    label: Text(sw ? 'Zote' : 'All', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                    selected: _selectedStationId == null && _stationFilterMode == 'ALL',
                    onSelected: (_) => setState(() {
                      _selectedStationId = null;
                      _stationFilterMode = 'ALL';
                    }),
                    selectedColor: AppColors.primaryBlue,
                    labelStyle: TextStyle(
                      color: (_selectedStationId == null && _stationFilterMode == 'ALL')
                          ? Colors.white
                          : Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    showCheckmark: false,
                    label: Text(sw ? 'Baa / Vinywaji' : 'Bar / Drinks', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                    selected: _selectedStationId == null && _stationFilterMode == 'BAR',
                    onSelected: (_) => setState(() {
                      _selectedStationId = null;
                      _stationFilterMode = 'BAR';
                    }),
                    selectedColor: AppColors.primaryBlue,
                    labelStyle: TextStyle(
                      color: (_selectedStationId == null && _stationFilterMode == 'BAR')
                          ? Colors.white
                          : Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    showCheckmark: false,
                    label: Text(sw ? 'Jikoni / Chakula' : 'Jikoni / Kitchen', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                    selected: _selectedStationId == null && _stationFilterMode == 'KITCHEN',
                    onSelected: (_) => setState(() {
                      _selectedStationId = null;
                      _stationFilterMode = 'KITCHEN';
                    }),
                    selectedColor: AppColors.primaryBlue,
                    labelStyle: TextStyle(
                      color: (_selectedStationId == null && _stationFilterMode == 'KITCHEN')
                          ? Colors.white
                          : Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ),
                for (final st in widget.snapshot.stations)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      showCheckmark: false,
                      label: Text(st.name, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                      selected: _selectedStationId == st.id,
                      onSelected: (_) => setState(() => _selectedStationId = st.id),
                      selectedColor: AppColors.primaryBlue,
                      labelStyle: TextStyle(
                        color: _selectedStationId == st.id
                            ? Colors.white
                            : Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          onClearExternalFilters: _selectedStationId != null ? () => setState(() => _selectedStationId = null) : null,
          availablePageSizes: const [10, 20, 50],
          initialPageSize: 10,
          emptyTitle: sw ? 'Hakuna oda' : 'No tickets',
          emptySubtitle: '',
          columns: [
            MagiqueTableColumn<BarStationTicketModel>(
              id: 'ticket',
              label: sw ? 'TIKETI' : 'TICKET',
              sortable: true,
              comparator: (a, b) => a.orderNumber.compareTo(b.orderNumber),
              cellBuilder: (ctx, t) => Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(shortOrder(t.orderNumber), style: AppTypography.tabularStyle(fontSize: 12.5, fontWeight: FontWeight.w800)),
                  Text('${t.orderNumber} · ${t.stationName}', style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                ],
              ),
            ),
            MagiqueTableColumn<BarStationTicketModel>(
              id: 'table',
              label: sw ? 'MEZA' : 'TABLE',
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
                style: TextStyle(fontSize: 12.5, color: Theme.of(context).colorScheme.onSurface),
              ),
            ),
            MagiqueTableColumn<BarStationTicketModel>(
              id: 'wait',
              label: sw ? 'MUDA' : 'WAIT',
              cellBuilder: (ctx, t) => _buildWaitBadge(t, sw),
            ),
            MagiqueTableColumn<BarStationTicketModel>(
              id: 'status',
              label: sw ? 'HALI' : 'STATUS',
              cellBuilder: (ctx, t) {
                final isIssued = t.status == 'Issued';
                final isUnpaid = t.status == 'AwaitingPayment';
                final tone = isIssued
                    ? TrafficLightTone.green
                    : (isUnpaid ? TrafficLightTone.red : TrafficLightTone.amber);
                final label = isIssued
                    ? (sw ? 'Tayari' : 'Ready')
                    : (isUnpaid ? (sw ? 'Haijalipwa' : 'Unpaid') : (sw ? 'Inasubiri' : 'Waiting'));
                return MagiqueStatusBadge.trafficLight(status: label, tone: tone);
              },
            ),
            if (widget.canIssueTickets && BarBill.windows)
              MagiqueTableColumn<BarStationTicketModel>(
                id: 'print',
                label: 'PRINT',
                cellBuilder: (_, t) => IconButton(
                  tooltip: sw ? 'Chapisha oda tena' : 'Print ticket again',
                  onPressed: () => _printTicket(t),
                  icon: const Icon(Icons.print_outlined, size: 19),
                ),
              ),
            if (widget.canIssueTickets)
              MagiqueTableColumn<BarStationTicketModel>(
                id: 'actions',
                label: sw ? 'HATUA' : 'ACTION',
                isActionColumn: true,
                cellBuilder: (ctx, t) => t.status == 'Queued'
                    ? SizedBox(
                        height: 48,
                        child: ElevatedButton.icon(
                          onPressed: () => _issueTicket(t),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.successGreen,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            shape: RoundedRectangleBorder(borderRadius: AppRadius.radiusSm),
                          ),
                          icon: const Icon(Icons.check_circle_outline_rounded, size: 15),
                          label: Text(sw ? 'TOA' : 'ISSUE', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                        ),
                      )
                    : const Text('—', style: TextStyle(color: AppColors.textMuted)),
              ),
          ],
        ),
      ],
    );
  }
}
