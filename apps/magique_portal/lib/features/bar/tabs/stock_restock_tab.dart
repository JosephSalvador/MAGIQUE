import 'package:flutter/material.dart';
import 'package:magique_bar_ui/magique_bar_ui.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_ui/magique_ui.dart';
import 'bar_receive_stock_tab.dart';

/// Dedicated **Menyu & Stoo** screen (single-table, zero sub-tabs).
/// Stock receiving lives on `BarReceiveStockTab` and venue/QR setup lives on `BarVenueSetupTab`.
class StockRestockTab extends StatefulWidget {
  final VoidCallback onCloseShift;
  final BarWorkspaceSnapshot snapshot;
  final String? fallbackBusinessUnitId;
  final bool isSwahili;
  final bool canManageGrnAndRestock;
  final Future<void> Function() onRefresh;
  final void Function(String message, {bool isError}) onNotify;

  const StockRestockTab({
    required this.onCloseShift,
    super.key,
    required this.snapshot,
    this.fallbackBusinessUnitId,
    required this.isSwahili,
    required this.canManageGrnAndRestock,
    required this.onRefresh,
    required this.onNotify,
  });

  @override
  State<StockRestockTab> createState() => _StockRestockTabState();
}

class _StockRestockTabState extends State<StockRestockTab> {
  String? _stationFilterId;
  bool _isBulkRestocking = false;
  bool _showPending = false;

  Future<void> _reviewReceipt(BarGrnModel receipt, bool approve) async {
    final sw = widget.isSwahili;
    final pin = await BarClassic.promptPin(
      context,
      title: approve
          ? (sw
              ? 'Idhinisha Mzigo · ${receipt.grnNumber}'
              : 'Approve Stock · ${receipt.grnNumber}')
          : (sw ? 'Kataa Mzigo' : 'Reject Stock'),
      subtitle:
          '${receipt.productName} · ${receipt.totalUnits} ${sw ? 'chupa' : 'units'}',
      isSwahili: sw,
    );
    if (pin == null) return;
    final res = await ApiService.reviewBarGrn(
        grnId: receipt.id, approve: approve, pin: pin);
    if (res['success'] == true) {
      await widget.onRefresh();
      widget.onNotify(
        approve
            ? (sw
                ? '${receipt.grnNumber} imeidhinishwa.'
                : '${receipt.grnNumber} approved.')
            : (sw
                ? '${receipt.grnNumber} imekataliwa.'
                : '${receipt.grnNumber} rejected.'),
      );
    } else {
      widget.onNotify(
          res['error']?.toString() ?? (sw ? 'Imeshindwa' : 'Action failed'),
          isError: true);
    }
  }

  Future<void> _requestRestockDialog(BarCatalogItem item) async {
    final sw = widget.isSwahili;
    final parLevel = item.minReorderPoint * 2;
    final deficit = parLevel - item.counterSealedUnits;
    final suggestedUnits = deficit > 0
        ? (item.isCrateAndUnit && item.unitsPerCrate > 1
            ? (((deficit + item.unitsPerCrate - 1) ~/ item.unitsPerCrate) *
                item.unitsPerCrate)
            : deficit)
        : (item.isCrateAndUnit ? item.unitsPerCrate : 6);

    int requestedQty = suggestedUnits.clamp(1, 999);
    final stationId = item.defaultStationId ??
        (widget.snapshot.stations.isNotEmpty
            ? widget.snapshot.stations.first.id
            : null);
    if (stationId == null) return;

    final presets = item.isCrateAndUnit && item.unitsPerCrate > 1
        ? [item.unitsPerCrate, item.unitsPerCrate * 2]
        : [6, 12, 24];

    int step = 0;
    String? errorMsg;
    bool submitting = false;

    await MagiqueFormPanel.show<void>(
      context: context,
      width: 480,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => MagiqueStepFormScaffold(
          title: sw ? 'Jaza Kaunta · ${item.name}' : 'Restock · ${item.name}',
          subtitle:
              '${item.stationName} · ${item.counterSealedUnits} ${item.unitType}',
          icon: Icons.move_to_inbox_rounded,
          steps: sw
              ? const ['Idadi', 'Thibitisha', 'Tayari']
              : const ['Quantity', 'Confirm', 'Done'],
          currentStep: step,
          errorMessage: errorMsg,
          isSubmitting: submitting,
          submitLabel: sw ? 'Tuma Ombi' : 'Send Request',
          onClose: () => Navigator.pop(ctx),
          onBack: () => setDlg(() {
            errorMsg = null;
            step = (step - 1).clamp(0, 2);
          }),
          onStepTap: (i) => setDlg(() {
            errorMsg = null;
            step = i;
          }),
          onNext: () => setDlg(() => step = 1),
          onSubmit: () async {
            setDlg(() {
              submitting = true;
              errorMsg = null;
            });
            final res = await ApiService.createBarRestockRequest(
              barStationId: stationId,
              barProductId: item.id,
              requestedUnits: requestedQty,
            );
            setDlg(() => submitting = false);
            if (res['success'] == true) {
              await widget.onRefresh();
              setDlg(() => step = 2);
              widget.onNotify(
                  sw ? 'Ombi limetumwa Stoo Kuu.' : 'Restock request sent.');
            } else {
              setDlg(() => errorMsg = res['error']?.toString() ??
                  (sw ? 'Imeshindwa' : 'Request failed'));
            }
          },
          child: step == 0
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${item.stationName}: ${item.counterSealedUnits} ${item.unitType}',
                          style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: BarClassic.muted),
                        ),
                        MagiqueStatusBadge.trafficLight(
                          status: item.needsRestock
                              ? (sw ? 'Stoo Chini' : 'Low Stock')
                              : (sw ? 'Stoo Salama' : 'In Stock'),
                          tone: item.needsRestock
                              ? TrafficLightTone.red
                              : TrafficLightTone.green,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    MagiqueQuickStepper(
                      label: sw ? 'Idadi ya Kuleta Kaunta' : 'Restock Qty',
                      unitLabel: item.unitType,
                      value: requestedQty,
                      min: 1,
                      presets: presets,
                      additivePresets: false,
                      onChanged: (v) => setDlg(() => requestedQty = v),
                    ),
                  ],
                )
              : step == 1
                  ? Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(sw ? 'Muhtasari wa Ombi' : 'Request Summary',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w800)),
                          const SizedBox(height: 10),
                          Text('${sw ? "Bidhaa" : "Item"}: ${item.name}'),
                          Text(
                              '${sw ? "Kaunta" : "Counter"}: ${item.stationName}'),
                          Text(
                              '${sw ? "Idadi" : "Quantity"}: $requestedQty ${item.unitType}'),
                        ],
                      ),
                    )
                  : MagiqueStepDoneView(
                      title: sw ? 'Ombi Limetumwa!' : 'Request Sent!',
                      subtitle: sw
                          ? 'Meneja wa Stoo anaweza kuidhinisha sasa.'
                          : 'Ready for Store Manager approval.',
                      summaryItems: [
                        MapEntry(sw ? 'Bidhaa' : 'Item', item.name),
                        MapEntry(sw ? 'Idadi' : 'Quantity',
                            '$requestedQty ${item.unitType}'),
                      ],
                    ),
        ),
      ),
    );
  }

  Future<void> _restockAllLow(List<BarCatalogItem> lowItems) async {
    if (lowItems.isEmpty || _isBulkRestocking) return;
    final sw = widget.isSwahili;
    setState(() => _isBulkRestocking = true);
    int sent = 0;
    for (final item in lowItems) {
      final stationId = item.defaultStationId ??
          (widget.snapshot.stations.isNotEmpty
              ? widget.snapshot.stations.first.id
              : null);
      if (stationId == null) continue;
      final parLevel = item.minReorderPoint * 2;
      final deficit = parLevel - item.counterSealedUnits;
      final qty = (deficit > 0
              ? deficit
              : (item.isCrateAndUnit ? item.unitsPerCrate : 6))
          .clamp(1, 999);
      final res = await ApiService.createBarRestockRequest(
        barStationId: stationId,
        barProductId: item.id,
        requestedUnits: qty,
      );
      if (res['success'] == true) sent++;
    }
    if (!mounted) return;
    setState(() => _isBulkRestocking = false);
    await widget.onRefresh();
    widget.onNotify(
      sw
          ? 'Maombi $sent ya kujaza kaunta yametumwa.'
          : 'Sent $sent restock requests.',
    );
  }

  Future<void> _fulfillRestockDialog(BarRestockModel transfer) async {
    final sw = widget.isSwahili;
    final matchingProduct = widget.snapshot.products
        .where((p) => p.id == transfer.barProductId)
        .firstOrNull;
    final requiresEmpties = matchingProduct?.requiresEmptyBottleReturn ?? false;

    int issuedUnits = transfer.requestedUnits;
    int allocationUnits = 0;
    String? allocationDevice;
    final unit = widget.snapshot.businessUnitId ?? widget.fallbackBusinessUnitId;
    List<String> terminals = [];
    if (unit != null) {
      try {
        final stock = await ApiService.offlineStockSources(unit);
        terminals = (stock['terminals'] as List? ?? []).whereType<String>().toList();
      } catch (_) {}
    }
    if (!mounted) return;
    int emptiesReturned = requiresEmpties ? transfer.requestedUnits : 0;

    int step = 0;
    String? errorMsg;
    bool submitting = false;

    await MagiqueFormPanel.show<void>(
      context: context,
      width: 480,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => MagiqueStepFormScaffold(
          title: sw
              ? 'Toa Stoo · ${transfer.productName}'
              : 'Dispatch · ${transfer.productName}',
          subtitle: '${transfer.transferCode} → ${transfer.stationName}',
          icon: Icons.local_shipping_outlined,
          steps: sw
              ? const ['Idadi', 'Chupa Tupu & PIN', 'Tayari']
              : const ['Units', 'Empties & PIN', 'Done'],
          currentStep: step,
          errorMessage: errorMsg,
          isSubmitting: submitting,
          submitLabel: sw ? 'Peleka Kaunta' : 'Send to Counter',
          onClose: () => Navigator.pop(ctx),
          onBack: () => setDlg(() {
            errorMsg = null;
            step = (step - 1).clamp(0, 2);
          }),
          onStepTap: (i) => setDlg(() {
            errorMsg = null;
            step = i;
          }),
          onNext: () => setDlg(() => step = 1),
          onSubmit: () async {
            const String? storePin = null;
            setDlg(() {
              submitting = true;
              errorMsg = null;
            });
            final res = await ApiService.fulfillBarRestock(
              transferId: transfer.id,
              issuedUnits: issuedUnits,
              emptyBottlesReturned: requiresEmpties ? emptiesReturned : 0,
              pin: storePin,
              allocationDeviceId: allocationDevice,
              allocationUnits: allocationUnits,
            );
            setDlg(() => submitting = false);
            if (res['success'] == true) {
              await widget.onRefresh();
              setDlg(() => step = 2);
              widget.onNotify(
                sw
                    ? 'Mzigo umetumwa ${transfer.stationName}.'
                    : 'Dispatched to ${transfer.stationName}.',
              );
            } else {
              setDlg(() => errorMsg = res['error']?.toString() ??
                  (sw ? 'Imeshindwa' : 'Dispatch failed'));
            }
          },
          child: step == 0
              ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [MagiqueQuickStepper(
                  label: sw ? 'Idadi Inayotoka Stoo Kuu' : 'Units Issued',
                  value: issuedUnits,
                  min: 1,
                  presets: [transfer.requestedUnits, 6, 12, 24],
                  additivePresets: false,
                  onChanged: (v) => setDlg(() { issuedUnits = v; if (allocationUnits > v) allocationUnits = v; }),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: allocationDevice,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: sw ? 'Terminal ya POS (hiari)' : 'POS terminal (optional)'),
                  items: [DropdownMenuItem<String>(value: '', child: Text(sw ? 'Stock ya kaunta tu' : 'Counter stock only')),
                    ...terminals.map((id) => DropdownMenuItem(value: id, child: Text(id, overflow: TextOverflow.ellipsis)))],
                  onChanged: (v) => setDlg(() { allocationDevice = v == '' ? null : v; allocationUnits = allocationDevice == null ? 0 : issuedUnits; }),
                ),
                if (allocationDevice != null) MagiqueQuickStepper(
                  label: sw ? 'Kiasi cha terminal' : 'Terminal allocation quantity', value: allocationUnits,
                  min: 0, presets: [0, issuedUnits], additivePresets: false,
                  onChanged: (v) => setDlg(() => allocationUnits = v.clamp(0, issuedUnits)),
                ),
                if (terminals.isEmpty) Text(sw ? 'Hakuna POS iliyoandaliwa. Andaa POS kwanza.' : 'Prepare a POS first to allocate stock.'),
              ])
              : step == 1
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (requiresEmpties) ...[
                          MagiqueQuickStepper(
                            label: sw
                                ? 'Chupa Tupu Zilizorudishwa'
                                : 'Empty Bottles Returned',
                            value: emptiesReturned,
                            min: 0,
                            presets: [0, issuedUnits],
                            additivePresets: false,
                            onChanged: (v) => setDlg(() => emptiesReturned = v),
                          ),
                          const SizedBox(height: 14),
                        ],
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.borderLight),
                          ),
                          child: Text(
                            sw
                                ? 'Bonyeza "Idhinisha & Toa" kisha weka PIN yako ya Stoo Kuu kuhamisha $issuedUnits kwenda ${transfer.stationName}.'
                                : 'Tap "Approve & Dispatch" and enter your Store PIN to move $issuedUnits to ${transfer.stationName}.',
                            style: const TextStyle(
                                fontSize: 12.5, color: AppColors.textSecondary),
                          ),
                        ),
                      ],
                    )
                  : MagiqueStepDoneView(
                      title: sw ? 'Mzigo Umetumwa!' : 'Stock Dispatched!',
                      summaryItems: [
                        MapEntry(sw ? 'Bidhaa' : 'Item', transfer.productName),
                        MapEntry(
                            sw ? 'Kaunta' : 'Counter', transfer.stationName),
                        MapEntry(sw ? 'Idadi' : 'Units', '$issuedUnits'),
                      ],
                    ),
        ),
      ),
    );
  }

  Future<void> _openHiddenProductsDialog(String? buId) async {
    final sw = widget.isSwahili;
    List<Map<String, dynamic>> hidden =
        await ApiService.fetchHiddenBarProducts(businessUnitId: buId);
    if (!mounted) return;
    bool restoring = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Row(
            children: [
              const Icon(Icons.visibility_outlined,
                  size: 20, color: AppColors.primaryBlue),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  sw
                      ? 'Bidhaa Zilizofichwa (${hidden.length})'
                      : 'Hidden Products (${hidden.length})',
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(ctx),
                icon: const Icon(Icons.close, size: 18),
              ),
            ],
          ),
          content: SizedBox(
            width: 480,
            child: hidden.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Text(
                      sw
                          ? 'Hakuna bidhaa iliyofichwa kwenye POS.'
                          : 'No hidden products found.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                  )
                : ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 360),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: hidden.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final item = hidden[i];
                        final id = item['id'].toString();
                        final name = (item['name'] ?? '').toString();
                        final cat = (item['category'] ?? '').toString();
                        final price =
                            (item['sellingPriceTzs'] as num?)?.toDouble() ?? 0;
                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 4, vertical: 2),
                          title: Text(name,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 13.5)),
                          subtitle: Text('$cat · ${BarClassic.tzs(price)}',
                              style: const TextStyle(fontSize: 12)),
                          trailing: FilledButton.icon(
                            onPressed: restoring
                                ? null
                                : () async {
                                    setDlg(() => restoring = true);
                                    final res = await ApiService
                                        .setBarProductPosVisibility(id,
                                            isActive: true);
                                    if (!ctx.mounted) return;
                                    if (res['success'] == true) {
                                      setDlg(() {
                                        hidden = hidden
                                            .where(
                                                (e) => e['id'].toString() != id)
                                            .toList();
                                        restoring = false;
                                      });
                                      widget.onNotify(sw
                                          ? '$name imerudishwa kwenye POS'
                                          : '$name restored to POS');
                                      await widget.onRefresh();
                                    } else {
                                      setDlg(() => restoring = false);
                                      widget.onNotify(
                                        res['error']?.toString() ??
                                            (sw
                                                ? 'Imeshindikana kurudisha'
                                                : 'Restore failed'),
                                        isError: true,
                                      );
                                    }
                                  },
                            icon: const Icon(Icons.restore_rounded, size: 15),
                            label: Text(sw ? 'Rudisha POS' : 'Restore',
                                style: const TextStyle(fontSize: 12)),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.successGreen,
                              foregroundColor: Colors.white,
                              visualDensity: VisualDensity.compact,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(sw ? 'Funga' : 'Close')),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmHideFromPos(BarCatalogItem p) async {
    final sw = widget.isSwahili;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(sw
            ? 'Ondoa "${p.name}" kwenye POS?'
            : 'Remove "${p.name}" from POS?'),
        content: Text(
          sw
              ? 'Bidhaa hii haitaonekana tena kwenye skrini ya kuuzia ya POS wala menyu ya QR, lakini kumbukumbu za mauzo na stoo zitabaki salama.'
              : 'This product will immediately disappear from the POS selling screen and Guest QR menu, while preserving all past sales and stock records.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(sw ? 'Ghairi' : 'Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.dangerRed,
                foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(sw ? 'Ondoa kwenye POS' : 'Remove from POS'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final res =
        await ApiService.setBarProductPosVisibility(p.id, isActive: false);
    if (!mounted) return;
    if (res['success'] == true) {
      widget.onNotify(
        sw
            ? '"${p.name}" imeondolewa kwenye POS'
            : '"${p.name}" removed from POS',
      );
      await widget.onRefresh();
    } else {
      widget.onNotify(
        res['error']?.toString() ??
            (sw ? 'Imeshindwa kuondoa bidhaa' : 'Failed to remove product'),
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;
    final buId =
        widget.snapshot.businessUnitId ?? widget.fallbackBusinessUnitId;
    final pendingReceipts = widget.snapshot.grnReceipts
        .where((g) => g.status == 'Pending')
        .toList();
    final pendingRestocks = widget.snapshot.restockTransfers
        .where((r) => r.status == 'Pending' || r.status == 'Dispatched')
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.canManageGrnAndRestock &&
            (pendingReceipts.isNotEmpty || pendingRestocks.isNotEmpty)) ...[
          _buildPendingStrip(sw, pendingReceipts, pendingRestocks),
          const SizedBox(height: 8),
        ],
        _buildStockAndMenuView(sw, buId, pendingReceipts, pendingRestocks),
      ],
    );
  }

  Widget _buildPendingStrip(
    bool sw,
    List<BarGrnModel> pendingReceipts,
    List<BarRestockModel> pendingRestocks,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.cardSurface,
        borderRadius: AppRadius.radiusLg,
        border: Border.all(
            color: TrafficLightTone.amber.foreground.withValues(alpha: 0.4)),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => setState(() => _showPending = !_showPending),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(children: [
                Icon(Icons.pending_actions_rounded,
                    size: 18, color: TrafficLightTone.amber.foreground),
                const SizedBox(width: 8),
                Expanded(
                    child: Text(
                  sw
                      ? 'Inasubiri hatua: ${pendingReceipts.length} mizigo · ${pendingRestocks.length} kaunta'
                      : 'Needs action: ${pendingReceipts.length} deliveries · ${pendingRestocks.length} counter transfers',
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 12.5),
                )),
                Icon(_showPending ? Icons.expand_less : Icons.expand_more,
                    size: 20),
              ]),
            ),
          ),
          if (_showPending) ...[
            const SizedBox(height: 8),
            ...pendingReceipts.map((g) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      MagiqueStatusBadge.trafficLight(
                        status: sw ? 'Mzigo Mpya' : 'Incoming',
                        tone: TrafficLightTone.amber,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${g.productName} (${g.totalUnits}) · ${g.supplierName}${g.invoiceAttachmentName != null ? ' · 📎 ${g.invoiceAttachmentName}' : ''}',
                          style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary),
                        ),
                      ),
                      TextButton(
                        onPressed: () => _reviewReceipt(g, false),
                        child: Text(sw ? 'Kataa' : 'Reject',
                            style: TextStyle(
                                color: TrafficLightTone.red.foreground,
                                fontSize: 12)),
                      ),
                      const SizedBox(width: 4),
                      ElevatedButton(
                        onPressed: () => _reviewReceipt(g, true),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: TrafficLightTone.green.foreground,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                        ),
                        child: Text(sw ? 'Idhinisha' : 'Approve',
                            style: const TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ),
                )),
            ...pendingRestocks.map((r) {
              final isDispatched = r.status == 'Dispatched';
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    MagiqueStatusBadge.trafficLight(
                      status: isDispatched
                          ? (sw ? 'Njiani' : 'In Transit')
                          : (sw ? 'Jaza Kaunta' : 'Restock'),
                      tone: isDispatched
                          ? TrafficLightTone.amber
                          : TrafficLightTone.red,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isDispatched
                            ? '${r.productName} (${r.issuedUnits} → ${r.stationName})'
                            : '${r.productName} (${r.requestedUnits} → ${r.stationName})',
                        style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary),
                      ),
                    ),
                    if (isDispatched)
                      MagiqueStatusBadge.trafficLight(
                          status: sw ? 'Inasubiri' : 'Waiting',
                          tone: TrafficLightTone.amber)
                    else
                      ElevatedButton(
                        onPressed: () => _fulfillRestockDialog(r),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryBlue,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                        ),
                        child: Text(sw ? 'Toa Stoo' : 'Dispatch',
                            style: const TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w700)),
                      ),
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  Widget _buildStockAndMenuView(
    bool sw,
    String? buId,
    List<BarGrnModel> pendingReceipts,
    List<BarRestockModel> pendingRestocks,
  ) {
    final allProducts = widget.snapshot.products;
    final lowItems = allProducts.where((p) => p.needsRestock).toList();
    final approvalsCount = pendingReceipts.length + pendingRestocks.length;
    final products = allProducts.where((p) {
      if (_stationFilterId != null && p.defaultStationId != _stationFilterId)
        return false;
      return true;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildStockJourney(
            sw, allProducts.length, lowItems.length, approvalsCount),
        const SizedBox(height: 10),
        MagiqueDataTable<BarCatalogItem>(
          items: products,
          itemId: (p) => p.id,
          title: sw ? 'Menyu & Stoo' : 'Menu & Stock',
          isSwahili: sw,
          showDensityToggle: true,
          toolbarActions: [
            if (widget.canManageGrnAndRestock)
              PopupMenuButton<String>(
                tooltip: sw ? 'Vitendo vingine' : 'More actions',
                onSelected: (value) {
                  if (value == 'hidden') _openHiddenProductsDialog(buId);
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'hidden',
                    child: Text(sw
                        ? 'Rudisha bidhaa zilizofichwa'
                        : 'Restore hidden products'),
                  ),
                ],
                icon: const Icon(Icons.more_horiz_rounded),
              ),
            if (lowItems.isNotEmpty)
              ElevatedButton.icon(
                onPressed:
                    _isBulkRestocking ? null : () => _restockAllLow(lowItems),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryBlue,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  visualDensity: VisualDensity.compact,
                ),
                icon: const Icon(Icons.bolt_rounded, size: 15),
                label: Text(
                  _isBulkRestocking
                      ? '...'
                      : (sw
                          ? 'Jaza Zote (${lowItems.length})'
                          : 'Restock All (${lowItems.length})'),
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
          ],
          filterBar: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    showCheckmark: false,
                    label: Text(sw ? 'Zote' : 'All',
                        style: const TextStyle(
                            fontSize: 11.5, fontWeight: FontWeight.w700)),
                    selected: _stationFilterId == null,
                    onSelected: (_) => setState(() => _stationFilterId = null),
                    selectedColor: AppColors.primaryBlue,
                    labelStyle: TextStyle(
                        color: _stationFilterId == null
                            ? Colors.white
                            : AppColors.textPrimary),
                  ),
                ),
                for (final s in widget.snapshot.stations)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      showCheckmark: false,
                      label: Text(s.name,
                          style: const TextStyle(
                              fontSize: 11.5, fontWeight: FontWeight.w700)),
                      selected: _stationFilterId == s.id,
                      onSelected: (_) => setState(() => _stationFilterId =
                          _stationFilterId == s.id ? null : s.id),
                      selectedColor: AppColors.primaryBlue,
                      labelStyle: TextStyle(
                          color: _stationFilterId == s.id
                              ? Colors.white
                              : AppColors.textPrimary),
                    ),
                  ),
              ],
            ),
          ),
          searchHint: sw
              ? 'Tafuta kinywaji, chakula, au stoo...'
              : 'Search item or counter...',
          searchMatcher: (p, q) =>
              p.name.toLowerCase().contains(q) ||
              p.code.toLowerCase().contains(q) ||
              p.stationName.toLowerCase().contains(q),
          onRowTap: (p) => _showProductDetailDrawer(context, p, sw),
          mobileCardBuilder: (ctx, p) => _buildMobileItemCard(p, sw),
          columns: [
            MagiqueTableColumn<BarCatalogItem>(
              id: 'product',
              label: sw ? 'BIDHAA' : 'ITEM',
              sortable: true,
              comparator: (a, b) => a.name.compareTo(b.name),
              cellBuilder: (ctx, p) => Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.name,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                          color: AppColors.textPrimary)),
                  Text('${p.code} · ${p.stationName}',
                      style: const TextStyle(
                          fontSize: 11, color: AppColors.textMuted)),
                ],
              ),
            ),
            MagiqueTableColumn<BarCatalogItem>(
              id: 'main_store',
              label: sw ? 'STOO KUU' : 'MAIN STORE',
              numeric: true,
              sortable: true,
              comparator: (a, b) =>
                  a.mainStoreUnits.compareTo(b.mainStoreUnits),
              cellBuilder: (ctx, p) => p.isPortion
                  ? const Text('—',
                      style: TextStyle(color: AppColors.textMuted))
                  : Text(p.mainStoreFormatted,
                      style: AppTypography.tabularStyle(
                          fontSize: 12, fontWeight: FontWeight.w700)),
            ),
            MagiqueTableColumn<BarCatalogItem>(
              id: 'counter',
              label: sw ? 'KAUNTA' : 'COUNTER',
              numeric: true,
              sortable: true,
              comparator: (a, b) =>
                  a.counterSealedUnits.compareTo(b.counterSealedUnits),
              cellBuilder: (ctx, p) => p.isPortion
                  ? Text(sw ? 'Jikoni' : 'Kitchen',
                      style: const TextStyle(
                          fontSize: 11.5, color: AppColors.textMuted))
                  : Text(
                      p.counterStockFormatted,
                      style: AppTypography.tabularStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: p.needsRestock
                            ? TrafficLightTone.red.foreground
                            : AppColors.textPrimary,
                      ),
                    ),
            ),
            MagiqueTableColumn<BarCatalogItem>(
              id: 'price',
              label: sw ? 'BEI' : 'PRICE',
              numeric: true,
              sortable: true,
              comparator: (a, b) => a.priceTzs.compareTo(b.priceTzs),
              cellBuilder: (ctx, p) => Text(
                BarClassic.tzs(p.priceTzs),
                style: AppTypography.tabularStyle(
                    fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
            MagiqueTableColumn<BarCatalogItem>(
              id: 'action',
              label: sw ? 'HATUA' : 'ACTION',
              cellBuilder: (ctx, p) {
                Widget primaryBtn;
                if (p.isPortion) {
                  primaryBtn = const Text('—',
                      style: TextStyle(color: AppColors.textMuted));
                } else if (p.needsRestock) {
                  primaryBtn = ElevatedButton(
                    onPressed: () => _requestRestockDialog(p),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryBlue,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                    ),
                    child: Text(sw ? 'Jaza Kaunta' : 'Restock',
                        style: const TextStyle(
                            fontSize: 11.5, fontWeight: FontWeight.w700)),
                  );
                } else if (!widget.canManageGrnAndRestock) {
                  return const Text('—',
                      style: TextStyle(color: AppColors.textMuted));
                } else {
                  primaryBtn = OutlinedButton(
                    onPressed: () => BarReceiveStockTab.openReceivePanel(
                      context: context,
                      snapshot: widget.snapshot,
                      businessUnitId: widget.snapshot.businessUnitId ??
                          widget.fallbackBusinessUnitId,
                      isSwahili: sw,
                      onRefresh: widget.onRefresh,
                      onNotify: widget.onNotify,
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      side: const BorderSide(color: AppColors.borderLight),
                    ),
                    child: Text(sw ? '+ Pokea' : '+ Receive',
                        style: const TextStyle(
                            fontSize: 11.5, fontWeight: FontWeight.w700)),
                  );
                }
                if (!widget.canManageGrnAndRestock) return primaryBtn;
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    primaryBtn,
                    const SizedBox(width: 4),
                    IconButton(
                      tooltip: sw ? 'Ondoa kwenye POS' : 'Remove from POS',
                      padding: EdgeInsets.zero,
                      constraints:
                          const BoxConstraints(minWidth: 30, minHeight: 30),
                      icon: const Icon(Icons.visibility_off_outlined,
                          size: 17, color: AppColors.dangerRed),
                      onPressed: () => _confirmHideFromPos(p),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStockJourney(
      bool sw, int productCount, int lowCount, int pendingCount) {
    final stages = [
      (sw ? '1  Bidhaa' : '1  Products', Icons.inventory_2_outlined),
      (sw ? '2  Stoo kuu' : '2  Main store', Icons.warehouse_outlined),
      (sw ? '3  Kaunta' : '3  Counters', Icons.storefront_outlined),
    ];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.cardSurface,
        borderRadius: AppRadius.radiusLg,
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 18, runSpacing: 8, children: [
          for (var i = 0; i < stages.length; i++)
            Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(stages[i].$2, size: 16, color: AppColors.primaryBlue),
              const SizedBox(width: 5),
              Text(stages[i].$1,
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w700)),
              if (i < stages.length - 1) ...[
                const SizedBox(width: 10),
                const Icon(Icons.arrow_forward_rounded,
                    size: 14, color: AppColors.textMuted),
              ],
            ]),
        ]),
        const SizedBox(height: 5),
        Text(
          sw
              ? 'Bidhaa: $productCount  ·  Kaunta zinahitaji kujazwa: $lowCount  ·  Inasubiri: $pendingCount'
              : '$productCount products  ·  Counters low: $lowCount  ·  Waiting: $pendingCount',
          style:
              const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
        ),
      ]),
    );
  }

  Widget _buildMobileItemCard(BarCatalogItem p, bool sw) {
    return Container(
      padding: AppSpacing.paddingBase,
      decoration: BoxDecoration(
        color: AppColors.cardSurface,
        borderRadius: AppRadius.radiusLg,
        border: Border.all(color: AppColors.borderLight),
        boxShadow: AppShadows.card,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.name,
                    style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                        color: AppColors.textPrimary)),
                const SizedBox(height: 2),
                Text(
                  '${sw ? 'Stoo' : 'Store'}: ${p.mainStoreFormatted} · ${sw ? 'Kaunta' : 'Counter'}: ${p.counterStockFormatted}',
                  style: const TextStyle(
                      fontSize: 12, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          if (!p.isPortion)
            ElevatedButton(
              onPressed: () => _requestRestockDialog(p),
              style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryBlue,
                  foregroundColor: Colors.white,
                  elevation: 0),
              child: Text(sw ? 'Jaza' : 'Restock',
                  style: const TextStyle(fontSize: 12)),
            ),
        ],
      ),
    );
  }

  void _showProductDetailDrawer(
      BuildContext context, BarCatalogItem p, bool sw) {
    MagiqueDetailDrawer.show(
      context,
      title: p.name,
      subtitle: '${p.code} · ${p.stationName}',
      icon: Icons.local_bar_rounded,
      iconColor: AppColors.primaryBlue,
      badge: MagiqueStatusBadge.trafficLight(
        status: p.needsRestock
            ? (sw ? 'Stoo Chini' : 'Low Stock')
            : (sw ? 'Stoo Salama' : 'In Stock'),
        tone: p.needsRestock ? TrafficLightTone.red : TrafficLightTone.green,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MagiqueDetailSection(
            title: sw ? 'Stoo' : 'Stock Levels',
            children: [
              MagiqueDetailKeyValueRow(
                  label: sw ? 'Stoo Kuu' : 'Main Store',
                  value: p.mainStoreFormatted,
                  isTabular: true),
              MagiqueDetailKeyValueRow(
                label: sw ? 'Kaunta' : 'Counter',
                value: p.counterStockFormatted,
                isTabular: true,
                valueColor: p.needsRestock
                    ? TrafficLightTone.red.foreground
                    : TrafficLightTone.green.foreground,
              ),
              MagiqueDetailKeyValueRow(
                  label: sw ? 'Chupa Tupu' : 'Empty Bottles',
                  value: '${p.emptyBottlesOnHand}',
                  isTabular: true),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          MagiqueDetailSection(
            title: sw ? 'Bei' : 'Prices',
            children: [
              if (widget.canManageGrnAndRestock)
                TextButton.icon(
                  icon: const Icon(Icons.edit_outlined),
                  label: Text(sw ? 'Badilisha Bei' : 'Edit Price'),
                  onPressed: () async {
                    final input = TextEditingController(text: p.priceTzs.toStringAsFixed(0));
                    final value = await showDialog<double>(context: context, builder: (dialog) => AlertDialog(
                      title: Text(sw ? 'Bei ya Kuuza' : 'Selling Price'),
                      content: TextField(controller: input, keyboardType: TextInputType.number),
                      actions: [TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('Cancel')),
                        FilledButton(onPressed: () {
                          final price = double.tryParse(input.text);
                          if (price != null && price > 0) Navigator.pop(dialog, price);
                        }, child: Text(sw ? 'Hifadhi' : 'Save'))],
                    ));
                    if (value == null) return;
                    try {
                      final ok = await ApiService.setStorePrice(p.id, value);
                      if (ok) await widget.onRefresh();
                      widget.onNotify(ok ? (sw ? 'Bei imehifadhiwa' : 'Price saved') : 'Store manager access required.', isError: !ok);
                    } catch (_) { widget.onNotify('Could not save price.', isError: true); }
                  },
                ),

              MagiqueDetailKeyValueRow(
                  label: sw ? 'Bei ya Kuuza' : 'Sell Price',
                  value: BarClassic.tzs(p.priceTzs),
                  isTabular: true),
              if (p.allowTotSale && p.totSellingPriceTzs > 0)
                MagiqueDetailKeyValueRow(
                    label: sw ? 'Bei ya Tot' : 'Tot Price',
                    value: BarClassic.tzs(p.totSellingPriceTzs),
                    isTabular: true),
            ],
          ),
        ],
      ),
      footerActions: p.isPortion
          ? null
          : [
              if (widget.canManageGrnAndRestock)
                OutlinedButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                    BarReceiveStockTab.openReceivePanel(
                      context: context,
                      snapshot: widget.snapshot,
                      businessUnitId: widget.snapshot.businessUnitId ??
                          widget.fallbackBusinessUnitId,
                      isSwahili: sw,
                      onRefresh: widget.onRefresh,
                      onNotify: widget.onNotify,
                    );
                  },
                  child: Text(sw ? '+ Pokea Mzigo' : '+ Receive Stock'),
                ),
              ElevatedButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  _requestRestockDialog(p);
                },
                style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryBlue,
                    foregroundColor: Colors.white),
                child: Text(sw ? 'Jaza Kaunta' : 'Restock'),
              ),
            ],
    );
  }
}
