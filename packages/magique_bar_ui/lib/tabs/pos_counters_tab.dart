import 'package:flutter/material.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import '../bar_ui_kit.dart';
import '../widgets/pos_product_tile.dart';
import '../widgets/pos_spirit_modal.dart';
import '../widgets/pos_table_picker.dart';
import '../widgets/pos_cart_tape.dart';
import '../widgets/pos_quick_sale_dialog.dart';
import '../widgets/bar_starter_setup_card.dart';

/// Standalone POS Touch Selling Screen (Zero internal tabs).
class PosCountersTab extends StatefulWidget {
  final BarWorkspaceSnapshot snapshot;
  final String? fallbackBusinessUnitId;
  final bool isSwahili;
  final bool canVoidItems;
  final bool darkMode;
  final Future<void> Function() onRefresh;
  final void Function(String message, {bool isError}) onNotify;

  const PosCountersTab({
    super.key,
    required this.snapshot,
    this.fallbackBusinessUnitId,
    required this.isSwahili,
    required this.canVoidItems,
    this.darkMode = false,
    required this.onRefresh,
    required this.onNotify,
  });

  @override
  State<PosCountersTab> createState() => _PosCountersTabState();
}

class _PosCountersTabState extends State<PosCountersTab> {
  String? _selectedCategory; // null = All
  String _search = '';
  String? _selectedTableId;
  String _selectedTableLabel = 'Walk-In';
  String _paymentMode = 'PayFirst';
  final Map<String, PosCartLineItem> _cart = {};
  bool _submitting = false;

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

  Future<void> _quickPayAndDispense([double? cashGiven]) async {
    if (_cart.isEmpty || _submitting) return;
    final total = _cart.values.fold(0.0, (acc, e) => acc + e.lineTotal);

    final paymentData = await PosQuickSaleDialog.show(
      context: context,
      totalAmount: total,
      initialCashGiven: cashGiven,
      isSwahili: widget.isSwahili,
    );

    if (paymentData != null) {
      setState(() => _submitting = true);
      final stationId = widget.snapshot.stations.isNotEmpty ? widget.snapshot.stations.first.id : '';
      final itemsPayload = _cart.values
          .map((e) => {
                if (e.productId != null) 'barProductId': e.productId,
                if (e.recipeId != null) 'drinkRecipeId': e.recipeId,
                'saleMode': e.saleMode,
                'quantity': e.quantity,
              })
          .toList();

      final res = await ApiService.quickBarCounterSale(
        barStationId: stationId,
        venueTableId: _selectedTableId,
        tableOrTabLabel: _selectedTableLabel,
        items: itemsPayload,
        paymentMethod: paymentData['method'] as String? ?? 'Cash',
        referenceCode: paymentData['referenceCode'] as String?,
      );

      if (!mounted) return;
      setState(() => _submitting = false);

      if (res['success'] == true) {
        final ordNum = res['data']?['orderNumber'] ?? '';
        setState(() => _cart.clear());
        await widget.onRefresh();
        widget.onNotify(
          widget.isSwahili
              ? 'Mauzo ya Kaunta $ordNum yamekamilika. Stoo imekatwa & tiketi imetoka!'
              : 'Counter sale $ordNum settled. Stock deducted & ticket printed!',
        );
      } else {
        widget.onNotify(res['error']?.toString() ?? 'Quick sale failed', isError: true);
      }
    }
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
            ? 'Oda $ordNum imetumwa ($ticketCount counters). ${_paymentMode == 'PayFirst' ? 'Nenda Cashier kulipia.' : 'Imefika counters.'}'
            : 'Order $ordNum sent to $ticketCount counter(s). ${_paymentMode == 'PayFirst' ? 'Proceed to Cashier to settle.' : 'Queued at counters.'}',
      );
    } else {
      widget.onNotify(res['error']?.toString() ?? 'Failed to submit order', isError: true);
    }
  }

  void _onProductTileTapped(BarCatalogItem p) {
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

    // Extract categories
    final categories = <String>['All'];
    for (final p in widget.snapshot.products) {
      if (!categories.contains(p.category) && p.category.isNotEmpty) {
        categories.add(p.category);
      }
    }

    final products = widget.snapshot.products.where((p) {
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
        // Sleek Toolbar
        Row(
          children: [
            InkWell(
              onTap: () => PosTablePicker.show(
                context,
                zones: widget.snapshot.zones,
                selectedTableId: _selectedTableId,
                isSwahili: sw,
                onSelected: (id, label, mode) {
                  setState(() {
                    _selectedTableId = id;
                    _selectedTableLabel = label;
                    _paymentMode = mode;
                  });
                },
              ),
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: widget.darkMode ? AppColors.primaryBlue : BarClassic.ink,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.table_restaurant_rounded, size: 16, color: Colors.white),
                    const SizedBox(width: 8),
                    Text(
                      _selectedTableLabel,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: Colors.white70),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                onChanged: (v) => setState(() => _search = v.trim().toLowerCase()),
                style: TextStyle(fontSize: 13, color: palette.ink),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: palette.surface,
                  hintText: sw ? 'Tafuta kinywaji au chakula...' : 'Search beverages or items...',
                  hintStyle: TextStyle(color: palette.muted, fontSize: 12.5),
                  prefixIcon: Icon(Icons.search_rounded, size: 18, color: palette.muted),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: palette.border)),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: palette.border)),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Horizontal Category Pills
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
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: active
                          ? (widget.darkMode ? AppColors.primaryBlue : BarClassic.ink)
                          : palette.subtleSurface,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: active
                            ? (widget.darkMode ? AppColors.primaryBlue : BarClassic.ink)
                            : palette.border,
                      ),
                    ),
                    child: Text(
                      isAll ? (sw ? 'Zote' : 'All Items') : cat,
                      style: TextStyle(
                        fontSize: 12,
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

        // Product Touch Grid or Venue Launchpad
        if (widget.snapshot.products.isEmpty)
          BarStarterSetupCard(
            businessUnitId: widget.snapshot.businessUnitId ?? widget.fallbackBusinessUnitId,
            isSwahili: sw,
            onRefresh: widget.onRefresh,
            onNotify: widget.onNotify,
          )
        else if (products.isEmpty)
          Padding(
            padding: const EdgeInsets.all(40),
            child: Center(
              child: Text(
                sw ? 'Hakuna kinywaji kilichopatikana kwenye utafutaji huu.' : 'No matching beverages found for this filter.',
                style: TextStyle(fontSize: 13, color: palette.muted),
              ),
            ),
          )
        else
          LayoutBuilder(
            builder: (ctx, box) {
              final cols = box.maxWidth >= 680
                  ? 4
                  : (box.maxWidth >= 430 ? 3 : 2);
              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: cols,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  childAspectRatio: 1.18,
                ),
                itemCount: products.length,
                itemBuilder: (ctx, i) => PosProductTile(
                  product: products[i],
                  darkMode: widget.darkMode,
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
      cart: _cart,
      isSwahili: sw,
      submitting: _submitting,
      darkMode: widget.darkMode,
      onUpdateQty: (key, delta) {
        setState(() {
          if (!_cart.containsKey(key)) return;
          final item = _cart[key]!;
          if (delta > 0) {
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
      onPayAndPour: _quickPayAndDispense,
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

        // Mobile 1-hand quick checkout bar + expandable ticket drawer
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
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.primaryBlue,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '$cartCount',
                        style: AppTypography.tabularStyle(
                          fontSize: 12,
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
                            style: TextStyle(fontSize: 11, color: palette.muted, fontWeight: FontWeight.w600),
                          ),
                          Text(
                            BarClassic.tzs(cartTotal),
                            style: AppTypography.tabularStyle(fontSize: 15, fontWeight: FontWeight.w900, color: palette.ink),
                          ),
                        ],
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: () => _openMobileCartSheet(context, cartTape),
                      icon: const Icon(Icons.receipt_long_rounded, size: 15),
                      label: Text(sw ? 'Lipa / Tiketi' : 'Pay / Ticket'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.successGreen,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
}
