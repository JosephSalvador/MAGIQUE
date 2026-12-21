import 'package:flutter/material.dart';

import 'package:magique_core/core/services/bar_offline_till.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_ui/magique_ui.dart';
import '../bar_ui_kit.dart';
import '../widgets/bar_visual_floor_map.dart';
import '../widgets/pos_cart_tape.dart';
import '../widgets/pos_cashier_dialog.dart';
import '../widgets/pos_product_tile.dart';
import '../widgets/pos_vertical_scroll.dart';
import '../widgets/pos_sent_ticket_print.dart';
import '../widgets/pos_spirit_modal.dart';
import '../widgets/table_bill_dialog.dart';

String _categoryLabel(String category, bool sw) {
  const names = {
    'APPERITIFS': ('Aperitifs', 'Aperitifs'),
    'BEERS IMPORTED': ('Bia za Nje', 'Imported Beer'),
    'BEERS LOCAL': ('Bia za Ndani', 'Local Beer'),
    'BRANDY & COGNACS': ('Brandy na Cognac', 'Brandy & Cognac'),
    'CIGARRETES': ('Sigara', 'Cigarettes'),
    'COFFEE': ('Kahawa', 'Coffee'),
    'COGNAC ZONE': ('Cognac', 'Cognac'),
    'JUICE ZONE': ('Juisi', 'Juice'),
    'POOL TABLE': ('Pool', 'Pool'),
    'SOFT DRINKS': ('Soda', 'Soft Drinks'),
    'SPECIALS': ('Maalum', 'Specials'),
    'TEQUILA ZONE': ('Tequila', 'Tequila'),
    'VODKA FIELD': ('Vodka Maalum', 'Special Vodka'),
    'WINES': ('Mvinyo', 'Wine'),
    'WINES - CHAMPAGNE': ('Champagne', 'Champagne'),
  };
  final label = names[category.trim().toUpperCase()];
  return label == null ? category : (sw ? label.$1 : label.$2);
}

/// Unified Spatial Floor (`leVeau`) + 3-Column Live Table Cockpit (`Table №8`).
/// Eliminates jumping across separate Order, Queue, and Cashier tabs for table service.
class BarFloorAndCockpitScreen extends StatefulWidget {
  final BarWorkspaceSnapshot snapshot;
  final String? fallbackBusinessUnitId;
  final bool isSwahili;
  final bool darkMode;
  final bool canManageCatalog;
  final bool canPlaceOrder;
  final bool canCloseOrder;
  final String? currentUserName;
  final bool showBarCounter;
  final bool bartenderCounterOnly;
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
    this.canPlaceOrder = false,
    this.canCloseOrder = true,
    this.currentUserName,
    this.showBarCounter = true,
    this.bartenderCounterOnly = false,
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
  bool _showCatalogScreen = false;
  String? _selectedTableId;
  late String _selectedTableLabel;
  String _paymentMode = 'OpenTab';
  bool _isTakeaway = false;
  bool _submitting = false;
  String _catalogSearch = '';
  String? _catalogCategory;

  static final _drafts = <String, Map<String, PosCartLineItem>>{};
  Map<String, PosCartLineItem> _cart = {};
  late final String? _owner;
  void _switchDraft() {
    if (_owner == null) return;
    final key =
        '$_owner/${widget.snapshot.businessUnitId ?? widget.fallbackBusinessUnitId}/${_selectedTableId ?? (_isTakeaway ? "takeaway" : "counter")}';
    _drafts.removeWhere((_, v) => v.isEmpty);
    _cart = _drafts.putIfAbsent(key, () => {});
  }

  final Map<String, String> _localReservations = {};

  @override
  void initState() {
    super.initState();
    _owner = ApiService.currentUserId;
    _selectedTableLabel = widget.isSwahili ? 'Kaunta' : 'Bar Counter';
  }

  @override
  void dispose() {
    BarOfflineTill.instance.floorBusy = false;
    BarOfflineTill.instance.floorEditingTableId = null;
    super.dispose();
  }

  String? _selectedOrderId;
  bool _newTableOrder = false;
  BarOrderModel? get _activeTableOrder {
    if (_newTableOrder) return null;
    if (_selectedTableId == null) return null;
    final openOrders = widget.snapshot.activeOrders
        .where((o) => o.status != 'Voided' && o.paymentStatus != 'Paid')
        .toList();
    final matching =
        openOrders.where((o) => o.venueTableId == _selectedTableId);
    return _selectedOrderId == null
        ? matching.firstOrNull
        : matching.where((o) => o.id == _selectedOrderId).firstOrNull;
  }

  bool _claimingTable = false;
  int _claimGeneration = 0;

  Future<void> _openTableInCockpit(
      VenueTableModel table, VenueZoneModel? zone) async {
    if (_claimingTable) return;
    final sw = widget.isSwahili;
    final generation = ++_claimGeneration;

    setState(() {
      BarOfflineTill.instance.floorBusy = true;
      BarOfflineTill.instance.floorEditingTableId = table.id;
      _selectedTableId = table.id;
      _selectedOrderId = table.activeOrderId;
      _newTableOrder = false;
      _selectedTableLabel = table.label;
      _paymentMode = zone?.paymentMode ?? 'OpenTab';
      _isTakeaway = false;
      _switchDraft();
      _localReservations.remove(table.id); // Guest seated
      _showCockpit = true;
      _showCatalogScreen = widget.canPlaceOrder;
    });
    if (widget.canPlaceOrder &&
        (ApiService.hasActiveSession || ApiService.usingLocalBarWorkspace)) {
      setState(() => _claimingTable = true);
      final claim = await ApiService.claimBarTable(table.id);
      if (!mounted) return;
      if (generation != _claimGeneration || !_showCockpit || _selectedTableId != table.id) {
        if (claim['success'] == true && (!_showCockpit || _selectedTableId != table.id))
          await ApiService.releaseBarTableClaim(table.id);
        return;
      }
      setState(() => _claimingTable = false);
      if (claim['success'] != true) {
        setState(() {
          _showCockpit = false;
          _showCatalogScreen = false;
        });
        BarOfflineTill.instance.floorBusy = false;
        BarOfflineTill.instance.floorEditingTableId = null;
        widget.onNotify(
          claim['error']?.toString() ??
              (sw
                  ? 'Meza ${table.label} inahudumiwa na mhudumu mwingine.'
                  : 'Table ${table.label} is currently held by another waiter.'),
          isError: true,
        );
        widget.onRefresh();
        return;
      }
    }
  }

  Future<void> _backToFloorMap() async {
    ++_claimGeneration;
    BarOfflineTill.instance.floorBusy = false;
    BarOfflineTill.instance.floorEditingTableId = null;
    final tableId = _selectedTableId;
    final hadNoOrder = _activeTableOrder == null && _cart.isEmpty;
    setState(() {
      _claimingTable = false;
      _showCockpit = false;
      _showCatalogScreen = false;
    });
    if (tableId != null && hadNoOrder && ApiService.hasActiveSession) {
      await ApiService.releaseBarTableClaim(tableId);
    }
  }

  void _openBarCounterInCockpit({bool takeaway = false}) {
    setState(() {
      _selectedTableId = null;
      _selectedTableLabel =
          takeaway ? 'Takeaway' : (widget.isSwahili ? 'Kaunta' : 'Bar Counter');
      _paymentMode = takeaway ? 'PayFirst' : 'OpenTab';
      _isTakeaway = takeaway;
      _switchDraft();
      _showCockpit = true;
      _showCatalogScreen = widget.canPlaceOrder;
    });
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
        title: sw
            ? 'Shika Meza · ${table.label}'
            : 'Reserve Table · ${table.label}',
        subtitle:
            sw ? 'Weka muda ambao mgeni atafika' : 'Set expected arrival time',
        icon: Icons.event_seat_rounded,
        iconColor: const Color(0xFFEAB308),
        steps: [sw ? 'Uhifadhi' : 'Reservation'],
        currentStep: 0,
        hasDoneStep: false,
        submitLabel: sw ? 'Shika Meza' : 'Reserve',
        onClose: () => Navigator.pop(ctx),
        onSubmit: () {
          final time =
              timeCtrl.text.trim().isEmpty ? '19:30' : timeCtrl.text.trim();
          final guest = guestCtrl.text.trim();
          setState(() {
            _localReservations[table.id] = guest.isEmpty
                ? '${sw ? "Imeshikwa" : "Reserved"} $time'
                : '$time · $guest';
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
                labelText:
                    sw ? 'Jina la Mgeni (Hiari)' : 'Guest Name (Optional)',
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

  Future<void> _openAddDishPanel() async {
    if (!mounted) return;
    setState(() {
      _catalogSearch = '';
      _catalogCategory = null;
      _showCatalogScreen = true;
    });
  }

  void _addCatalogProduct(BarCatalogItem product, bool sw) {
    final overrideOn = widget.snapshot.stockOverrideActive;
    if (!overrideOn && !product.isPortion && product.counterSealedUnits <= 0 &&
        !(product.allowTotSale && product.totsPerBottle > 0)) {
      widget.onNotify(
        sw ? '${product.name}: Hakuna stock ya kutosha' : '${product.name}: Out of stock',
        isError: true,
      );
      return;
    }
    if (product.allowTotSale) {
      PosSpiritModal.show(
        context,
        product: product,
        isSwahili: sw,
        onSelect: (mode, label, price) => _addToCart(
          productId: product.id,
          saleMode: mode,
          label: label,
          stationName: product.stationName,
          unitPrice: price,
        ),
      );
      return;
    }
    _addToCart(
      productId: product.id,
      saleMode: 'WholeUnit',
      label: product.name,
      stationName: product.stationName,
      unitPrice: product.priceTzs,
    );
  }

  Widget _buildOrderEntryScreen(BuildContext context, bool sw) {
    final palette = BarPosPalette.of(widget.darkMode);
    final categories = widget.snapshot.products
        .map((p) => p.category.trim())
        .where((c) => c.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    final query = _catalogSearch.trim().toLowerCase();
    final overrideOn = widget.snapshot.stockOverrideActive;
    final products = widget.snapshot.products.where((p) {
      if (!overrideOn && !p.isPortion && p.counterSealedUnits <= 0 &&
          !(p.allowTotSale && p.totsPerBottle > 0)) {
        final inCart = _cart.values.any((item) => item.productId == p.id && item.quantity > 0);
        if (!inCart) return false;
      }
      if (_catalogCategory != null && p.category != _catalogCategory) {
        return false;
      }
      if (query.isNotEmpty &&
          !p.name.toLowerCase().contains(query) &&
          !p.code.toLowerCase().contains(query)) {
        return false;
      }
      return true;
    }).toList()
      ..sort((a, b) {
        if (a.isPopularQuickPick != b.isPopularQuickPick) {
          return a.isPopularQuickPick ? -1 : 1;
        }
        final score = b.salesScore.compareTo(a.salesScore);
        return score != 0 ? score : a.name.compareTo(b.name);
      });
    final order = _activeTableOrder;
    final count = _cart.values.fold<int>(0, (sum, item) => sum + item.quantity);
    final total =
        _cart.values.fold<double>(0, (sum, item) => sum + item.lineTotal);

    final cartTape = PosCartTape(
      tableLabel: _selectedTableLabel,
      paymentMode: _paymentMode,
      activeTabOrderNumber:
          order == null ? null : shortOrder(order.orderNumber),
      cart: _cart,
      isSwahili: sw,
      submitting: _submitting || _claimingTable,
      darkMode: widget.darkMode,
      onUpdateQty: (key, delta) {
        setState(() {
          final line = _cart[key];
          if (line == null) return;
          if (delta > 0) {
            line.quantity++;
          } else if (line.quantity > 1) {
            line.quantity--;
          } else {
            _cart.remove(key);
          }
        });
      },
      onClear: () => setState(() => _cart.clear()),
      onRemoveItem: (key) => setState(() => _cart.remove(key)),
      onPayAndPour: ([cash]) => _submitDraftToTab(),
      onSendToTab: _submitDraftToTab,
      isTakeaway: _isTakeaway,
    );

    final catalogHeader = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          autofocus: false,
          onChanged: (value) => setState(() => _catalogSearch = value),
          decoration: InputDecoration(
            hintText:
                sw ? 'Tafuta kinywaji au chakula' : 'Search drinks or food',
            prefixIcon: const Icon(Icons.search_rounded),
            isDense: true,
            filled: true,
            fillColor: palette.surface,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final category in <String?>[null, ...categories])
              Padding(
                padding: const EdgeInsets.only(right: 7),
                child: ChoiceChip(
                  showCheckmark: false,
                  label: Text(category == null
                      ? (sw ? 'Zote' : 'All')
                      : _categoryLabel(category, sw)),
                  labelStyle: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w600),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  selected: _catalogCategory == category,
                  onSelected: (_) =>
                      setState(() => _catalogCategory = category),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 8),
      ],
    );

    Widget productGrid(bool bounded) => products.isEmpty
        ? Padding(
            padding: const EdgeInsets.all(28),
            child: Center(
              child: Text(
                sw
                    ? 'Hakuna bidhaa zinazopatikana.'
                    : 'No available products found.',
                style: TextStyle(color: palette.muted),
              ),
            ),
          )
        : LayoutBuilder(builder: (context, constraints) {
            final columns = constraints.maxWidth >= 900
                ? 5
                : constraints.maxWidth >= 640
                    ? 4
                    : constraints.maxWidth >= 450
                        ? 3
                        : 2;
            return GridView.builder(
              key: const ValueKey('pos-product-grid'),
              shrinkWrap: !bounded,
              physics: bounded
                  ? const AlwaysScrollableScrollPhysics()
                  : const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                crossAxisSpacing: 9,
                mainAxisSpacing: 9,
                childAspectRatio: 1.05,
              ),
              itemCount: products.length,
              itemBuilder: (context, index) {
                final product = products[index];
                final quantity = _cart.values
                    .where((item) => item.productId == product.id)
                    .fold<int>(0, (sum, item) => sum + item.quantity);
                return PosProductTile(
                  product: product,
                  emergencyEnabled: widget.snapshot.stockOverrideActive,
                  largeArtwork: false,
                  inCartQuantity: quantity,
                  isSwahili: sw,
                  darkMode: widget.darkMode,
                  onTap: () => _addCatalogProduct(product, sw),
                );
              },
            );
          });

    final cart = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (order != null)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.primaryBlueTint,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                  color: AppColors.primaryBlue.withValues(alpha: 0.25)),
            ),
            child: Row(children: [
              const Icon(Icons.receipt_long_outlined,
                  color: AppColors.primaryBlue),
              const SizedBox(width: 9),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(sw ? 'Bili ya sasa' : 'Current bill',
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w700)),
                    Text(
                        '${order.items.length} ${sw ? 'bidhaa' : 'items'} · ${BarClassic.tzs(order.balanceDueTzs)}',
                        style: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w800)),
                  ])),
            ]),
          ),
        if (order != null && order.items.any((line) => !line.isVoided))
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: palette.border),
            ),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(sw ? 'Vilivyoagizwa tayari' : 'Already ordered',
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  for (final line
                      in order.items.where((item) => !item.isVoided).take(4))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(children: [
                        Expanded(
                            child: Text('${line.quantity} × ${line.itemName}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11.5))),
                        Text(BarClassic.tzs(line.lineTotalTzs),
                            style: const TextStyle(
                                fontSize: 11.5, fontWeight: FontWeight.w700)),
                      ]),
                    ),
                  if (order.items.where((item) => !item.isVoided).length > 4)
                    Text(sw ? 'Na bidhaa nyingine...' : 'And more items...',
                        style: TextStyle(fontSize: 11, color: palette.muted)),
                ]),
          ),
        cartTape,
      ],
    );

    return LayoutBuilder(builder: (context, constraints) {
      final wide = constraints.maxWidth >= 900;
      final catalog =
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        catalogHeader,
        if (constraints.hasBoundedHeight)
          Expanded(child: productGrid(true))
        else
          productGrid(false),
      ]);
      final content = wide
          ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(flex: 7, child: catalog),
              const SizedBox(width: 14),
              SizedBox(width: 350, child: PosVerticalScroll(child: cart)),
            ])
          : catalog;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          IconButton(
            tooltip: sw ? 'Rudi kwenye meza' : 'Back to tables',
            onPressed: _backToFloorMap,
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(_selectedTableLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.w900)),
                Text(
                    order != null
                        ? (sw
                            ? 'Ongeza bidhaa kwenye bili iliyopo'
                            : 'Add items to the existing bill')
                        : (sw
                            ? 'Chagua bidhaa kuongeza kwenye oda'
                            : 'Choose products for this order'),
                    style: TextStyle(fontSize: 12, color: palette.muted)),
              ])),
          if (order != null && widget.snapshot.businessUnitId != null)
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
              icon: const Icon(Icons.receipt_long, size: 22),
              label: Text(sw ? 'Chapisha bili' : 'Print bill'),
              onPressed: () => TableBillDialog.show(context,
                  order: order,
                  venue: widget.snapshot.businessUnitId!,
                  sw: sw,
                  refresh: widget.onRefresh),
            ),
          if (order != null && _selectedTableId != null)
            IconButton(
                tooltip: sw ? 'Oda mpya' : 'New order',
                icon: const Icon(Icons.add_circle_outline),
                onPressed: () => setState(() {
                      _newTableOrder = true;
                      _selectedOrderId = null;
                      _cart.clear();
                    })),
          if (_selectedTableId == null)
            PopupMenuButton<bool>(
              tooltip: _isTakeaway ? 'Takeaway' : (sw ? 'Mezani' : 'Dine in'),
              onSelected: (takeaway) => setState(() {
                _isTakeaway = takeaway;
                _paymentMode = takeaway ? 'PayFirst' : 'OpenTab';
              }),
              itemBuilder: (_) => [
                PopupMenuItem(
                    value: false, child: Text(sw ? 'Mezani' : 'Dine in')),
                PopupMenuItem(
                    value: true, child: Text(sw ? 'Kuchukua' : 'Takeaway')),
              ],
              icon: Icon(_isTakeaway
                  ? Icons.takeout_dining_outlined
                  : Icons.restaurant_outlined),
            ),
          if (!wide && count > 0)
            FilledButton.icon(
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                builder: (ctx) => SafeArea(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                        12, 12, 12, 12 + MediaQuery.viewInsetsOf(ctx).bottom),
                    child: SingleChildScrollView(child: cart),
                  ),
                ),
              ),
              icon: const Icon(Icons.receipt_long_outlined, size: 17),
              label: Text(
                  '${sw ? 'Oda' : 'Order'} $count · ${BarClassic.tzs(total)}'),
            ),
        ]),
        if (_claimingTable) const LinearProgressIndicator(),
        const SizedBox(height: 12),
        if (constraints.hasBoundedHeight) Expanded(child: content) else content,
      ]);
    });
  }

  Future<void> _submitDraftToTab() async {
    if (_cart.isEmpty || _submitting || _claimingTable) return;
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
    final label =
        _isTakeaway ? 'Takeaway · $_selectedTableLabel' : _selectedTableLabel;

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
    if (res['success'] == true) {
      final ordNum = shortOrder(res['data']?['orderNumber']);
      try {
        await printSentTickets(
            Map<String, dynamic>.from(res['data'] as Map), widget.snapshot,
            existingOrderId: existing?.id);
      } catch (_) {
        if (mounted) widget.onNotify('Check printer', isError: true);
      }
      if (!mounted) return;
      setState(() {
        _cart.clear();
        _submitting = false;
      });
      await widget.onRefresh();
      if (mounted)
        setState(() {
          _newTableOrder = false;
          _selectedOrderId = res['data']?['id']?.toString();
        });
      widget.onNotify(
          widget.isSwahili ? 'Oda imetumwa ($ordNum)' : 'Order sent ($ordNum)');
      widget.onOrderSubmitted?.call();
    } else {
      setState(() => _submitting = false);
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
        if (st == 'dispensed' ||
            st == 'served' ||
            st == 'ready' ||
            st == 'completed') {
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
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.local_bar_outlined,
                  size: 42, color: Colors.grey),
              const SizedBox(height: 12),
              Text(
                sw
                    ? 'Hakuna data ya menyu inayoonekana sasa'
                    : 'No menu data currently displayed',
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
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
        onNewQuickOrder: widget.canPlaceOrder
            ? () => _openBarCounterInCockpit(takeaway: false)
            : null,
        onToggleReserve: _toggleReservation,
        currentUserName: widget.currentUserName,
        showBarCounter: widget.showBarCounter,
        bartenderCounterOnly: widget.bartenderCounterOnly,
      );
    }

    if (_showCatalogScreen && widget.canPlaceOrder) {
      return _buildOrderEntryScreen(context, sw);
    }
    return _buildThreeColumnCockpit(context, sw, buId);
  }

  Widget _buildThreeColumnCockpit(BuildContext context, bool sw, String? buId) {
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
                  OutlinedButton.icon(
                    onPressed: _backToFloorMap,
                    icon: const Icon(Icons.arrow_back_rounded, size: 16),
                    label: Text(sw ? 'Meza' : 'Tables',
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w700)),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                  const SizedBox(width: 10),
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
                          color:
                              _isTakeaway ? AppColors.warningAmber : borderCol,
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
              if (activeOrder != null && buId != null)
                OutlinedButton.icon(
                  onPressed: () => TableBillDialog.show(context,
                      order: activeOrder,
                      venue: buId,
                      sw: sw,
                      refresh: widget.onRefresh),
                  icon: const Icon(Icons.receipt_long_outlined, size: 18),
                  label: Text(sw ? 'Chapisha / Gawa' : 'Print / split'),
                ),
              if (widget.canPlaceOrder)
                ElevatedButton.icon(
                  onPressed: _openAddDishPanel,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryBlue,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 11),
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
                  color:
                      activeOrder != null ? AppColors.primaryBlue : textMuted,
                ),
              ),
              if (activeOrder != null) ...[
                Text(
                  '${sw ? "Oda" : "Order"}: ${shortOrder(activeOrder.orderNumber)}',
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
                      onPressed: () => setState(() => entry.quantity += 1),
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
                      onPressed: _submitting || _claimingTable
                          ? null
                          : _submitDraftToTab,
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
              if (widget.canCloseOrder && activeOrder != null) ...[
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: OutlinedButton(
                    onPressed: () => PosCashierPaymentDialog.show(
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
          // Clicking a table goes straight into creating/managing its order — never show the table list again
          if (box.maxWidth >= 820) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: col2LiveCheck),
                const SizedBox(width: 16),
                SizedBox(width: 280, child: col3RightFeed),
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              col2LiveCheck,
              const SizedBox(height: 12),
              col3RightFeed,
            ],
          );
        },
      ),
    );
  }
}
