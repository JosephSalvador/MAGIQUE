import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:magique_core/magique_core.dart';
import 'package:magique_hardware/magique_hardware.dart';
import '../bar_ui_kit.dart';
import '../widgets/pos_billing_dialog.dart';
import '../widgets/pos_cashier_dialog.dart';

/// Main Cashier / Order Screen matching MyPOS reference screenshots 06-08.png.
/// - Left: Selected order/attendant, read-only duty status, NEW ORDER / SENT ORDERS tabs, items table, total,
///   VOID ORDER [DEL], BILLING, PAY ORDER [F9], SEND ORDER [F8].
/// - Center/Right: PREVIOUS / ORDER NO / NEXT, Settings, Sign Out, status legend (color+icon+text),
///   numbered order/table tiles grid with single-tap direct active bill open & double-click guard.
/// - Bottom: Colored horizontal-scrolling category strip + product search + unnamed-product filtered picker.
class PosCashierMainScreen extends StatefulWidget {
  final BarWorkspaceSnapshot snapshot;
  final String currentUserName;
  final String currentUserId;
  final bool isSwahili;
  final bool darkMode;
  final bool canApproveVoid;
  final Future<void> Function() onRefresh;
  final VoidCallback onOpenSettingsHub;
  final VoidCallback onOpenSignOut;
  final VoidCallback onOpenLiveView;
  final VoidCallback? onOpenDeviceSettings;
  final VoidCallback? onOpenHandover;

  const PosCashierMainScreen({
    super.key,
    required this.snapshot,
    required this.currentUserName,
    required this.currentUserId,
    required this.isSwahili,
    required this.darkMode,
    required this.canApproveVoid,
    required this.onRefresh,
    required this.onOpenSettingsHub,
    required this.onOpenSignOut,
    required this.onOpenLiveView,
    this.onOpenDeviceSettings,
    this.onOpenHandover,
  });

  @override
  State<PosCashierMainScreen> createState() => _PosCashierMainScreenState();
}

class _DraftLine {
  final BarCatalogItem product;
  int qty;
  _DraftLine({required this.product, required this.qty});
}

class _PosCashierMainScreenState extends State<PosCashierMainScreen> {
  static const int _pageSize = 48;
  static const List<Color> _catPalette = [
    Color(0xFF93C5FD),
    Color(0xFF86EFAC),
    Color(0xFF38BDF8),
    Color(0xFF14B8A6),
    Color(0xFFFCA5A5),
    Color(0xFFE0E7FF),
    Color(0xFFFDE68A),
    Color(0xFFFDBA74),
    Color(0xFFFECDD3),
    Color(0xFF67E8F9),
    Color(0xFFBEF264),
    Color(0xFFFEF08A),
  ];

  int _page = 0;
  int _leftTab = 0; // 0 = NEW ORDER, 1 = SENT ORDERS
  String? _selectedTableId;
  String? _selectedOrderId;
  String _selectedLabel = 'Walk-in';
  String? _selectedCategory;
  final _productSearchCtrl = TextEditingController();
  final List<_DraftLine> _draft = [];
  bool _sending = false;
  bool _showProductPicker = false;
  StockEntryLockModel? _stockLock;
  String? _dutyPill;
  String? _lastPrintError;
  BarStationTicketModel? _lastFailedTicket;

  List<BarOrderModel> get _activeOrders => widget.snapshot.activeOrders
      .where((o) => o.status.toLowerCase() != 'voided' && o.paymentStatus.toLowerCase() != 'paid')
      .toList();

  List<VenueTableModel> get _allTables {
    final tables = widget.snapshot.zones.expand((z) => z.tables).toList();
    tables.sort((a, b) => a.label.compareTo(b.label));
    return tables;
  }

  List<String> get _categories {
    final cats = <String>{};
    for (final p in widget.snapshot.products) {
      if (p.isStockMaterial || !isValidPosProductName(p.name)) continue;
      final c = p.category.trim();
      if (c.isNotEmpty) cats.add(c);
    }
    final list = cats.toList()..sort();
    return list;
  }

  List<BarCatalogItem> get _filteredProducts {
    final q = _productSearchCtrl.text.trim().toLowerCase();
    return widget.snapshot.products.where((p) {
      if (p.isStockMaterial) return false;
      if (!isValidPosProductName(p.name)) return false;
      if (_selectedCategory != null && p.category.trim() != _selectedCategory) return false;
      if (q.isNotEmpty && !p.name.toLowerCase().contains(q) && !p.code.toLowerCase().contains(q)) return false;
      return true;
    }).toList();
  }

  BarOrderModel? get _activeOrder =>
      _selectedOrderId == null ? null : _activeOrders.where((o) => o.id == _selectedOrderId).firstOrNull;

  @override
  void initState() {
    super.initState();
    _loadStatus();
  }

  @override
  void didUpdateWidget(covariant PosCashierMainScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.snapshot.businessUnitId != widget.snapshot.businessUnitId) {
      _loadStatus();
    }
  }

  Future<void> _loadStatus() async {
    final unit = widget.snapshot.businessUnitId ?? '';
    if (unit.isEmpty) return;
    final lockRes = await BarV2Api.getStockEntryLock(unit);
    final dutyRes = await BarV2Api.getDutyStatus(unit);
    if (!mounted) return;
    setState(() {
      if (lockRes['isLocked'] == true && lockRes['session'] is Map<String, dynamic>) {
        _stockLock = StockEntryLockModel.fromJson(lockRes['session'] as Map<String, dynamic>);
      } else {
        _stockLock = null;
      }
      final s = dutyRes['activeSession'] as Map<String, dynamic>?;
      final exp = dutyRes['exposure'] as Map<String, dynamic>?;
      if (s != null) {
        _dutyPill = 'Duty: ${s['status']} • Cash: ${BarClassic.tzs((exp?['netCashExposureTzs'] as num?)?.toDouble() ?? 0)}';
      } else {
        _dutyPill = widget.isSwahili ? 'Duty: Haijaanza (Oda ya 1)' : 'Duty: Idle (1st order starts)';
      }
    });
  }

  void _onTileTap({VenueTableModel? table, BarOrderModel? order}) async {
    if (_sending) return; // Double-click guard
    if (order != null) {
      setState(() {
        _selectedOrderId = order.id;
        _selectedTableId = order.venueTableId;
        _selectedLabel = order.tableOrTabLabel.isNotEmpty ? order.tableOrTabLabel : order.orderNumber;
        _leftTab = 1;
      });
      return;
    }
    if (table == null) return;
    final matches = _activeOrders.where((o) => o.venueTableId == table.id).toList();
    if (matches.isEmpty) {
      setState(() {
        _selectedTableId = table.id;
        _selectedOrderId = null;
        _selectedLabel = table.label;
        _leftTab = 0;
        _showProductPicker = true;
      });
    } else if (matches.length == 1) {
      setState(() {
        _selectedTableId = table.id;
        _selectedOrderId = matches.first.id;
        _selectedLabel = table.label;
        _leftTab = 1;
      });
    } else {
      final picked = await showDialog<BarOrderModel>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: Text(widget.isSwahili ? 'Chagua Bili (${table.label})' : 'Choose Active Bill (${table.label})'),
          children: [
            for (final o in matches)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, o),
                child: Row(children: [
                  Expanded(child: Text('${o.orderNumber} — ${o.waiterName}', style: const TextStyle(fontWeight: FontWeight.w700))),
                  Text(BarClassic.tzs(o.balanceDueTzs), style: const TextStyle(fontWeight: FontWeight.w900)),
                ]),
              ),
          ],
        ),
      );
      if (picked != null && mounted) {
        setState(() {
          _selectedTableId = table.id;
          _selectedOrderId = picked.id;
          _selectedLabel = table.label;
          _leftTab = 1;
        });
      }
    }
  }

  void _addDraftItem(BarCatalogItem p) {
    setState(() {
      final existing = _draft.where((d) => d.product.id == p.id).firstOrNull;
      if (existing != null) {
        existing.qty += 1;
      } else {
        _draft.add(_DraftLine(product: p, qty: 1));
      }
      _leftTab = 0;
    });
  }

  Future<void> _sendOrder() async {
    if (_sending || _draft.isEmpty) return;
    final sw = widget.isSwahili;
    setState(() => _sending = true);
    try {
      final items = _draft
          .map((d) => {'barProductId': d.product.id, 'quantity': d.qty, 'saleMode': 'WholeUnit'})
          .toList();
      final res = _activeOrder != null
          ? await BarV2Api.appendOrder(_activeOrder!.id, items)
          : await ApiService.createBarOrder(
              businessUnitId: widget.snapshot.businessUnitId ?? '',
              venueTableId: _selectedTableId,
              tableOrTabLabel: _selectedLabel,
              items: items,
            );
      if (!mounted) return;
      if (res['error'] != null) {
        final code = res['errorCode']?.toString();
        final msg = res['error'].toString();
        await _showStructuredBlockDialog(code, msg);
        return;
      }
      final created = BarOrderModel.fromJson(res);
      setState(() {
        _draft.clear();
        _selectedOrderId = created.id;
        _leftTab = 1;
        _showProductPicker = false;
      });
      await widget.onRefresh();
      await _loadStatus();

      // Auto-print production tickets & report result (auto-issued on spooler submit!)
      for (final t in created.tickets) {
        await _printAndAckTicket(t);
      }
      if (mounted && _lastPrintError == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(sw ? 'Oda imetumwa (${created.orderNumber})' : 'Order sent (${created.orderNumber})')),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _printAndAckTicket(BarStationTicketModel t) async {
    try {
      final printer = await BarBill.stationPrinter(t.stationId);
      if (printer != null) {
        await BarBill.printStationTicket(t, printer);
        await BarV2Api.recordTicketPrintResult(t.id, 'SubmittedToSpooler');
        if (mounted) setState(() { _lastPrintError = null; _lastFailedTicket = null; });
      }
    } catch (e) {
      await BarV2Api.recordTicketPrintResult(t.id, 'Failed', errorMessage: e.toString());
      if (mounted) setState(() { _lastPrintError = e.toString(); _lastFailedTicket = t; });
    }
  }

  Future<void> _showStructuredBlockDialog(String? code, String msg) async {
    final sw = widget.isSwahili;
    String title = sw ? 'Oda Imekataliwa' : 'Order Blocked';
    if (code == 'STOCK_ENTRY_IN_PROGRESS') title = sw ? 'Stock inaingizwa; subiri ikamilike' : 'Stock Entry in Progress';
    if (code == 'CASH_HANDOVER_REQUIRED') title = sw ? 'Kabidhi Pesa kwa Cashier Kwanza' : 'Cash Handover Required';
    if (code == 'DUTY_TIME_EXPIRED') title = sw ? 'Muda wa Duty Umeisha' : 'Duty Time Expired';
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w900)),
        content: Text('$msg\n\n${sw ? 'Draft yako imehifadhiwa na haijafutwa.' : 'Your draft has been preserved.'}'),
        actions: [
          if (code == 'CASH_HANDOVER_REQUIRED' && widget.onOpenHandover != null)
            OutlinedButton(
              onPressed: () { Navigator.pop(ctx); widget.onOpenHandover!(); },
              child: Text(sw ? 'Nenda Cash Handover' : 'Open Cash Handover'),
            ),
          FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK')),
        ],
      ),
    );
  }

  void _openBilling() {
    PosBillingDialog.show(
      context,
      snapshot: widget.snapshot,
      isSwahili: widget.isSwahili,
      onRefresh: widget.onRefresh,
      canApproveVoid: widget.canApproveVoid,
    );
  }

  void _payActiveOrder() {
    final order = _activeOrder;
    if (order == null) { _openBilling(); return; }
    showDialog<void>(
      context: context,
      builder: (_) => PosCashierPaymentDialog(
        order: order,
        businessUnitId: widget.snapshot.businessUnitId,
        isSwahili: widget.isSwahili,
        onSuccess: () {
          Navigator.pop(context);
          widget.onRefresh();
        },
        onNotify: (msg, {bool isError = false}) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(msg), backgroundColor: isError ? Colors.red : null),
          );
        },
      ),
    );
  }

  void _voidActiveOrder() {
    if (_leftTab == 0 && _draft.isNotEmpty) {
      setState(() => _draft.clear());
      return;
    }
    _openBilling();
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;
    final tables = _allTables;
    final useTables = tables.isNotEmpty;
    final totalItems = useTables ? tables.length : 80;
    final maxPage = (totalItems / _pageSize).ceil().clamp(1, 999) - 1;
    final page = _page.clamp(0, maxPage);
    final activeOrder = _activeOrder;
    final draftQty = _draft.fold<int>(0, (s, d) => s + d.qty);
    final draftAmt = _draft.fold<double>(0, (s, d) => s + d.qty * d.product.priceTzs);

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.f8): _sendOrder,
        const SingleActivator(LogicalKeyboardKey.f9): _payActiveOrder,
        const SingleActivator(LogicalKeyboardKey.delete): _voidActiveOrder,
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: const Color(0xFFF3F4F6),
          body: Column(
            children: [
              if (_stockLock != null)
                Container(
                  width: double.infinity,
                  color: const Color(0xFFFEF3C7),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: Row(children: [
                    const Icon(Icons.lock_clock, color: Color(0xFFB45309), size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        sw
                            ? 'Stock inaingizwa (${_stockLock!.locationName}); subiri ikamilike. Draft yako imehifadhiwa.'
                            : 'Stock entry in progress (${_stockLock!.locationName}); please wait. Your draft is preserved.',
                        style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF92400E)),
                      ),
                    ),
                    TextButton(onPressed: _loadStatus, child: const Text('Refresh')),
                  ]),
                ),
              if (_lastPrintError != null && _lastFailedTicket != null)
                Container(
                  width: double.infinity,
                  color: const Color(0xFFFEE2E2),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  child: Row(children: [
                    const Icon(Icons.print_disabled, color: Color(0xFFB91C1C), size: 18),
                    const SizedBox(width: 8),
                    Expanded(child: Text('Print failed: $_lastPrintError', style: const TextStyle(color: Color(0xFF991B1B), fontWeight: FontWeight.w700, fontSize: 12))),
                    FilledButton.tonal(onPressed: () => _printAndAckTicket(_lastFailedTicket!), child: const Text('Retry Print')),
                  ]),
                ),
              Expanded(
                child: Row(
                  children: [
                    // ─── LEFT PANEL: ORDER, TABS, ITEMS, TOTALS, ACTIONS ───
                    SizedBox(
                      width: 295,
                      child: Column(
                        children: [
                          Container(
                            height: 46,
                            color: Colors.black,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: Row(children: [
                              IconButton(
                                tooltip: sw ? 'Live View' : 'Live View',
                                onPressed: widget.onOpenLiveView,
                                icon: const Icon(Icons.bar_chart_rounded, color: Color(0xFFFACC15)),
                              ),
                              const Expanded(
                                child: Text('Sales', textAlign: TextAlign.center,
                                    style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
                              ),
                              IconButton(
                                onPressed: () { widget.onRefresh(); _loadStatus(); },
                                icon: const Icon(Icons.refresh, color: Color(0xFF60A5FA)),
                              ),
                            ]),
                          ),
                          Container(
                            width: double.infinity,
                            color: const Color(0xFFFEF9C3),
                            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
                            child: Column(children: [
                              Text(activeOrder?.waiterName ?? widget.currentUserName,
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800), overflow: TextOverflow.ellipsis),
                              Text(_selectedLabel,
                                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFF0F172A))),
                              if (_dutyPill != null)
                                Text(_dutyPill!, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF1E3A8A))),
                            ]),
                          ),
                          Row(children: [
                            Expanded(
                              child: InkWell(
                                onTap: () => setState(() => _leftTab = 0),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(vertical: 8),
                                  color: _leftTab == 0 ? const Color(0xFFDBEAFE) : const Color(0xFFE5E7EB),
                                  child: Text('NEW ORDER (${_draft.length})', textAlign: TextAlign.center,
                                      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900)),
                                ),
                              ),
                            ),
                            Expanded(
                              child: InkWell(
                                onTap: () => setState(() => _leftTab = 1),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(vertical: 8),
                                  color: _leftTab == 1 ? const Color(0xFFDBEAFE) : const Color(0xFFE5E7EB),
                                  child: Text('SENT (${activeOrder?.items.where((i) => !i.isVoided).length ?? 0})',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900)),
                                ),
                              ),
                            ),
                          ]),
                          Container(
                            color: const Color(0xFFD1D5DB),
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            child: const Row(children: [
                              Expanded(child: Text('Item', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800))),
                              SizedBox(width: 34, child: Text('Qty', textAlign: TextAlign.right, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800))),
                              SizedBox(width: 68, child: Text('Amount', textAlign: TextAlign.right, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800))),
                            ]),
                          ),
                          Expanded(
                            child: Container(
                              color: Colors.white,
                              child: _leftTab == 0
                                  ? ListView.builder(
                                      itemCount: _draft.length,
                                      itemBuilder: (_, i) {
                                        final d = _draft[i];
                                        return InkWell(
                                          onTap: () => setState(() {
                                            if (d.qty > 1) { d.qty -= 1; } else { _draft.removeAt(i); }
                                          }),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                                            child: Row(children: [
                                              Expanded(child: Text(d.product.name, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis)),
                                              SizedBox(width: 34, child: Text('${d.qty}', textAlign: TextAlign.right, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800))),
                                              SizedBox(width: 68, child: Text(BarClassic.tzs(d.qty * d.product.priceTzs), textAlign: TextAlign.right, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700))),
                                            ]),
                                          ),
                                        );
                                      },
                                    )
                                  : ListView(
                                      children: [
                                        for (final item in (activeOrder?.items.where((i) => !i.isVoided) ?? const <BarOrderLineModel>[]))
                                          Padding(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                                            child: Row(children: [
                                              Expanded(child: Text(item.itemName, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis)),
                                              SizedBox(width: 34, child: Text('${item.quantity}', textAlign: TextAlign.right, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800))),
                                              SizedBox(width: 68, child: Text(BarClassic.tzs(item.lineTotalTzs), textAlign: TextAlign.right, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700))),
                                            ]),
                                          ),
                                      ],
                                    ),
                            ),
                          ),
                          Container(
                            width: double.infinity,
                            color: const Color(0xFF064E3B),
                            padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 8),
                            child: Text(
                              _leftTab == 0
                                  ? 'QTY = $draftQty : ${BarClassic.tzs(draftAmt)}/='
                                  : 'BAL = ${BarClassic.tzs(activeOrder?.balanceDueTzs ?? 0)}/=',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Color(0xFFFDE047), fontSize: 15, fontWeight: FontWeight.w900),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(4),
                            child: Row(children: [
                              _actionBtn('VOID\nORDER\n[DEL]', const Color(0xFFDC2626), Colors.white, _voidActiveOrder),
                              const SizedBox(width: 3),
                              _actionBtn('BILLING', const Color(0xFFBE185D), Colors.white, _openBilling),
                              const SizedBox(width: 3),
                              _actionBtn('PAY\nORDER\n[F9]', const Color(0xFF60A5FA), Colors.black, _payActiveOrder),
                              const SizedBox(width: 3),
                              _actionBtn('SEND\nORDER\n[F8]', const Color(0xFFFACC15), Colors.black, _sending ? null : _sendOrder),
                            ]),
                          ),
                        ],
                      ),
                    ),
                    const VerticalDivider(width: 2),
                    // ─── CENTER/RIGHT PANEL: PAGINATION, LEGEND, GRID OR PRODUCT PICKER ───
                    Expanded(
                      child: Column(
                        children: [
                          Container(
                            height: 46,
                            color: Colors.black,
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Row(children: [
                              ElevatedButton(
                                onPressed: page > 0 ? () => setState(() => _page--) : null,
                                child: const Text('PREVIOUS', style: TextStyle(fontWeight: FontWeight.w900)),
                              ),
                              Expanded(
                                child: Text(
                                  _showProductPicker
                                      ? (sw ? 'CHAGUA BIDHAA (${_selectedCategory ?? 'ALL'})' : 'SELECT PRODUCT (${_selectedCategory ?? 'ALL'})')
                                      : 'ORDER NO / TABLE (${page + 1}/${maxPage + 1})',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(color: Color(0xFFFDE047), fontWeight: FontWeight.w900, fontSize: 15),
                                ),
                              ),
                              if (_showProductPicker)
                                TextButton(
                                  onPressed: () => setState(() => _showProductPicker = false),
                                  child: Text(sw ? 'Onyesha Meza' : 'Show Grid', style: const TextStyle(color: Colors.white)),
                                ),
                              ElevatedButton(
                                onPressed: page < maxPage ? () => setState(() => _page++) : null,
                                child: const Text('NEXT', style: TextStyle(fontWeight: FontWeight.w900)),
                              ),
                              const SizedBox(width: 6),
                              IconButton(
                                tooltip: 'Settings',
                                onPressed: widget.onOpenSettingsHub,
                                icon: const Icon(Icons.settings_rounded, color: Colors.white),
                              ),
                              IconButton(
                                tooltip: 'Sign Out',
                                onPressed: widget.onOpenSignOut,
                                icon: const Icon(Icons.power_settings_new_rounded, color: Color(0xFFFCA5A5)),
                              ),
                            ]),
                          ),
                          // Status Legend (never rely on color alone!)
                          Container(
                            width: double.infinity,
                            color: const Color(0xFFE5E7EB),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                            child: Wrap(spacing: 14, runSpacing: 2, children: [
                              _legendItem(const Color(0xFF9A3412), Icons.crop_square, sw ? 'Haina Bili (Available)' : 'Available'),
                              _legendItem(const Color(0xFF4D7C0F), Icons.receipt, sw ? 'Bili Wazi (Open/Sent)' : 'Open / Sent'),
                              _legendItem(const Color(0xFF7E22CE), Icons.payments, sw ? 'Malipo Nusu (Partial)' : 'Partial Paid'),
                            ]),
                          ),
                          Expanded(
                            child: _showProductPicker
                                ? _buildProductGrid()
                                : _buildTilesGrid(tables, useTables, page),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              // ─── BOTTOM BAR: SEARCH + COLORED HORIZONTAL CATEGORIES ───
              Container(
                height: 60,
                color: const Color(0xFFD1D5DB),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Row(
                  children: [
                    SizedBox(
                      width: 170,
                      child: TextField(
                        controller: _productSearchCtrl,
                        onChanged: (_) => setState(() => _showProductPicker = true),
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.search, size: 18),
                          hintText: sw ? 'Tafuta bidhaa...' : 'Search item...',
                          filled: true,
                          fillColor: Colors.white,
                          border: const OutlineInputBorder(),
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(vertical: 8),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _categories.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 4),
                        itemBuilder: (_, i) {
                          final cat = _categories[i];
                          final selected = _selectedCategory == cat && _showProductPicker;
                          return Material(
                            color: _catPalette[i % _catPalette.length],
                            borderRadius: BorderRadius.circular(4),
                            child: InkWell(
                              onTap: () => setState(() {
                                _selectedCategory = cat;
                                _showProductPicker = true;
                              }),
                              child: Container(
                                width: 108,
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                                decoration: BoxDecoration(
                                  border: Border.all(color: selected ? Colors.black : Colors.black54, width: selected ? 2.5 : 1),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Center(
                                  child: Text(
                                    cat,
                                    textAlign: TextAlign.center,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: Colors.black),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTilesGrid(List<VenueTableModel> tables, bool useTables, int page) {
    final activeByTable = <String, List<BarOrderModel>>{};
    for (final o in _activeOrders) {
      if (o.venueTableId != null) activeByTable.putIfAbsent(o.venueTableId!, () => []).add(o);
    }
    final start = page * _pageSize;
    final itemsCount = useTables
        ? (tables.length - start).clamp(0, _pageSize)
        : _pageSize;

    return GridView.builder(
      padding: const EdgeInsets.all(2),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 8,
        childAspectRatio: 1.55,
        crossAxisSpacing: 2,
        mainAxisSpacing: 2,
      ),
      itemCount: itemsCount,
      itemBuilder: (_, idx) {
        if (useTables) {
          final t = tables[start + idx];
          final orders = activeByTable[t.id] ?? const [];
          final total = orders.fold<double>(0, (s, o) => s + o.balanceDueTzs);
          final isPartial = orders.any((o) => o.paidAmountTzs > 0);
          final color = orders.isEmpty
              ? const Color(0xFF9A3412)
              : isPartial
                  ? const Color(0xFF7E22CE)
                  : const Color(0xFF4D7C0F);
          return InkWell(
            onTap: () => _onTileTap(table: t),
            child: Container(
              color: color,
              padding: const EdgeInsets.all(3),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (orders.isNotEmpty)
                    Text(orders.first.waiterName, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white70, fontSize: 9.5, fontWeight: FontWeight.w700)),
                  Text(t.label, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900)),
                  if (orders.isNotEmpty)
                    Text('${BarClassic.tzs(total)}TZS', style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w800)),
                ],
              ),
            ),
          );
        } else {
          final orderNo = start + idx + 1;
          final o = idx < _activeOrders.length && page == 0 ? _activeOrders[idx] : null;
          final color = o == null
              ? const Color(0xFF9A3412)
              : o.paidAmountTzs > 0
                  ? const Color(0xFF7E22CE)
                  : const Color(0xFF4D7C0F);
          return InkWell(
            onTap: () {
              if (o != null) {
                _onTileTap(order: o);
              } else {
                setState(() {
                  _selectedOrderId = null;
                  _selectedLabel = 'Order #$orderNo';
                  _leftTab = 0;
                  _showProductPicker = true;
                });
              }
            },
            child: Container(
              color: color,
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                if (o != null) Text(o.waiterName, maxLines: 1, style: const TextStyle(color: Colors.white70, fontSize: 9.5, fontWeight: FontWeight.w700)),
                Text(o?.tableOrTabLabel ?? '$orderNo', style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900)),
                if (o != null) Text('${BarClassic.tzs(o.balanceDueTzs)}TZS', style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w800)),
              ]),
            ),
          );
        }
      },
    );
  }

  Widget _buildProductGrid() {
    final products = _filteredProducts;
    return GridView.builder(
      padding: const EdgeInsets.all(6),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 5,
        childAspectRatio: 1.5,
        crossAxisSpacing: 6,
        mainAxisSpacing: 6,
      ),
      itemCount: products.length,
      itemBuilder: (_, i) {
        final p = products[i];
        return Material(
          color: Colors.white,
          elevation: 1,
          borderRadius: BorderRadius.circular(6),
          child: InkWell(
            borderRadius: BorderRadius.circular(6),
            onTap: () => _addDraftItem(p),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(p.name, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5)),
                const SizedBox(height: 4),
                Text('TZS ${BarClassic.tzs(p.priceTzs)}',
                    style: const TextStyle(color: Color(0xFF1D4F7A), fontWeight: FontWeight.w900, fontSize: 12)),
                Text('Qty: ${p.counterSealedUnits}', style: TextStyle(fontSize: 10.5, color: Colors.grey.shade700)),
              ]),
            ),
          ),
        );
      },
    );
  }

  Widget _actionBtn(String label, Color bg, Color fg, VoidCallback? onTap) => Expanded(
        child: SizedBox(
          height: 54,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: bg,
              foregroundColor: fg,
              padding: const EdgeInsets.symmetric(horizontal: 2),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
            ),
            onPressed: onTap,
            child: Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, height: 1.1)),
          ),
        ),
      );

  Widget _legendItem(Color color, IconData icon, String label) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 14, height: 14, color: color, child: Icon(icon, size: 10, color: Colors.white)),
          const SizedBox(width: 4),
          Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
        ],
      );
}
