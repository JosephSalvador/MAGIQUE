import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_ui/magique_ui.dart';
import '../bar_ui_kit.dart';
import '../widgets/bar_starter_setup_card.dart';
import '../widgets/bar_visual_floor_map.dart';
import '../widgets/pos_cart_tape.dart';
import '../widgets/pos_cashier_dialog.dart';
import '../widgets/pos_spirit_modal.dart';

/// Unified Spatial Floor (`leVeau`) + 3-Column Live Table Cockpit (`Table №8`).
/// Eliminates jumping across separate Order, Queue, and Cashier tabs for table service.
class BarFloorAndCockpitScreen extends StatefulWidget {
  final BarWorkspaceSnapshot snapshot;
  final String? fallbackBusinessUnitId;
  final bool isSwahili;
  final bool darkMode;
  final bool canManageCatalog;
  final Future<void> Function() onRefresh;
  final void Function(String message, {bool isError}) onNotify;
  final VoidCallback? onOrderSubmitted;

  const BarFloorAndCockpitScreen({
    super.key,
    required this.snapshot,
    this.fallbackBusinessUnitId,
    required this.isSwahili,
    this.darkMode = false,
    this.canManageCatalog = false,
    required this.onRefresh,
    required this.onNotify,
    this.onOrderSubmitted,
  });

  @override
  State<BarFloorAndCockpitScreen> createState() =>
      _BarFloorAndCockpitScreenState();
}

class _BarFloorAndCockpitScreenState extends State<BarFloorAndCockpitScreen> {
  bool _showCockpit = false;
  String? _filterZoneId;
  String? _selectedTableId;
  late String _selectedTableLabel;
  String _paymentMode = 'OpenTab';
  bool _isTakeaway = false;
  bool _submitting = false;

  final Map<String, PosCartLineItem> _cart = {};
  final Map<String, String> _localReservations = {};

  @override
  void initState() {
    super.initState();
    _selectedTableLabel = widget.isSwahili ? 'Kaunta' : 'Bar Counter';
  }

  List<VenueTableModel> get _allTables {
    final list = <VenueTableModel>[];
    for (final z in widget.snapshot.zones) {
      if (_filterZoneId == null || z.id == _filterZoneId) {
        list.addAll(z.tables);
      }
    }
    return list;
  }

  BarOrderModel? get _activeTableOrder {
    final openOrders = widget.snapshot.activeOrders
        .where((o) => o.status != 'Voided' && o.paymentStatus != 'Paid')
        .toList();
    if (_selectedTableId != null && _selectedTableId!.isNotEmpty) {
      final byId =
          openOrders.where((o) => o.venueTableId == _selectedTableId).firstOrNull;
      if (byId != null) return byId;
    }
    return openOrders
        .where((o) =>
            o.tableOrTabLabel.toLowerCase() ==
            _selectedTableLabel.toLowerCase())
        .firstOrNull;
  }

  void _openTableInCockpit(VenueTableModel table, VenueZoneModel? zone) {
    setState(() {
      _selectedTableId = table.id;
      _selectedTableLabel = table.label;
      _paymentMode = zone?.paymentMode ?? 'OpenTab';
      _isTakeaway = false;
      _localReservations.remove(table.id); // Guest seated
      _showCockpit = true;
    });
  }

  void _openBarCounterInCockpit({bool takeaway = false}) {
    setState(() {
      _selectedTableId = null;
      _selectedTableLabel = takeaway
          ? 'Takeaway'
          : (widget.isSwahili ? 'Kaunta' : 'Bar Counter');
      _paymentMode = takeaway ? 'PayFirst' : 'OpenTab';
      _isTakeaway = takeaway;
      _showCockpit = true;
    });
    if (takeaway || _cart.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openAddDishPanel();
      });
    }
  }

  Future<void> _toggleReservation(VenueTableModel table) async {
    final sw = widget.isSwahili;
    if (_localReservations.containsKey(table.id)) {
      setState(() => _localReservations.remove(table.id));
      widget.onNotify(sw
          ? 'Uhifadhi wa ${table.label} umeondolewa.'
          : 'Reservation cleared for ${table.label}.');
      return;
    }
    final timeCtrl = TextEditingController(text: '19:30');
    final guestCtrl = TextEditingController();
    await MagiqueFormPanel.show<void>(
      context: context,
      width: 440,
      builder: (ctx) => MagiqueStepFormScaffold(
        title: sw ? 'Shika Meza · ${table.label}' : 'Reserve Table · ${table.label}',
        subtitle: sw ? 'Weka muda ambao mgeni atafika' : 'Set expected arrival time',
        icon: Icons.event_seat_rounded,
        iconColor: const Color(0xFFEAB308),
        steps: [sw ? 'Uhifadhi' : 'Reservation'],
        currentStep: 0,
        hasDoneStep: false,
        submitLabel: sw ? 'Shika Meza' : 'Reserve',
        onClose: () => Navigator.pop(ctx),
        onSubmit: () {
          final time = timeCtrl.text.trim().isEmpty ? '19:30' : timeCtrl.text.trim();
          final guest = guestCtrl.text.trim();
          setState(() {
            _localReservations[table.id] =
                guest.isEmpty ? '${sw ? "Imeshikwa" : "Reserved"} $time' : '$time · $guest';
          });
          Navigator.pop(ctx);
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: timeCtrl,
              decoration: InputDecoration(
                labelText: sw ? 'Saa ya Kufika *' : 'Arrival Time *',
                hintText: '19:30',
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: guestCtrl,
              decoration: InputDecoration(
                labelText: sw ? 'Jina la Mgeni (Hiari)' : 'Guest Name (Optional)',
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
    );
    timeCtrl.dispose();
    guestCtrl.dispose();
  }

  void _addToCart({
    String? productId,
    String? recipeId,
    required String saleMode,
    required String label,
    required String stationName,
    required double unitPrice,
  }) {
    if (!_canSell(productId, saleMode, 1)) return;
    final key = '${productId ?? recipeId}::$saleMode';
    setState(() {
      if (_cart.containsKey(key)) {
        _cart[key]!.quantity += 1;
      } else {
        _cart[key] = PosCartLineItem(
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

  Map<String, BarCatalogItem> get _productsById => {
        for (final p in widget.snapshot.products) p.id: p,
      };

  double _committedStockUnits(String productId) {
    final product = _productsById[productId];
    if (product == null || product.isPortion) return 0;
    var total = 0.0;
    for (final line in _cart.values) {
      if (line.productId == productId) {
        total += PosStockGuard.unitsForSale(
          product,
          line.saleMode,
          line.quantity,
        );
      }
    }
    return total;
  }

  bool _canSell(String? productId, String saleMode, int quantity) {
    if (productId == null) return true; // Recipes are validated server-side.
    final product = _productsById[productId];
    if (product == null || product.isPortion) return true;
    if (PosStockGuard.canAdd(
      product: product,
      saleMode: saleMode,
      quantity: quantity,
      alreadyCommitted: _committedStockUnits(productId),
    )) {
      return true;
    }
    widget.onNotify(
      widget.isSwahili
          ? 'Stokoo ya kaunta imeisha: ${product.name}'
          : 'Insufficient counter stock: ${product.name}',
      isError: true,
    );
    return false;
  }

  bool _cartExceedsStock() {
    for (final line in _cart.values) {
      final productId = line.productId;
      if (productId == null) continue;
      final product = _productsById[productId];
      if (product == null || product.isPortion) continue;
      if (PosStockGuard.exceedsAvailable(
        product: product,
        saleMode: line.saleMode,
        quantity: line.quantity,
      )) {
        return true;
      }
    }
    return false;
  }

  Future<void> _openAddDishPanel() async {
    final sw = widget.isSwahili;
    String search = '';
    String? selectedCat;
    final categories = widget.snapshot.products
        .map((p) => p.category)
        .where((c) => c.trim().isNotEmpty)
        .toSet()
        .toList();

    await MagiqueFormPanel.show<void>(
      context: context,
      width: 540,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setPanel) {
          final filtered = widget.snapshot.products.where((p) {
            if (p.isOutOfStock) return false;
            if (selectedCat != null && p.category != selectedCat) return false;
            if (search.trim().isNotEmpty &&
                !p.name.toLowerCase().contains(search.trim().toLowerCase())) {
              return false;
            }
            return true;
          }).toList();

          final draftCount =
              _cart.values.fold<int>(0, (acc, e) => acc + e.quantity);

          return MagiqueStepFormScaffold(
            title: sw
                ? 'Ongeza Kwenye $_selectedTableLabel'
                : 'Add to $_selectedTableLabel',
            subtitle: draftCount > 0
                ? (sw
                    ? 'Bidhaa $draftCount zimechaguliwa'
                    : '$draftCount items in draft')
                : (sw ? 'Gusa kinywaji au chakula kuongeza' : 'Tap item to add'),
            icon: Icons.restaurant_menu_rounded,
            steps: [sw ? 'Menyu' : 'Menu'],
            currentStep: 0,
            hasDoneStep: false,
            submitLabel: draftCount > 0
                ? (sw ? 'Tayari ($draftCount)' : 'Done ($draftCount)')
                : (sw ? 'Funga' : 'Close'),
            onClose: () => Navigator.pop(ctx),
            onSubmit: () => Navigator.pop(ctx),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  onChanged: (v) => setPanel(() => search = v),
                  decoration: InputDecoration(
                    hintText:
                        sw ? 'Tafuta kinywaji au chakula...' : 'Search drink or dish...',
                    prefixIcon: const Icon(Icons.search_rounded, size: 18),
                    isDense: true,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          showCheckmark: false,
                          label: Text(sw ? 'Zote' : 'All'),
                          selected: selectedCat == null,
                          selectedColor: AppColors.primaryBlue,
                          labelStyle: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: selectedCat == null
                                ? Colors.white
                                : AppColors.textPrimary,
                          ),
                          onSelected: (_) => setPanel(() => selectedCat = null),
                        ),
                      ),
                      for (final cat in categories)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            showCheckmark: false,
                            label: Text(cat),
                            selected: selectedCat == cat,
                            selectedColor: AppColors.primaryBlue,
                            labelStyle: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: selectedCat == cat
                                  ? Colors.white
                                  : AppColors.textPrimary,
                            ),
                            onSelected: (_) => setPanel(() => selectedCat = cat),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                for (final p in filtered)
                  Builder(builder: (_) {
                    final style = BarClassic.categoryStyle(p.category);
                    final key = '${p.id}::Bottle';
                    final inCart = _cart[key]?.quantity ?? 0;
                    return InkWell(
                      onTap: () {
                        if (p.allowTotSale) {
                          PosSpiritModal.show(
                            ctx,
                            product: p,
                            isSwahili: sw,
                            onSelect: (saleMode, label, unitPrice) {
                              _addToCart(
                                productId: p.id,
                                saleMode: saleMode,
                                label: label,
                                stationName: p.stationName,
                                unitPrice: unitPrice,
                              );
                              setPanel(() {});
                            },
                          );
                        } else {
                          _addToCart(
                            productId: p.id,
                            saleMode: 'Bottle',
                            label: p.name,
                            stationName: p.stationName,
                            unitPrice: p.priceTzs,
                          );
                          setPanel(() {});
                        }
                      },
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: inCart > 0
                              ? AppColors.primaryBlueTint
                              : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: inCart > 0
                                ? AppColors.primaryBlue
                                : AppColors.borderLight,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: style.tint,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child:
                                  Icon(style.icon, color: style.accent, size: 20),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    p.name,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    '${p.category} · ${p.isPortion ? (sw ? "Jikoni" : "Kitchen") : "${p.counterSealedUnits} ${p.unitType}"}',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              BarClassic.tzs(p.priceTzs),
                              style: AppTypography.tabularStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: inCart > 0
                                    ? AppColors.primaryBlue
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: inCart > 0
                                      ? AppColors.primaryBlue
                                      : AppColors.borderLight,
                                ),
                              ),
                              child: Text(
                                inCart > 0 ? '+$inCart' : '+',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: inCart > 0
                                      ? Colors.white
                                      : AppColors.primaryBlue,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _submitDraftToTab() async {
    if (_cart.isEmpty || _submitting) return;
    if (_cartExceedsStock()) {
      widget.onNotify(
        widget.isSwahili
            ? 'Baadhi ya bidhaa zimeisha stokoo. Onda kwenye kikapu.'
            : 'Some items exceed available counter stock. Remove them from the cart.',
        isError: true,
      );
      return;
    }
    setState(() => _submitting = true);
    final itemsPayload = _cart.values
        .map((e) => {
              if (e.productId != null) 'barProductId': e.productId,
              if (e.recipeId != null) 'drinkRecipeId': e.recipeId,
              'saleMode': e.saleMode,
              'quantity': e.quantity,
            })
        .toList();

    final existing = _activeTableOrder;
    final label = _isTakeaway
        ? 'Takeaway · $_selectedTableLabel'
        : _selectedTableLabel;

    final res = await ApiService.createBarOrder(
      businessUnitId:
          widget.snapshot.businessUnitId ?? widget.fallbackBusinessUnitId,
      venueTableId: _isTakeaway ? null : _selectedTableId,
      tableOrTabLabel: label,
      paymentModeOverride: _isTakeaway ? 'PayFirst' : _paymentMode,
      items: itemsPayload,
      activeOrderId: _isTakeaway ? null : existing?.id,
    );

    if (!mounted) return;
    setState(() => _submitting = false);

    if (res['success'] == true) {
      final ordNum = res['data']?['orderNumber'] ?? '';
      setState(() => _cart.clear());
      await widget.onRefresh();
      widget.onNotify(widget.isSwahili
          ? 'Oda imetumwa ($ordNum)'
          : 'Order sent ($ordNum)');
      widget.onOrderSubmitted?.call();
    } else {
      widget.onNotify(
        res['error']?.toString() ??
            (widget.isSwahili ? 'Imeshindwa kutuma oda' : 'Order failed'),
        isError: true,
      );
    }
  }

  bool _isOrderItemReady(BarOrderModel order, BarOrderLineModel line) {
    final matchingTickets = order.tickets.isNotEmpty
        ? order.tickets
        : widget.snapshot.stationTickets
            .where((t) => t.orderId == order.id)
            .toList();
    if (matchingTickets.isEmpty) return false;
    for (final t in matchingTickets) {
      final hasItem = t.items.any(
          (ti) => ti.itemName.toLowerCase() == line.itemName.toLowerCase());
      if (hasItem || t.items.isEmpty) {
        final st = t.status.toLowerCase();
        if (st == 'dispensed' || st == 'served' || st == 'ready' || st == 'completed') {
          return true;
        }
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;
    final buId =
        widget.snapshot.businessUnitId ?? widget.fallbackBusinessUnitId;

    // Empty starter setup when venue has zero products and zero stations
    if (widget.snapshot.products.isEmpty && widget.snapshot.stations.isEmpty) {
      if (widget.canManageCatalog) {
        return BarStarterSetupCard(
          businessUnitId: buId,
          isSwahili: sw,
          onRefresh: widget.onRefresh,
          onNotify: widget.onNotify,
        );
      }
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.local_bar_outlined, size: 42, color: Colors.grey),
              const SizedBox(height: 12),
              Text(
                sw ? 'Menyu ya Bar haijawekwa bado' : 'Bar menu is not set up yet',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                sw
                    ? 'Wasiliana na Meneja wa Bar kuongeza bidhaa na kaunta za eneo hili.'
                    : 'Ask your Bar Manager to add products and counters for this venue.',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: Colors.grey),
              ),
            ],
          ),
        ),
      );
    }

    if (!_showCockpit) {
      return BarVisualFloorMap(
        snapshot: widget.snapshot,
        isSwahili: sw,
        darkMode: widget.darkMode,
        localReservations: _localReservations,
        onSelectTable: _openTableInCockpit,
        onSelectBarCounter: () => _openBarCounterInCockpit(takeaway: false),
        onNewQuickOrder: () => _openBarCounterInCockpit(takeaway: false),
        onToggleReserve: _toggleReservation,
      );
    }

    return _buildThreeColumnCockpit(context, sw, buId);
  }

  Widget _buildThreeColumnCockpit(
      BuildContext context, bool sw, String? buId) {
    final cardBg = widget.darkMode ? const Color(0xFF1E293B) : Colors.white;
    final canvasBg =
        widget.darkMode ? const Color(0xFF0F172A) : const Color(0xFFF5F7FB);
    final borderCol =
        widget.darkMode ? const Color(0xFF334155) : const Color(0xFFE5EAF2);
    final textPrimary =
        widget.darkMode ? Colors.white : const Color(0xFF0F172A);
    final textMuted =
        widget.darkMode ? Colors.white60 : const Color(0xFF94A3B8);

    final activeOrder = _activeTableOrder;
    final sentLines = activeOrder?.items ?? const <BarOrderLineModel>[];
    final draftTotal =
        _cart.values.fold<double>(0.0, (acc, e) => acc + e.lineTotal);
    final combinedTotal = (activeOrder?.balanceDueTzs ?? 0) + draftTotal;

    int readyCount = 0;
    if (activeOrder != null) {
      for (final line in sentLines) {
        if (_isOrderItemReady(activeOrder, line)) readyCount++;
      }
    }
    final totalSent = sentLines.length;
    final readyRatio = totalSent == 0 ? 0.0 : readyCount / totalSent;

    // Collect Prepared Dishes & Drinks across all tables for Column 3
    final preparedItems = <({String itemName, int qty, String tableLabel})>[];
    for (final t in widget.snapshot.stationTickets) {
      final st = t.status.toLowerCase();
      if (st == 'dispensed' || st == 'served' || st == 'ready') {
        if (t.items.isEmpty) {
          preparedItems.add((
            itemName: t.stationName,
            qty: 1,
            tableLabel: t.tableOrTabLabel,
          ));
        } else {
          for (final ti in t.items) {
            preparedItems.add((
              itemName: ti.itemName,
              qty: ti.quantity,
              tableLabel: t.tableOrTabLabel,
            ));
          }
        }
      }
    }

    // COLUMN 1: TABLE LIST (Image 1 Left Column)
    final col1TableList = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderCol),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              InkWell(
                onTap: () => setState(() => _showCockpit = false),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.arrow_back_rounded,
                          size: 16, color: AppColors.primaryBlue),
                      const SizedBox(width: 4),
                      Text(
                        sw ? 'Ramani' : 'Floor Map',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primaryBlue,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              Text(
                sw ? 'MEZA' : 'TABLE LIST',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                  color: textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String?>(
            initialValue: _filterZoneId,
            isExpanded: true,
            decoration: InputDecoration(
              isDense: true,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            ),
            items: [
              DropdownMenuItem<String?>(
                value: null,
                child: Text(sw ? 'Meza Zote' : 'All tables',
                    style: const TextStyle(fontSize: 12.5)),
              ),
              for (final z in widget.snapshot.zones)
                DropdownMenuItem<String?>(
                  value: z.id,
                  child: Text(z.name, style: const TextStyle(fontSize: 12.5)),
                ),
            ],
            onChanged: (v) => setState(() => _filterZoneId = v),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (ctx, box) {
              final tileW = ((box.maxWidth - 10) / 2).clamp(64.0, 140.0);
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final t in _allTables)
                    _CockpitTableTile(
                      width: tileW,
                      label: t.label,
                      isSelected: _selectedTableId == t.id,
                      isOccupied: t.hasOpenTab || t.floorStatus == 'Occupied',
                      needsAttention:
                          t.waiterCallRequested || t.billRequested,
                      minutesText: t.seatedAtUtc != null
                          ? '${DateTime.now().toUtc().difference(t.seatedAtUtc!.toUtc()).inMinutes.clamp(1, 999)} dk'
                          : (t.hasOpenTab ? (sw ? 'Hai' : 'Active') : null),
                      darkMode: widget.darkMode,
                      onTap: () {
                        final zone = widget.snapshot.zones
                            .where((z) => z.id == t.venueZoneId)
                            .firstOrNull;
                        _openTableInCockpit(t, zone);
                      },
                    ),
                  _CockpitTableTile(
                    width: tileW,
                    label: sw ? 'KAUNTA' : 'BAR',
                    isSelected: _selectedTableId == null && !_isTakeaway,
                    isOccupied: false,
                    needsAttention: false,
                    minutesText: sw ? 'Walk-In' : 'Counter',
                    darkMode: widget.darkMode,
                    onTap: () => _openBarCounterInCockpit(takeaway: false),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );

    // COLUMN 2: LIVE TABLE CHECK (Image 1 Center Column)
    final col2LiveCheck = Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderCol),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _selectedTableLabel,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: textPrimary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  InkWell(
                    onTap: () => setState(() {
                      _isTakeaway = !_isTakeaway;
                      _paymentMode = _isTakeaway ? 'PayFirst' : 'OpenTab';
                    }),
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: _isTakeaway
                            ? AppColors.warningBg
                            : AppColors.subtleSurface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: _isTakeaway
                              ? AppColors.warningAmber
                              : borderCol,
                        ),
                      ),
                      child: Text(
                        _isTakeaway
                            ? '🛍️ Takeaway'
                            : (sw ? '🪑 Hapa' : '🪑 Dine-In'),
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: _isTakeaway
                              ? AppColors.warningAmber
                              : textPrimary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              ElevatedButton.icon(
                onPressed: _openAddDishPanel,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryBlue,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.add_rounded, size: 17),
                label: Text(
                  sw ? 'ONGEZA' : 'ADD ITEM',
                  style: const TextStyle(
                      fontSize: 12.5, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 14,
            runSpacing: 4,
            children: [
              Text(
                activeOrder != null
                    ? (sw ? 'Inatumika (Fungua Bili)' : 'Occupied (Open Tab)')
                    : (sw ? 'Bili Mpya' : 'New Check'),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: activeOrder != null
                      ? AppColors.primaryBlue
                      : textMuted,
                ),
              ),
              if (activeOrder != null) ...[
                Text(
                  '${sw ? "Oda" : "Order"}: ${activeOrder.orderNumber}',
                  style: TextStyle(fontSize: 12.5, color: textMuted),
                ),
                Text(
                  '${sw ? "Mhudumu" : "Staff"}: ${activeOrder.waiterName}',
                  style: TextStyle(fontSize: 12.5, color: textMuted),
                ),
              ],
            ],
          ),
          const Divider(height: 24),

          if (sentLines.isEmpty && _cart.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 42),
              child: Column(
                children: [
                  Icon(Icons.local_bar_outlined, size: 38, color: textMuted),
                  const SizedBox(height: 10),
                  Text(
                    sw
                        ? 'Meza iko wazi. Bonyeza "+ ONGEZA" kuanzisha oda.'
                        : 'Table is vacant. Tap "+ ADD ITEM" to start an order.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: textMuted,
                    ),
                  ),
                ],
              ),
            ),

          // Sent Items on the Live Table Check (with Ready / Preparing status)
          for (final line in sentLines)
            Builder(builder: (_) {
              final ready = _isOrderItemReady(activeOrder!, line);
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: widget.darkMode
                      ? const Color(0xFF0F172A)
                      : const Color(0xFFF9FBFF),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: borderCol),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AppColors.primaryBlueTint,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.local_drink_rounded,
                          size: 18, color: AppColors.primaryBlue),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            line.itemName,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: textPrimary,
                            ),
                          ),
                          Text(
                            'x${line.quantity}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          ready
                              ? Icons.check_circle_rounded
                              : Icons.schedule_rounded,
                          size: 16,
                          color: ready
                              ? AppColors.successGreen
                              : AppColors.warningAmber,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          ready
                              ? (sw ? 'Tayari' : 'Ready')
                              : (sw ? 'Inaandaliwa' : 'Preparing'),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: ready
                                ? AppColors.successGreen
                                : AppColors.warningAmber,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 14),
                    Text(
                      BarClassic.tzs(line.lineTotalTzs),
                      style: AppTypography.tabularStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: textPrimary,
                      ),
                    ),
                  ],
                ),
              );
            }),

          // New Unsent Draft Cart Items
          if (_cart.isNotEmpty) ...[
            if (sentLines.isNotEmpty) const SizedBox(height: 8),
            Text(
              sw ? 'RAUNDI MPYA (HAIJATUMWA BADO)' : 'NEW ROUND (UNSENT)',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: AppColors.primaryBlue,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 8),
            for (final entry in _cart.values)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.primaryBlueTint.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                      color: AppColors.primaryBlue.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        entry.label,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: textPrimary,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () {
                        setState(() {
                          if (entry.quantity > 1) {
                            entry.quantity -= 1;
                          } else {
                            _cart.remove(entry.key);
                          }
                        });
                      },
                      icon: const Icon(Icons.remove_circle_outline_rounded,
                          size: 19),
                    ),
                    Text(
                      '${entry.quantity}',
                      style: AppTypography.tabularStyle(
                          fontSize: 14, fontWeight: FontWeight.w800),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () {
                        if (!_canSell(entry.productId, entry.saleMode, 1)) return;
                        setState(() => entry.quantity += 1);
                      },
                      icon: const Icon(Icons.add_circle_outline_rounded,
                          size: 19, color: AppColors.primaryBlue),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      BarClassic.tzs(entry.lineTotal),
                      style: AppTypography.tabularStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 56,
                    child: FilledButton.icon(
                      onPressed: _submitting ? null : _submitDraftToTab,
                      icon: const Icon(Icons.send_rounded),
                      label: Text(sw ? 'Tuma oda' : 'Send order'),
                    ),
                  ),
                ),
              ],
            ),
          ],

          const Divider(height: 28),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text(
                sw ? 'JUMLA:' : 'TOTAL:',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                  color: textMuted,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                BarClassic.tzs(combinedTotal),
                style: AppTypography.tabularStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: textPrimary,
                ),
              ),
            ],
          ),
        ],
      ),
    );

    // COLUMN 3: CLOSE ORDER + PREPARED DISHES FEED (Image 1 Right Column)
    final col3RightFeed = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderCol),
          ),
          child: Column(
            children: [
              Text(
                sw ? 'HALI YA ODA YA MEZA' : 'ORDER READINESS',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.7,
                  color: textMuted,
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: 112,
                height: 112,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 108,
                      height: 108,
                      child: CircularProgressIndicator(
                        value: totalSent == 0 ? 1.0 : readyRatio,
                        strokeWidth: 6,
                        backgroundColor: borderCol,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          totalSent == 0
                              ? borderCol
                              : (readyCount == totalSent
                                  ? AppColors.successGreen
                                  : AppColors.primaryBlue),
                        ),
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          totalSent == 0 ? '—' : '$readyCount / $totalSent',
                          style: AppTypography.tabularStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            color: textPrimary,
                          ),
                        ),
                        Text(
                          sw ? 'Tayari' : 'Ready',
                          style: TextStyle(fontSize: 11.5, color: textMuted),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 44,
                child: OutlinedButton(
                  onPressed: activeOrder == null
                      ? null
                      : () => PosCashierPaymentDialog.show(
                            context: context,
                            order: activeOrder,
                            businessUnitId: buId,
                            isSwahili: sw,
                            onSuccess: () {
                              widget.onRefresh();
                            },
                            onNotify: widget.onNotify,
                          ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primaryBlue,
                    side: const BorderSide(
                        color: AppColors.primaryBlue, width: 1.4),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  child: Text(
                    sw ? 'FUNGA / LIPA BILI' : 'CLOSE ORDER',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderCol),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                sw ? 'ZILIZO TAYARI KUCHUKULIWA' : 'PREPARED DISHES & DRINKS',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.7,
                  color: textMuted,
                ),
              ),
              const SizedBox(height: 12),
              if (preparedItems.isEmpty)
                Text(
                  sw
                      ? 'Hakuna vinywaji/vyakula vinavyosubiri kuchukuliwa.'
                      : 'No prepared items waiting for pickup.',
                  style: TextStyle(fontSize: 12, color: textMuted),
                )
              else
                for (final item in preparedItems.take(8))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.itemName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'x${item.qty}',
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: textMuted),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          item.tableLabel,
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: textPrimary),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          width: 7,
                          height: 7,
                          decoration: const BoxDecoration(
                            color: AppColors.successGreen,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
      ],
    );

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: canvasBg,
        borderRadius: BorderRadius.circular(18),
      ),
      child: LayoutBuilder(
        builder: (ctx, box) {
          if (box.maxWidth >= 980) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 225, child: col1TableList),
                const SizedBox(width: 16),
                Expanded(child: col2LiveCheck),
                const SizedBox(width: 16),
                SizedBox(width: 270, child: col3RightFeed),
              ],
            );
          }
          if (box.maxWidth >= 680) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(width: 205, child: col1TableList),
                    const SizedBox(width: 14),
                    Expanded(child: col2LiveCheck),
                  ],
                ),
                const SizedBox(height: 14),
                col3RightFeed,
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              col2LiveCheck,
              const SizedBox(height: 12),
              col3RightFeed,
              const SizedBox(height: 12),
              col1TableList,
            ],
          );
        },
      ),
    );
  }
}

class _CockpitTableTile extends StatelessWidget {
  final double width;
  final String label;
  final bool isSelected;
  final bool isOccupied;
  final bool needsAttention;
  final String? minutesText;
  final bool darkMode;
  final VoidCallback onTap;

  const _CockpitTableTile({
    required this.width,
    required this.label,
    required this.isSelected,
    required this.isOccupied,
    required this.needsAttention,
    this.minutesText,
    required this.darkMode,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final Color bg = isSelected
        ? AppColors.primaryBlue
        : (darkMode ? const Color(0xFF0F172A) : Colors.white);
    final Color fg = isSelected
        ? Colors.white
        : (needsAttention
            ? const Color(0xFFEF4444)
            : (darkMode ? Colors.white : const Color(0xFF1E293B)));
    final Color borderColor = isSelected
        ? AppColors.primaryBlue
        : (needsAttention
            ? const Color(0xFFEF4444)
            : (isOccupied
                ? const Color(0xFF93C5FD)
                : const Color(0xFFCBD5E1)));

    final tileBody = Container(
      width: width,
      height: 68,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: (!isOccupied && !isSelected && !needsAttention)
            ? null
            : Border.all(color: borderColor, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.tabularStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: fg,
            ),
          ),
          if (minutesText != null)
            Text(
              minutesText!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: isSelected
                    ? Colors.white70
                    : (needsAttention
                        ? const Color(0xFFEF4444)
                        : const Color(0xFF94A3B8)),
              ),
            ),
        ],
      ),
    );

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: (!isOccupied && !isSelected && !needsAttention)
          ? CustomPaint(
              painter: _DashedRRectPainter(
                color: const Color(0xFFCBD5E1),
                radius: 12,
              ),
              child: tileBody,
            )
          : tileBody,
    );
  }
}

class _DashedRRectPainter extends CustomPainter {
  final Color color;
  final double radius;

  const _DashedRRectPainter({required this.color, required this.radius});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);
    for (final metric in path.computeMetrics()) {
      double dist = 0;
      while (dist < metric.length) {
        final next = math.min(dist + 5, metric.length);
        canvas.drawPath(metric.extractPath(dist, next), paint);
        dist += 9;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRRectPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}
