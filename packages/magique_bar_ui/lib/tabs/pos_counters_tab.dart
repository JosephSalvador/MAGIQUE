import 'package:flutter/material.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import '../bar_ui_kit.dart';
import '../widgets/add_bar_product_dialog.dart';
import '../widgets/bar_starter_setup_card.dart';
import '../widgets/pos_cart_tape.dart';
import '../widgets/pos_product_tile.dart';
import '../widgets/pos_spirit_modal.dart';
import '../widgets/pos_table_picker.dart';
import '../widgets/pos_sent_ticket_print.dart';

/// Standalone POS Touch Selling Screen.
class PosCountersTab extends StatefulWidget {
  final BarWorkspaceSnapshot snapshot;
  final String? fallbackBusinessUnitId;
  final bool isSwahili;
  final bool canVoidItems;
  final bool canManageCatalog;
  final bool darkMode;
  final Future<void> Function() onRefresh;
  final void Function(String message, {bool isError}) onNotify;
  final VoidCallback? onOrderSubmitted;

  const PosCountersTab({
    super.key,
    required this.snapshot,
    this.fallbackBusinessUnitId,
    required this.isSwahili,
    required this.canVoidItems,
    this.canManageCatalog = false,
    this.darkMode = false,
    required this.onRefresh,
    required this.onNotify,
    this.onOrderSubmitted,
  });

  @override
  State<PosCountersTab> createState() => _PosCountersTabState();
}

class _PosCountersTabState extends State<PosCountersTab> {
  String? _selectedCategory;
  String _search = '';
  String? _quickStation;
  String? _selectedTableId;
  late String _selectedTableLabel;
  String _paymentMode = 'OpenTab';
  ActiveTabSummaryModel? _selectedActiveTab;
  BarGuestProfileModel? _attachedGuest;
  final Map<String, PosCartLineItem> _cart = {};
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _selectedTableLabel = widget.isSwahili ? 'Kaunta' : 'Walk-In';
  }

  @override
  void didUpdateWidget(covariant PosCountersTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isSwahili != widget.isSwahili && _selectedTableId == null) {
      if (_selectedTableLabel == 'Walk-In' || _selectedTableLabel == 'Kaunta') {
        _selectedTableLabel = widget.isSwahili ? 'Kaunta' : 'Walk-In';
      }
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

  bool _isTakeaway = false;

  Future<void> _submitOrder() async {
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

    final orderLabel = _isTakeaway
        ? 'Takeaway · $_selectedTableLabel'
        : _selectedTableLabel;

    final res = await ApiService.createBarOrder(
      businessUnitId: widget.snapshot.businessUnitId ?? widget.fallbackBusinessUnitId,
      venueTableId: _isTakeaway ? null : _selectedTableId,
      tableOrTabLabel: orderLabel,
      paymentModeOverride: _isTakeaway ? 'PayFirst' : _paymentMode,
      items: itemsPayload,
      activeOrderId: _isTakeaway ? null : _selectedActiveTab?.orderId,
      barGuestProfileId: _attachedGuest?.id,
    );

    if (!mounted) return;
    if (res['success'] == true) {
      final data = res['data'] as Map<String, dynamic>?;
      if (data != null) {
        try {
          await printSentTickets(data, widget.snapshot, existingOrderId: _isTakeaway ? null : _selectedActiveTab?.orderId);
        } catch (_) {
          if (mounted) widget.onNotify('Check printer', isError: true);
        }
      }
      if (!mounted) return;
      final ordNum = shortOrder(data?['orderNumber']);
      setState(() {
        _cart.clear();
        _attachedGuest = null;
        _submitting = false;
      });
      await widget.onRefresh();
      widget.onNotify(widget.isSwahili ? 'Oda imetumwa ($ordNum)' : 'Order sent ($ordNum)');
      widget.onOrderSubmitted?.call();
    } else {
      setState(() => _submitting = false);
      widget.onNotify(
        res['error']?.toString() ?? (widget.isSwahili ? 'Imeshindwa kutuma' : 'Order failed'),
        isError: true,
      );
    }
  }

  void _onProductTileTapped(BarCatalogItem p) {
    if (p.isOutOfStock) {
      widget.onNotify(
        widget.isSwahili
            ? '${p.name} imeisha stokoo, haiuzwi.'
            : '${p.name} is out of stock and cannot be sold.',
        isError: true,
      );
      return;
    }
    if (p.allowTotSale) {
      PosSpiritModal.show(
        context,
        product: p,
        isSwahili: widget.isSwahili,
        onSelect: (mode, label, price) {
          _addToCart(
            productId: p.id,
            saleMode: mode,
            label: label,
            stationName: p.stationName,
            unitPrice: price,
          );
        },
      );
    } else {
      _addToCart(
        productId: p.id,
        saleMode: 'WholeUnit',
        label: p.name,
        stationName: p.stationName,
        unitPrice: p.priceTzs,
      );
    }
  }

  int _inCartQuantityFor(String productId) {
    int total = 0;
    for (final line in _cart.values) {
      if (line.productId == productId) {
        total += line.quantity;
      }
    }
    return total;
  }

  bool _canSell(String? productId, String saleMode, int additionalQuantity) {
    if (productId == null) return true; // Recipes are validated by the server.
    final product = widget.snapshot.products
        .where((item) => item.id == productId)
        .firstOrNull;
    if (product == null || product.isPortion) return product != null;

    final requested = _inCartQuantityFor(productId) + additionalQuantity;
    if (saleMode == 'SingleTot' || saleMode == 'DoubleTot') {
      if (!product.allowTotSale || product.totsPerBottle <= 0) return false;
      final availableTots = product.counterSealedUnits * product.totsPerBottle +
          (product.counterOpenFraction * product.totsPerBottle).floor();
      final requestedTots = _cart.values
              .where((line) => line.productId == productId &&
                  (line.saleMode == 'SingleTot' || line.saleMode == 'DoubleTot'))
              .fold<int>(0, (sum, line) => sum + line.quantity *
                  (line.saleMode == 'DoubleTot' ? 2 : 1)) +
          additionalQuantity * (saleMode == 'DoubleTot' ? 2 : 1);
      return requestedTots <= availableTots;
    }
    return requested <= product.counterSealedUnits;
  }

  bool _cartExceedsStock() {
    final productIds = _cart.values
        .map((line) => line.productId)
        .whereType<String>()
        .toSet();
    for (final id in productIds) {
      final lines = _cart.values.where((line) => line.productId == id);
      final wholeUnits = lines
          .where((line) => line.saleMode != 'SingleTot' && line.saleMode != 'DoubleTot')
          .fold<int>(0, (sum, line) => sum + line.quantity);
      if (wholeUnits > 0 && !_canSell(id, 'WholeUnit', 0)) return true;
      final tots = lines
          .where((line) => line.saleMode == 'SingleTot' || line.saleMode == 'DoubleTot')
          .fold<int>(0, (sum, line) => sum + line.quantity *
              (line.saleMode == 'DoubleTot' ? 2 : 1));
      if (tots > 0 && !_canSell(id, 'SingleTot', 0)) return true;
    }
    return false;
  }

  void _repeatLastRound() {
    final tab = _selectedActiveTab;
    if (tab == null || tab.lastRoundItems.isEmpty) return;
    final prodMap = {for (final p in widget.snapshot.products) p.id: p};
    final recipeMap = {for (final r in widget.snapshot.recipes) r.id: r};

    setState(() {
      for (final item in tab.lastRoundItems) {
        if (item.barProductId != null && prodMap.containsKey(item.barProductId)) {
          final p = prodMap[item.barProductId]!;
          final unitPrice = item.saleMode == 'SingleTot' && p.allowTotSale
              ? (p.totSellingPriceTzs > 0 ? p.totSellingPriceTzs : p.priceTzs / (p.totsPerBottle > 0 ? p.totsPerBottle : 25))
              : (item.saleMode == 'DoubleTot' && p.allowTotSale
                  ? (p.totSellingPriceTzs > 0 ? p.totSellingPriceTzs : p.priceTzs / (p.totsPerBottle > 0 ? p.totsPerBottle : 25)) * 2
                  : p.priceTzs);
          for (int q = 0; q < item.quantity; q++) {
            _addToCart(
              productId: p.id,
              saleMode: item.saleMode,
              label: item.saleMode == 'SingleTot'
                  ? (widget.isSwahili ? '${p.name} (Tot 1)' : '${p.name} (1 Tot)')
                  : (item.saleMode == 'DoubleTot'
                      ? (widget.isSwahili ? '${p.name} (Tot 2)' : '${p.name} (2 Tots)')
                      : p.name),
              stationName: p.stationName,
              unitPrice: unitPrice,
            );
          }
        } else if (item.drinkRecipeId != null && recipeMap.containsKey(item.drinkRecipeId)) {
          final r = recipeMap[item.drinkRecipeId]!;
          for (int q = 0; q < item.quantity; q++) {
            _addToCart(
              recipeId: r.id,
              saleMode: 'CocktailRecipe',
              label: r.name,
              stationName: widget.isSwahili ? 'Baa ya Kokteli' : 'Cocktail Bar',
              unitPrice: r.sellingPriceTzs,
            );
          }
        }
      }
    });
    widget.onNotify(widget.isSwahili ? 'Raundi imeongezwa' : 'Round added');
  }

  Future<void> _openAttachGuestDialog() async {
    final sw = widget.isSwahili;
    final s = BarClassic.strings(sw);
    final buId = widget.snapshot.businessUnitId ?? widget.fallbackBusinessUnitId;
    if (buId == null) return;
    final nameCtrl = TextEditingController(text: _attachedGuest?.fullName ?? '');
    final phoneCtrl = TextEditingController(text: _attachedGuest?.phoneNumber ?? '');

    final saved = await showDialog<BarGuestProfileModel>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: BarClassic.surface,
        title: Text(sw ? 'Ongeza Mteja' : 'Add Guest', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        content: SizedBox(
          width: 340,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: InputDecoration(
                  labelText: sw ? 'Jina *' : 'Name *',
                  isDense: true,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: sw ? 'Simu *' : 'Phone *',
                  hintText: '+255 712 ...',
                  isDense: true,
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          if (_attachedGuest != null)
            SizedBox(
              height: 48,
              child: TextButton(
                onPressed: () {
                  setState(() => _attachedGuest = null);
                  Navigator.pop(ctx);
                },
                child: Text(sw ? 'Ondoa' : 'Clear', style: const TextStyle(color: AppColors.dangerRed)),
              ),
            ),
          SizedBox(height: 48, child: TextButton(onPressed: () => Navigator.pop(ctx), child: Text(s.cancelLabel))),
          SizedBox(
            height: 48,
            child: ElevatedButton(
              onPressed: () async {
                final res = await ApiService.upsertBarGuest(
                  businessUnitId: buId,
                  fullName: nameCtrl.text,
                  phoneNumber: phoneCtrl.text,
                  attachToOrderId: _selectedActiveTab?.orderId,
                );
                if (!ctx.mounted) return;
                if (res['success'] == true && res['data'] is Map<String, dynamic>) {
                  Navigator.pop(ctx, BarGuestProfileModel.fromJson(res['data'] as Map<String, dynamic>));
                } else {
                  widget.onNotify(
                    res['error']?.toString() ?? (sw ? 'Imeshindwa kuhifadhi' : 'Save failed'),
                    isError: true,
                  );
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryBlue, foregroundColor: Colors.white),
              child: Text(s.saveLabel),
            ),
          ),
        ],
      ),
    );
    nameCtrl.dispose();
    phoneCtrl.dispose();
    if (saved != null && mounted) {
      setState(() => _attachedGuest = saved);
      widget.onNotify(sw ? 'Mteja ameongezwa' : 'Guest attached');
    }
  }

  void _openMobileCartSheet(BuildContext context, Widget cartTape) {
    final palette = BarPosPalette.of(widget.darkMode);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            14,
            12,
            14,
            14 + MediaQuery.viewInsetsOf(ctx).bottom,
          ),
          child: SingleChildScrollView(child: cartTape),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;
    final palette = BarPosPalette.of(widget.darkMode);

    final categories = <String>['All'];
    for (final p in widget.snapshot.products) {
      if (!categories.contains(p.category) && p.category.isNotEmpty) {
        categories.add(p.category);
      }
    }

    final products = widget.snapshot.products.where((p) {
      // Keep sold-out items out of the selling catalog entirely. The stock
      // guard below still protects the cart if stock changes after loading.
      if (p.isOutOfStock) return false;
      if (_selectedCategory != null && _selectedCategory != 'All' && p.category != _selectedCategory) {
        return false;
      }
      if (_search.isNotEmpty &&
          !p.name.toLowerCase().contains(_search) &&
          !p.code.toLowerCase().contains(_search)) {
        return false;
      }
      return true;
    }).toList();

    final catalogColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ..._buildLiveAlertsStrip(sw, palette),

        Row(
          children: [
            Flexible(
              flex: 0,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 200),
                child: InkWell(
                  onTap: () => PosTablePicker.show(
                    context,
                    zones: widget.snapshot.zones,
                    selectedTableId: _selectedTableId,
                    selectedActiveOrderId: _selectedActiveTab?.orderId,
                    isSwahili: sw,
                    canManageTables: widget.canVoidItems,
                    onRefresh: widget.onRefresh,
                    onNotify: widget.onNotify,
                    onSelected: (id, label, mode) {
                      setState(() {
                        _selectedTableId = id;
                        _selectedTableLabel = label;
                        _paymentMode = mode;
                        if (id == null) _selectedActiveTab = null;
                      });
                    },
                    onTabSelected: (id, label, mode, tab) {
                      setState(() {
                        _selectedTableId = id;
                        _selectedTableLabel = label;
                        _paymentMode = mode;
                        _selectedActiveTab = tab;
                      });
                    },
                  ),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: widget.darkMode ? AppColors.primaryBlue : BarClassic.ink,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.table_restaurant_rounded, size: 18, color: Colors.white),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            _selectedTableLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Colors.white),
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: Colors.white70),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                onChanged: (v) => setState(() => _search = v.trim().toLowerCase()),
                style: TextStyle(fontSize: 13.5, color: palette.ink),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: palette.surface,
                  hintText: sw ? 'Tafuta...' : 'Search...',
                  hintStyle: TextStyle(color: palette.muted, fontSize: 13),
                  prefixIcon: Icon(Icons.search_rounded, size: 18, color: palette.muted),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: palette.border)),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: palette.border)),
                ),
              ),
            ),
            if (widget.canManageCatalog &&
                (widget.snapshot.businessUnitId ?? widget.fallbackBusinessUnitId) != null) ...[
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: () => AddBarProductDialog.show(
                  context: context,
                  businessUnitId: (widget.snapshot.businessUnitId ?? widget.fallbackBusinessUnitId)!,
                  stations: widget.snapshot.stations,
                  isSwahili: sw,
                  onSuccess: widget.onRefresh,
                  onNotify: widget.onNotify,
                ),
                icon: const Icon(Icons.add_rounded, size: 17),
                label: Text(
                  sw ? 'Bidhaa' : 'Add Product',
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 10),

        if (widget.snapshot.products.isNotEmpty) ...[
          _buildQuickPopularStrip(sw, palette),
          const SizedBox(height: 8),
        ],

        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: categories.map((cat) {
              final isAll = cat == 'All';
              final active = (_selectedCategory == null && isAll) || _selectedCategory == cat;
              return Padding(
                padding: const EdgeInsets.only(right: 6),
                child: InkWell(
                  onTap: () => setState(() => _selectedCategory = isAll ? null : cat),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 40),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: active
                          ? (widget.darkMode ? AppColors.primaryBlue : BarClassic.ink)
                          : palette.subtleSurface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: active
                            ? (widget.darkMode ? AppColors.primaryBlue : BarClassic.ink)
                            : palette.border,
                      ),
                    ),
                    child: Text(
                      isAll ? (sw ? 'Zote' : 'All') : cat,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: active ? Colors.white : palette.ink,
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 12),

        if (widget.snapshot.products.isEmpty)
          widget.canManageCatalog
              ? BarStarterSetupCard(
                  businessUnitId: widget.snapshot.businessUnitId ?? widget.fallbackBusinessUnitId,
                  isSwahili: sw,
                  onRefresh: widget.onRefresh,
                  onNotify: widget.onNotify,
                )
              : Padding(
                  padding: const EdgeInsets.all(32),
                  child: Center(
                    child: Text(
                      sw
                          ? 'Menyu haijawekwa bado — wasiliana na Meneja wa Bar.'
                          : 'No products available yet — ask your Bar Manager to add menu items.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13.5, color: palette.muted),
                    ),
                  ),
                )
        else if (products.isEmpty)
          Padding(
            padding: const EdgeInsets.all(32),
            child: Center(
              child: Text(
                sw ? 'Hakuna bidhaa' : 'No items',
                style: TextStyle(fontSize: 13, color: palette.muted),
              ),
            ),
          )
        else
          LayoutBuilder(
            builder: (ctx, box) {
              final cols = box.maxWidth >= 680 ? 4 : (box.maxWidth >= 430 ? 3 : 2);
              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: cols,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  childAspectRatio: 1.12,
                ),
                itemCount: products.length,
                itemBuilder: (ctx, i) => PosProductTile(
                  product: products[i],
                  darkMode: widget.darkMode,
                  isSwahili: sw,
                  inCartQuantity: _inCartQuantityFor(products[i].id),
                  onTap: () => _onProductTileTapped(products[i]),
                ),
              );
            },
          ),
      ],
    );

    final cartTape = PosCartTape(
      tableLabel: _selectedTableLabel,
      paymentMode: _paymentMode,
      activeTabOrderNumber: _selectedActiveTab == null ? null : shortOrder(_selectedActiveTab?.orderNumber),
      attachedGuestName: _attachedGuest?.fullName,
      cart: _cart,
      isSwahili: sw,
      submitting: _submitting,
      darkMode: widget.darkMode,
      onAttachGuest: _openAttachGuestDialog,
      canRepeatLastRound: (_selectedActiveTab?.lastRoundItems.isNotEmpty ?? false),
      onRepeatLastRound: _repeatLastRound,
      isTakeaway: _isTakeaway,
      onToggleTakeaway: (v) => setState(() => _isTakeaway = v),
      onUpdateQty: (key, delta) {
        setState(() {
          if (!_cart.containsKey(key)) return;
          final item = _cart[key]!;
          if (delta > 0) {
            if (!_canSell(item.productId, item.saleMode, 1)) return;
            item.quantity += 1;
          } else {
            if (item.quantity > 1) {
              item.quantity -= 1;
            } else {
              _cart.remove(key);
            }
          }
        });
      },
      onClear: () => setState(() => _cart.clear()),
      onRemoveItem: (key) => setState(() => _cart.remove(key)),
      onPayAndPour: ([cash]) => _submitOrder(),
      onSendToTab: _submitOrder,
    );

    final cartCount = _cart.values.fold<int>(0, (acc, e) => acc + e.quantity);
    final cartTotal = _cart.values.fold<double>(0.0, (acc, e) => acc + e.lineTotal);

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 780) {
          final cartWidth = (constraints.maxWidth * 0.38).clamp(310.0, 420.0);
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: catalogColumn),
              const SizedBox(width: 14),
              SizedBox(width: cartWidth, child: cartTape),
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (cartCount > 0) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.primaryBlue, width: 1.5),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                      decoration: BoxDecoration(
                        color: AppColors.primaryBlue,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '$cartCount',
                        style: AppTypography.tabularStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _selectedTableLabel,
                            style: TextStyle(fontSize: 11.5, color: palette.muted, fontWeight: FontWeight.w600),
                          ),
                          Text(
                            BarClassic.tzs(cartTotal),
                            style: AppTypography.tabularStyle(fontSize: 16, fontWeight: FontWeight.w900, color: palette.ink),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(
                      height: 48,
                      child: ElevatedButton.icon(
                        onPressed: () => _openMobileCartSheet(context, cartTape),
                        icon: const Icon(Icons.receipt_long_rounded, size: 16),
                        label: Text(sw ? 'Lipa / Tiketi' : 'Pay / Ticket'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.successGreen,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            catalogColumn,
            const SizedBox(height: 14),
            cartTape,
          ],
        );
      },
    );
  }

  List<Widget> _buildLiveAlertsStrip(bool sw, BarPosPalette palette) {
    final callingTables = widget.snapshot.zones
        .expand((z) => z.tables)
        .where((t) => t.waiterCallRequested || t.billRequested)
        .toList();
    final readyTickets = widget.snapshot.stationTickets
        .where((t) => t.status == 'Issued')
        .take(3)
        .toList();
    final unhappyFb = widget.snapshot.recentFeedback
        .where((f) => !f.acknowledged && f.rating == 1)
        .toList();

    if (callingTables.isEmpty && readyTickets.isEmpty && unhappyFb.isEmpty) {
      return const [];
    }

    return [
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final t in callingTables)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ActionChip(
                  backgroundColor: AppColors.warningBg,
                  side: const BorderSide(color: AppColors.warningAmber),
                  avatar: Icon(
                    t.billRequested ? Icons.receipt_long_rounded : Icons.notifications_active_rounded,
                    size: 15,
                    color: AppColors.warningAmber,
                  ),
                  label: Text(
                    t.billRequested
                        ? (sw ? '${t.label}: Bili' : '${t.label}: Bill')
                        : (sw ? '${t.label}: Anaita' : '${t.label}: Call'),
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: AppColors.warningAmber),
                  ),
                  onPressed: () async {
                    await ApiService.clearBarTableStatus(tableId: t.id, action: 'AcknowledgeCalls');
                    await widget.onRefresh();
                  },
                ),
              ),
            for (final fb in unhappyFb)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ActionChip(
                  backgroundColor: AppColors.dangerBg,
                  side: const BorderSide(color: AppColors.dangerRed),
                  avatar: const Icon(Icons.sentiment_dissatisfied_rounded, size: 15, color: AppColors.dangerRed),
                  label: Text(
                    '😞 ${fb.tableLabel ?? (sw ? 'Mteja' : 'Guest')}',
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: AppColors.dangerRed),
                  ),
                  onPressed: () async {
                    await ApiService.acknowledgeBarFeedback(fb.id);
                    await widget.onRefresh();
                  },
                ),
              ),
            for (final tk in readyTickets)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Chip(
                  backgroundColor: AppColors.successBg,
                  side: BorderSide(color: AppColors.successGreen.withValues(alpha: 0.4)),
                  avatar: const Icon(Icons.check_circle_rounded, size: 15, color: AppColors.successGreen),
                  label: Text(
                    sw ? 'Tayari: ${tk.tableOrTabLabel}' : 'Ready: ${tk.tableOrTabLabel}',
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.successGreen),
                  ),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 10),
    ];
  }

  Widget _buildQuickPopularStrip(bool sw, BarPosPalette palette) {
    final counters = widget.snapshot.stations;
    final selected = counters.any((s) => s.id == _quickStation) ? _quickStation : null;
    final ranked = widget.snapshot.products
        .where((p) => !p.isOutOfStock)
        .where((p) => selected == null || p.defaultStationId == selected)
        .toList()
      ..sort((a, b) {
        final score = b.salesScore.compareTo(a.salesScore);
        if (score != 0) return score;
        if (a.isPopularQuickPick != b.isPopularQuickPick) return a.isPopularQuickPick ? -1 : 1;
        return a.name.compareTo(b.name);
      });
    final quickList = ranked.take(6).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Text(sw ? 'Haraka' : 'Quick picks', style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(width: 12),
          Expanded(child: DropdownButton<String>(
            isExpanded: true,
            value: selected ?? '',
            items: [
              DropdownMenuItem(value: '', child: Text(sw ? 'Kaunta zote' : 'All counters')),
              for (final station in counters)
                DropdownMenuItem(value: station.id, child: Text(station.name, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (value) => setState(() => _quickStation = value),
          )),
        ]),
        const SizedBox(height: 5),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: quickList.map((p) {
              return Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ActionChip(
                  backgroundColor: palette.surface,
                  side: BorderSide(color: palette.border),
                  avatar: const Icon(Icons.bolt_rounded, size: 14, color: AppColors.primaryBlue),
                  label: Text(
                    '${p.name} · ${BarClassic.tzs(p.priceTzs)}',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: palette.ink),
                  ),
                  onPressed: () => _onProductTileTapped(p),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}
