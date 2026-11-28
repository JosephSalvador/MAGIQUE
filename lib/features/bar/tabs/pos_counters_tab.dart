import 'package:flutter/material.dart';
import '../../../core/services/api_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens/design_tokens.dart';
import '../../../core/utils/responsive.dart';
import '../bar_models.dart';
import '../bar_ui_kit.dart';

class _CartEntry {
  final String key;
  final String? productId;
  final String? recipeId;
  final String saleMode; // WholeUnit | SingleTot | DoubleTot | CocktailRecipe | Portion
  final String label;
  final String stationName;
  final double unitPriceTzs;
  int quantity;

  _CartEntry({
    required this.key,
    this.productId,
    this.recipeId,
    required this.saleMode,
    required this.label,
    required this.stationName,
    required this.unitPriceTzs,
  }) : quantity = 1;

  double get lineTotal => unitPriceTzs * quantity;
}

/// Tab 0: Minimalist Classic POS & Multi-Counter Routing
/// Sub-views: [0] Order Pad (Waiter) · [1] Cashier (Pay-First & Tabs) · [2] Counter Queue (BDS)
class PosCountersTab extends StatefulWidget {
  final BarWorkspaceSnapshot snapshot;
  final bool isSwahili;
  final bool canVoidItems;
  final Future<void> Function() onRefresh;
  final void Function(String message, {bool isError}) onNotify;

  const PosCountersTab({
    super.key,
    required this.snapshot,
    required this.isSwahili,
    required this.canVoidItems,
    required this.onRefresh,
    required this.onNotify,
  });

  @override
  State<PosCountersTab> createState() => _PosCountersTabState();
}

class _PosCountersTabState extends State<PosCountersTab> {
  int _mode = 0; // 0: Order Pad, 1: Cashier, 2: Counter Queue (BDS)
  String? _selectedStationFilterId;
  String? _selectedBdsStationId;
  String? _selectedTableId;
  String _selectedTableLabel = 'T-01';
  String _paymentMode = 'PayFirst';
  final Map<String, _CartEntry> _cart = {};
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _syncDefaults();
  }

  @override
  void didUpdateWidget(covariant PosCountersTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncDefaults();
  }

  void _syncDefaults() {
    if (_selectedTableId == null && widget.snapshot.zones.isNotEmpty) {
      final firstZone = widget.snapshot.zones.first;
      if (firstZone.tables.isNotEmpty) {
        _selectedTableId = firstZone.tables.first.id;
        _selectedTableLabel = firstZone.tables.first.label;
        _paymentMode = firstZone.paymentMode;
      }
    }
    if (_selectedBdsStationId == null && widget.snapshot.stations.isNotEmpty) {
      _selectedBdsStationId = widget.snapshot.stations.first.id;
    }
  }

  void _addToCart({
    String? productId,
    String? recipeId,
    required String saleMode,
    required String label,
    required String stationName,
    required double unitPrice,
  }) {
    final key = '${productId ?? recipeId}::$saleMode';
    setState(() {
      if (_cart.containsKey(key)) {
        _cart[key]!.quantity += 1;
      } else {
        _cart[key] = _CartEntry(
          key: key,
          productId: productId,
          recipeId: recipeId,
          saleMode: saleMode,
          label: label,
          stationName: stationName,
          unitPriceTzs: unitPrice,
        );
      }
    });
  }

  Future<void> _submitOrder() async {
    if (_cart.isEmpty || _submitting) return;
    setState(() => _submitting = true);
    final itemsPayload = _cart.values
        .map((e) => {
              if (e.productId != null) 'barProductId': e.productId,
              if (e.recipeId != null) 'drinkRecipeId': e.recipeId,
              'saleMode': e.saleMode,
              'quantity': e.quantity,
            })
        .toList();

    final res = await ApiService.createBarOrder(
      businessUnitId: widget.snapshot.businessUnitId,
      venueTableId: _selectedTableId,
      tableOrTabLabel: _selectedTableLabel,
      paymentModeOverride: _paymentMode,
      items: itemsPayload,
    );

    if (!mounted) return;
    setState(() => _submitting = false);

    if (res['success'] == true) {
      final data = res['data'] as Map<String, dynamic>?;
      final ordNum = data?['orderNumber'] ?? '';
      final ticketCount = ((data?['tickets'] as List<dynamic>?) ?? []).length;
      setState(() => _cart.clear());
      await widget.onRefresh();
      widget.onNotify(
        widget.isSwahili
            ? 'Oda $ordNum imetumwa ($ticketCount counters). ${_paymentMode == 'PayFirst' ? 'Subiri malipo ya Cashier.' : 'Imefika counters.'}'
            : 'Order $ordNum routed to $ticketCount counter(s). ${_paymentMode == 'PayFirst' ? 'Awaiting Cashier payment.' : 'Queued at stations.'}',
      );
      if (_paymentMode == 'PayFirst') {
        setState(() => _mode = 1); // Guide smoothly to Cashier to confirm Pay-First
      }
    } else {
      widget.onNotify(res['error']?.toString() ?? 'Failed to submit order', isError: true);
    }
  }

  Future<void> _confirmPaymentDialog(BarOrderModel order) async {
    String method = 'Cash';
    final refCtrl = TextEditingController();
    final amtCtrl = TextEditingController(text: order.balanceDueTzs.toStringAsFixed(0));

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => AlertDialog(
          backgroundColor: BarClassic.surface,
          shape: RoundedRectangleBorder(borderRadius: AppRadius.radiusMd, side: const BorderSide(color: BarClassic.border)),
          title: Text(
            widget.isSwahili ? 'Thibitisha Malipo · ${order.orderNumber}' : 'Confirm Payment · ${order.orderNumber}',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${order.tableOrTabLabel} · ${BarClassic.tzs(order.balanceDueTzs)}',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: BarClassic.muted),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: ['Cash', 'M-Pesa', 'Mixx by Yas', 'Airtel Money', 'Card'].map((m) {
                    final active = method == m;
                    return ChoiceChip(
                      label: Text(m, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: active ? Colors.white : BarClassic.ink)),
                      selected: active,
                      selectedColor: BarClassic.ink,
                      backgroundColor: BarClassic.subtleSurface,
                      onSelected: (_) => setModal(() => method = m),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: amtCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: widget.isSwahili ? 'Kiasi (TZS)' : 'Amount (TZS)',
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
                  ),
                ),
                if (method != 'Cash') ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: refCtrl,
                    decoration: InputDecoration(
                      labelText: widget.isSwahili ? 'Namba ya Muamala (Ref)' : 'Transaction Reference',
                      isDense: true,
                      border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(widget.isSwahili ? 'Ghairi' : 'Cancel')),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(backgroundColor: BarClassic.ink, foregroundColor: Colors.white, elevation: 0),
              child: Text(widget.isSwahili ? 'Thibitisha & Fungua Tiketi' : 'Confirm & Release Tickets'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true) {
      final amt = double.tryParse(amtCtrl.text.trim()) ?? order.balanceDueTzs;
      final res = await ApiService.recordBarOrderPayment(
        orderId: order.id,
        amountTzs: amt,
        paymentMethod: method,
        referenceCode: refCtrl.text.trim().isEmpty ? null : refCtrl.text.trim(),
      );
      if (res['success'] == true) {
        await widget.onRefresh();
        widget.onNotify(
          widget.isSwahili
              ? 'Malipo yamethibitishwa ($method). Tiketi zimefunguliwa counters!'
              : 'Payment confirmed ($method). Counter tickets released!',
        );
      } else {
        widget.onNotify(res['error']?.toString() ?? 'Payment failed', isError: true);
      }
    }
    refCtrl.dispose();
    amtCtrl.dispose();
  }

  Future<void> _voidItem(BarOrderModel order, BarOrderLineModel item) async {
    final reasonCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: BarClassic.surface,
        title: Text(widget.isSwahili ? 'Futa Kinywaji / Void Item' : 'Manager Void Override', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
        content: TextField(
          controller: reasonCtrl,
          decoration: InputDecoration(
            labelText: widget.isSwahili ? 'Sababu ya Kufuta (Lazima)' : 'Mandatory Void Reason',
            border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(widget.isSwahili ? 'Ghairi' : 'Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, reasonCtrl.text.trim().isNotEmpty),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.dangerRed, foregroundColor: Colors.white, elevation: 0),
            child: Text(widget.isSwahili ? 'Endelea (PIN)' : 'Continue (PIN)'),
          ),
        ],
      ),
    );

    if (ok == true && mounted) {
      final pin = await BarClassic.promptPin(
        context,
        title: widget.isSwahili ? 'PIN ya Meneja (Override)' : 'Manager Override PIN',
        subtitle: '${item.quantity}x ${item.itemName} · ${BarClassic.tzs(item.lineTotalTzs)}',
        isSwahili: widget.isSwahili,
      );
      if (pin != null) {
        final res = await ApiService.voidBarOrderItem(
          orderId: order.id,
          itemId: item.id,
          reason: reasonCtrl.text.trim(),
          managerPin: pin,
        );
        if (res['success'] == true) {
          await widget.onRefresh();
          widget.onNotify(widget.isSwahili ? 'Kipengele kimefutwa kwa PIN ya Meneja.' : 'Item voided with Manager PIN.');
        } else {
          widget.onNotify(res['error']?.toString() ?? 'Void failed', isError: true);
        }
      }
    }
    reasonCtrl.dispose();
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
    final unpaidCount = widget.snapshot.activeOrders.where((o) => o.paymentStatus != 'Paid' && o.status != 'Voided').length;
    final queuedCount = widget.snapshot.stationTickets.where((t) => t.status == 'Queued').length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Minimalist Sub-mode Bar
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: BarClassic.subtleSurface,
                borderRadius: AppRadius.radiusSm,
                border: Border.all(color: BarClassic.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _modePill(0, sw ? 'Chukua Oda' : 'Order Pad'),
                  _modePill(1, sw ? 'Cashier ($unpaidCount)' : 'Cashier ($unpaidCount)'),
                  _modePill(2, sw ? 'Counters ($queuedCount)' : 'Counter Queue ($queuedCount)'),
                ],
              ),
            ),
            if (_mode == 0)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  BarClassic.tag(
                    _paymentMode == 'PayFirst'
                        ? (sw ? 'LIPA KWANZA (PAY-FIRST)' : 'PAY-FIRST MODE')
                        : (sw ? 'OPEN TAB (VIP)' : 'OPEN TAB MODE'),
                    bg: _paymentMode == 'PayFirst' ? AppColors.warningBg : AppColors.primaryBlueTint,
                    fg: _paymentMode == 'PayFirst' ? AppColors.warningAmber : AppColors.primaryBlue,
                    borderColor: _paymentMode == 'PayFirst' ? AppColors.warningAmber.withValues(alpha: 0.3) : AppColors.primaryBlue.withValues(alpha: 0.25),
                  ),
                ],
              ),
          ],
        ),
        const SizedBox(height: 16),
        if (_mode == 0) _buildOrderPad(context)
        else if (_mode == 1) _buildCashierView()
        else _buildCounterBdsView(),
      ],
    );
  }

  Widget _modePill(int index, String label) {
    final active = _mode == index;
    return InkWell(
      onTap: () => setState(() => _mode = index),
      borderRadius: BorderRadius.circular(5),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: active ? BarClassic.ink : Colors.transparent,
          borderRadius: BorderRadius.circular(5),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: active ? Colors.white : BarClassic.muted,
          ),
        ),
      ),
    );
  }

  // ── SUB-VIEW 0: WAITER ORDER PAD (UNIFIED MULTI-COUNTER) ───────────────────
  Widget _buildOrderPad(BuildContext context) {
    final sw = widget.isSwahili;
    final isWide = !Responsive.isMobile(context);

    final filteredProducts = widget.snapshot.products.where((p) {
      if (_selectedStationFilterId == null) return true;
      return p.defaultStationId == _selectedStationFilterId;
    }).toList();

    final leftColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Table & Zone Selector (Compact Classic Strip)
        BarClassic.card(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BarClassic.sectionLabel(
                sw ? '1. Chagua Meza / Eneo' : '1. Select Zone & Table',
                trailing: InkWell(
                  onTap: () => setState(() => _paymentMode = _paymentMode == 'PayFirst' ? 'OpenTab' : 'PayFirst'),
                  child: Text(
                    sw ? 'Badili: $_paymentMode' : 'Switch: $_paymentMode',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.primaryBlue),
                  ),
                ),
              ),
              if (widget.snapshot.zones.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    sw ? 'Hakuna meza zilizosajiliwa. Chagua oda ya kaunta moja kwa moja.' : 'No venue tables configured. Serving at main counter.',
                    style: const TextStyle(fontSize: 11.5, color: BarClassic.muted),
                  ),
                )
              else
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: widget.snapshot.zones.expand((z) {
                  return z.tables.map((t) {
                    final selected = _selectedTableId == t.id;
                    return InkWell(
                      onTap: () => setState(() {
                        _selectedTableId = t.id;
                        _selectedTableLabel = t.label;
                        _paymentMode = z.paymentMode;
                      }),
                      borderRadius: BorderRadius.circular(5),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: selected ? BarClassic.ink : BarClassic.subtleSurface,
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(color: selected ? BarClassic.ink : BarClassic.border),
                        ),
                        child: Text(
                          '${t.label} · ${z.isPayFirst ? 'Pay' : 'VIP'}',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: selected ? Colors.white : BarClassic.ink,
                          ),
                        ),
                      ),
                    );
                  });
                }).toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 2. Counter Filter & Menu Catalog
        BarClassic.card(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BarClassic.sectionLabel(sw ? '2. Chagua Vinywaji / Chakula / Shisha' : '2. Menu Across All Counters'),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _stationFilterChip(null, sw ? 'Zote' : 'All Counters'),
                    ...widget.snapshot.stations.map((s) => _stationFilterChip(s.id, s.name)),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const Divider(height: 1, color: BarClassic.border),
              const SizedBox(height: 8),
              if (filteredProducts.isEmpty && widget.snapshot.recipes.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                  child: Center(
                    child: Column(
                      children: [
                        const Icon(Icons.inventory_2_outlined, size: 28, color: BarClassic.muted),
                        const SizedBox(height: 8),
                        Text(
                          sw ? 'Hakuna bidhaa za baa zilizosajiliwa.' : 'No bar products registered yet.',
                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: BarClassic.ink),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          sw ? 'Pokea bidhaa kupitia GRN kwenye kichupo cha Stoo.' : 'Receive stock via GRN in Stock & Restock tab.',
                          style: const TextStyle(fontSize: 11.5, color: BarClassic.muted),
                        ),
                      ],
                    ),
                  ),
                )
              else
                ...filteredProducts.map((p) => _productMenuRow(p)),
              if (_selectedStationFilterId == null ||
                  widget.snapshot.stations.any((s) => s.id == _selectedStationFilterId && s.stationType == 'Cocktail')) ...[
                if (widget.snapshot.recipes.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  BarClassic.sectionLabel(sw ? 'Cocktails & Recipes' : 'Cocktails & Recipes'),
                  ...widget.snapshot.recipes.map((r) => _recipeMenuRow(r)),
                ],
              ],
            ],
          ),
        ),
      ],
    );

    final orderSlip = _buildOrderSlip(sw);

    if (isWide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 7, child: leftColumn),
          const SizedBox(width: 16),
          Expanded(flex: 4, child: orderSlip),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [leftColumn, const SizedBox(height: 12), orderSlip],
    );
  }

  Widget _stationFilterChip(String? stationId, String label) {
    final active = _selectedStationFilterId == stationId;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: InkWell(
        onTap: () => setState(() => _selectedStationFilterId = stationId),
        borderRadius: BorderRadius.circular(5),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: active ? BarClassic.ink : BarClassic.subtleSurface,
            borderRadius: BorderRadius.circular(5),
            border: Border.all(color: active ? BarClassic.ink : BarClassic.border),
          ),
          child: Text(
            label,
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: active ? Colors.white : BarClassic.ink),
          ),
        ),
      ),
    );
  }

  Widget _productMenuRow(BarCatalogItem p) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9)))),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: BarClassic.ink)),
                const SizedBox(height: 2),
                Text(
                  '${p.stationName} · ${p.counterStockFormatted}',
                  style: const TextStyle(fontSize: 11.5, color: BarClassic.muted),
                ),
              ],
            ),
          ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (p.allowTotSale) ...[
                _quickAddBtn(
                  label: '1 Tot · ${BarClassic.tzs(p.totSellingPriceTzs > 0 ? p.totSellingPriceTzs : p.priceTzs / p.totsPerBottle)}',
                  onTap: () => _addToCart(
                    productId: p.id,
                    saleMode: 'SingleTot',
                    label: '${p.name} (1 Tot)',
                    stationName: p.stationName,
                    unitPrice: p.totSellingPriceTzs > 0 ? p.totSellingPriceTzs : (p.priceTzs / p.totsPerBottle).roundToDouble(),
                  ),
                ),
                _quickAddBtn(
                  label: '2 Tots',
                  onTap: () => _addToCart(
                    productId: p.id,
                    saleMode: 'DoubleTot',
                    label: '${p.name} (Double Tot)',
                    stationName: p.stationName,
                    unitPrice: (p.totSellingPriceTzs > 0 ? p.totSellingPriceTzs : (p.priceTzs / p.totsPerBottle).roundToDouble()) * 2,
                  ),
                ),
              ],
              _quickAddBtn(
                label: '${p.isPortion ? p.unitType : 'BTL'} · ${BarClassic.tzs(p.priceTzs)}',
                primary: !p.allowTotSale,
                onTap: () => _addToCart(
                  productId: p.id,
                  saleMode: p.isPortion ? 'Portion' : 'WholeUnit',
                  label: p.name,
                  stationName: p.stationName,
                  unitPrice: p.priceTzs,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _recipeMenuRow(BarRecipeModel r) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 9),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9)))),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(r.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: BarClassic.ink)),
                Text('Cocktail Bar · ${r.category}', style: const TextStyle(fontSize: 11.5, color: BarClassic.muted)),
              ],
            ),
          ),
          _quickAddBtn(
            label: '+ ${BarClassic.tzs(r.sellingPriceTzs)}',
            primary: true,
            onTap: () => _addToCart(
              recipeId: r.id,
              saleMode: 'CocktailRecipe',
              label: r.name,
              stationName: 'Cocktail Bar',
              unitPrice: r.sellingPriceTzs,
            ),
          ),
        ],
      ),
    );
  }

  Widget _quickAddBtn({required String label, required VoidCallback onTap, bool primary = false}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(5),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: primary ? BarClassic.subtleSurface : Colors.white,
          borderRadius: BorderRadius.circular(5),
          border: Border.all(color: primary ? BarClassic.ink.withValues(alpha: 0.35) : BarClassic.border),
        ),
        child: Text(label, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: BarClassic.ink)),
      ),
    );
  }

  Widget _buildOrderSlip(bool sw) {
    final total = _cart.values.fold<double>(0, (sum, e) => sum + e.lineTotal);
    final uniqueStations = _cart.values.map((e) => e.stationName).toSet().length;

    return BarClassic.card(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BarClassic.sectionLabel(
            sw ? 'Risiti ya Oda · $_selectedTableLabel' : 'Order Slip · $_selectedTableLabel',
            trailing: _cart.isNotEmpty
                ? InkWell(
                    onTap: () => setState(() => _cart.clear()),
                    child: Text(sw ? 'Futa' : 'Clear', style: const TextStyle(fontSize: 11, color: AppColors.dangerRed, fontWeight: FontWeight.w700)),
                  )
                : null,
          ),
          if (_cart.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Text(
                sw ? 'Gusa vinywaji, chakula au shisha upande wa kushoto.' : 'Tap beverages, kitchen, chipsi or shisha items to build an order.',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12.5, color: BarClassic.muted),
              ),
            )
          else ...[
            ..._cart.values.map((e) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(e.label, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: BarClassic.ink)),
                            Text('${e.stationName} · ${BarClassic.tzs(e.unitPriceTzs)}', style: const TextStyle(fontSize: 11, color: BarClassic.muted)),
                          ],
                        ),
                      ),
                      Row(
                        children: [
                          InkWell(
                            onTap: () => setState(() {
                              if (e.quantity > 1) {
                                e.quantity -= 1;
                              } else {
                                _cart.remove(e.key);
                              }
                            }),
                            child: const Icon(Icons.remove_circle_outline, size: 18, color: BarClassic.muted),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: Text('${e.quantity}', style: AppTypography.tabularStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                          ),
                          InkWell(
                            onTap: () => setState(() => e.quantity += 1),
                            child: const Icon(Icons.add_circle_outline, size: 18, color: BarClassic.ink),
                          ),
                        ],
                      ),
                    ],
                  ),
                )),
            const Divider(height: 20, color: BarClassic.border),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  sw ? 'Counters zitakazopokea' : 'Auto-split counters',
                  style: const TextStyle(fontSize: 11.5, color: BarClassic.muted),
                ),
                Text('$uniqueStations', style: AppTypography.tabularStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(sw ? 'JUMLA' : 'TOTAL', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                Text(BarClassic.tzs(total), style: AppTypography.tabularStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              ],
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 42,
              child: ElevatedButton(
                onPressed: _submitting ? null : _submitOrder,
                style: ElevatedButton.styleFrom(
                  backgroundColor: BarClassic.ink,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: AppRadius.radiusSm),
                ),
                child: Text(
                  _submitting
                      ? '...'
                      : (_paymentMode == 'PayFirst'
                          ? (sw ? 'Tuma Oda → Lipia kwa Cashier' : 'Submit Order → Cashier Pay-First')
                          : (sw ? 'Tuma Oda Moja kwa Moja (VIP Tab)' : 'Submit & Route to Counters')),
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ── SUB-VIEW 1: CASHIER DESK (PAY-FIRST UNLOCK & OPEN TABS) ────────────────
  Widget _buildCashierView() {
    final sw = widget.isSwahili;
    final orders = widget.snapshot.activeOrders.where((o) => o.status != 'Voided').toList();

    if (orders.isEmpty) {
      return BarClassic.card(
        padding: const EdgeInsets.all(32),
        child: Center(
          child: Text(
            sw ? 'Hakuna oda zinazosubiri malipo kwa sasa.' : 'No active orders or open tabs right now.',
            style: const TextStyle(fontSize: 13, color: BarClassic.muted),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: orders.map((o) {
        final isPaid = o.paymentStatus == 'Paid';
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: BarClassic.card(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(o.orderNumber, style: AppTypography.tabularStyle(fontSize: 13.5, fontWeight: FontWeight.w800)),
                        const SizedBox(width: 8),
                        BarClassic.tag(o.tableOrTabLabel),
                        const SizedBox(width: 6),
                        BarClassic.tag(
                          o.paymentMode == 'PayFirst' ? 'PAY-FIRST' : 'OPEN TAB',
                          bg: o.paymentMode == 'PayFirst' ? AppColors.warningBg : AppColors.primaryBlueTint,
                          fg: o.paymentMode == 'PayFirst' ? AppColors.warningAmber : AppColors.primaryBlue,
                        ),
                      ],
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        BarClassic.tag(
                          isPaid ? 'PAID' : 'DUE ${BarClassic.tzs(o.balanceDueTzs)}',
                          bg: isPaid ? AppColors.successBg : AppColors.dangerBg,
                          fg: isPaid ? AppColors.successGreen : AppColors.dangerRed,
                        ),
                        if (!isPaid) ...[
                          const SizedBox(width: 8),
                          ElevatedButton(
                            onPressed: () => _confirmPaymentDialog(o),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: BarClassic.ink,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              shape: RoundedRectangleBorder(borderRadius: AppRadius.radiusSm),
                            ),
                            child: Text(sw ? 'Lipa / Fungua' : 'Confirm Payment', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ...o.items.map((item) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${item.quantity}x ${item.itemName}  (${item.stationName})',
                              style: TextStyle(
                                fontSize: 12,
                                color: item.isVoided ? BarClassic.muted : BarClassic.ink,
                                decoration: item.isVoided ? TextDecoration.lineThrough : null,
                              ),
                            ),
                          ),
                          Text(BarClassic.tzs(item.lineTotalTzs), style: AppTypography.tabularStyle(fontSize: 12, color: BarClassic.muted)),
                          if (widget.canVoidItems && !item.isVoided && !isPaid) ...[
                            const SizedBox(width: 8),
                            InkWell(
                              onTap: () => _voidItem(o, item),
                              child: const Icon(Icons.block_rounded, size: 15, color: AppColors.dangerRed),
                            ),
                          ],
                        ],
                      ),
                    )),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  // ── SUB-VIEW 2: COUNTER / STATION BDS QUEUE ────────────────────────────────
  Widget _buildCounterBdsView() {
    final sw = widget.isSwahili;
    final tickets = widget.snapshot.stationTickets.where((t) {
      if (_selectedBdsStationId == null) return true;
      return t.stationId == _selectedBdsStationId;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ...widget.snapshot.stations.map((s) {
                final active = _selectedBdsStationId == s.id;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: InkWell(
                    onTap: () => setState(() => _selectedBdsStationId = s.id),
                    borderRadius: BorderRadius.circular(5),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      decoration: BoxDecoration(
                        color: active ? BarClassic.ink : BarClassic.surface,
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(color: active ? BarClassic.ink : BarClassic.border),
                      ),
                      child: Text(
                        '${s.name}${s.activeTicketCount > 0 ? ' (${s.activeTicketCount})' : ''}',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: active ? Colors.white : BarClassic.ink),
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (tickets.isEmpty)
          BarClassic.card(
            padding: const EdgeInsets.all(32),
            child: Center(
              child: Text(
                sw ? 'Hakuna tiketi kwenye counter hii kwa sasa.' : 'No active tickets for this counter.',
                style: const TextStyle(fontSize: 13, color: BarClassic.muted),
              ),
            ),
          )
        else
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: tickets.map((t) {
              final locked = t.status == 'AwaitingPayment';
              final issued = t.status == 'Issued';
              return SizedBox(
                width: 320,
                child: BarClassic.card(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(t.ticketNumber, style: AppTypography.tabularStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                          BarClassic.tag(
                            locked
                                ? (sw ? 'HAIJALIPIWA (LOCKED)' : 'AWAITING PAYMENT')
                                : issued
                                    ? (sw ? 'IMETOKA' : 'ISSUED')
                                    : (t.paymentStatus == 'Paid' ? 'PAID · READY' : 'VIP TAB · READY'),
                            bg: locked
                                ? AppColors.warningBg
                                : issued
                                    ? BarClassic.subtleSurface
                                    : AppColors.successBg,
                            fg: locked
                                ? AppColors.warningAmber
                                : issued
                                    ? BarClassic.muted
                                    : AppColors.successGreen,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${t.tableOrTabLabel} · ${t.waiterName}',
                        style: const TextStyle(fontSize: 11.5, color: BarClassic.muted),
                      ),
                      const Divider(height: 16, color: BarClassic.border),
                      ...t.items.where((i) => !i.isVoided).map((i) => Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text('${i.quantity}x ${i.itemName}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: BarClassic.ink)),
                          )),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        height: 36,
                        child: ElevatedButton(
                          onPressed: (locked || issued) ? null : () => _issueTicket(t),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: BarClassic.ink,
                            foregroundColor: Colors.white,
                            disabledBackgroundColor: BarClassic.subtleSurface,
                            disabledForegroundColor: BarClassic.muted,
                            elevation: 0,
                            shape: RoundedRectangleBorder(borderRadius: AppRadius.radiusSm),
                          ),
                          child: Text(
                            locked
                                ? (sw ? 'Subiri Cashier Athibitishe' : 'Locked · Pay First')
                                : issued
                                    ? (sw ? 'Imeshatolewa' : 'Issued')
                                    : (sw ? 'Toa Mzigo (Issue)' : 'Issue / Dispense'),
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
      ],
    );
  }
}
