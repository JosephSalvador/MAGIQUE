import 'dart:math';
import 'stock_manager_workspace.dart';
import 'package:flutter/material.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_core/core/utils/slip_file_picker.dart';
import 'package:magique_ui/magique_ui.dart';
import '../bar_ui_kit.dart';
import 'pos_reports.dart';

/// Fast Counter-to-Store Stock Request & Manager Approve/Move Stock view for Magique POS.
/// Lets Counter staff request drinks in 1 tap, and Store/Bar Managers approve & move stock
/// or receive supplier stock with slip upload right inside Magique POS.
class PosStockRestockView extends StatefulWidget {
  final BarWorkspaceSnapshot snapshot;
  final bool isSwahili;
  final bool canApproveAndMove;
  final bool darkMode;
  final bool storeManager;
  final Future<void> Function() onRefresh;
  final void Function(String message, {bool isError}) onNotify;

  const PosStockRestockView({
    super.key,
    required this.snapshot,
    required this.isSwahili,
    required this.canApproveAndMove,
    required this.darkMode,
    this.storeManager = false,
    required this.onRefresh,
    required this.onNotify,
  });

  @override
  State<PosStockRestockView> createState() => _PosStockRestockViewState();
}

class _PosStockRestockViewState extends State<PosStockRestockView> {
  String _search = '';
  String? _category;

  Future<void> _requestForCounter(BarCatalogItem item) async {
    final sw = widget.isSwahili;
    final stationId = item.defaultStationId ??
        (widget.snapshot.stations.isNotEmpty ? widget.snapshot.stations.first.id : null);
    if (stationId == null) return;

    int qty = item.isCrateAndUnit ? item.unitsPerCrate : 6;
    final presets = item.isCrateAndUnit && item.unitsPerCrate > 1
        ? [item.unitsPerCrate, item.unitsPerCrate * 2]
        : [6, 12, 24];

    if (widget.storeManager) {
      await _quickStock(item);
      return;
    }
    int step = 0;
    String? errorMsg;
    bool submitting = false;

    await MagiqueFormPanel.show<void>(
      context: context,
      width: 480,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => MagiqueStepFormScaffold(
          title: sw ? 'Omba Kinywaji · ${item.name}' : 'Request Stock · ${item.name}',
          subtitle: sw ? 'Ombi litaenda moja kwa moja kwa Meneja wa Stoo' : 'Sent directly to Store Manager',
          icon: Icons.move_to_inbox_rounded,
          steps: sw ? const ['Idadi', 'Thibitisha', 'Tayari'] : const ['Quantity', 'Confirm', 'Done'],
          currentStep: step,
          errorMessage: errorMsg,
          isSubmitting: submitting,
          submitLabel: sw ? 'Tuma Ombi' : 'Send Request',
          onClose: () => Navigator.pop(ctx),
          onBack: () => setDlg(() {
            errorMsg = null;
            step = (step - 1).clamp(0, 2);
          }),
          onStepTap: (i) => setDlg(() => step = i),
          onNext: () => setDlg(() => step = 1),
          onSubmit: () async {
            setDlg(() {
              submitting = true;
              errorMsg = null;
            });
            final res = await ApiService.createBarRestockRequest(
              barStationId: stationId,
              barProductId: item.id,
              requestedUnits: qty,
            );
            setDlg(() => submitting = false);
            if (res['success'] == true) {
              await widget.onRefresh();
              setDlg(() => step = 2);
              widget.onNotify(sw ? 'Ombi limetumwa kwa Meneja wa Stoo.' : 'Request sent to Store Manager.');
            } else {
              setDlg(() => errorMsg = res['error']?.toString() ?? (sw ? 'Imeshindwa' : 'Failed'));
            }
          },
          child: step == 0
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _FastCountBlock(
                      label: sw ? 'Idadi ya Kuleta Kaunta' : 'Qty for Counter',
                      value: qty,
                      presets: presets,
                      isSwahili: sw,
                      onChanged: (v) => setDlg(() => qty = v),
                    ),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryBlue.withOpacity(0.1),
                        foregroundColor: AppColors.primaryBlue,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      onPressed: () {
                        setDlg(() {
                          // Smart Auto-Fill: Fill to 2x minReorderPoint
                          final shortage = (item.minReorderPoint * 2) - item.counterSealedUnits;
                          qty = shortage > 0 ? shortage : 1;
                        });
                      },
                      icon: const Icon(Icons.auto_awesome),
                      label: Text(sw ? 'Jaza Kaunta Moja kwa Moja' : 'Auto-Fill Counter to Target'),
                    ),
                  ],
                )
              : step == 1
                  ? Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('${sw ? "Bidhaa" : "Item"}: ${item.name}', style: const TextStyle(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 6),
                          Text('${sw ? "Idadi" : "Quantity"}: $qty ${item.unitType}'),
                        ],
                      ),
                    )
                  : MagiqueStepDoneView(
                      title: sw ? 'Ombi Limetumwa!' : 'Request Sent!',
                      summaryItems: [
                        MapEntry(sw ? 'Bidhaa' : 'Item', item.name),
                        MapEntry(sw ? 'Idadi' : 'Quantity', '$qty ${item.unitType}'),
                      ],
                    ),
        ),
      ),
    );
  }

  Future<void> _approveAndMove(BarRestockModel transfer) async {
    final sw = widget.isSwahili;
    final pin = widget.storeManager ? '' : await BarClassic.promptPin(
      context,
      title: sw ? 'Idhinisha & Hamisha Stoo' : 'Approve & Move Stock',
      subtitle: '${transfer.productName} (${transfer.requestedUnits} → ${transfer.stationName})',
      isSwahili: sw,
    );
    if (pin == null || !mounted) return;
    final res = await ApiService.fulfillBarRestock(
      transferId: transfer.id,
      issuedUnits: transfer.requestedUnits,
      emptyBottlesReturned: 0,
      pin: pin,
    );
    if (res['success'] == true) {
      await widget.onRefresh();
      widget.onNotify(sw ? 'Mzigo umehamishwa kwenda ${transfer.stationName}.' : 'Stock moved to ${transfer.stationName}.');
    } else {
      widget.onNotify(res['error']?.toString() ?? (sw ? 'Imeshindwa' : 'Failed'), isError: true);
    }
  }

  Future<void> _confirmCounterReceipt(BarRestockModel transfer) async {
    final sw = widget.isSwahili;
    final pin = await BarClassic.promptPin(
      context,
      title: sw ? 'Pokea Kaunta' : 'Confirm Counter Receipt',
      subtitle: '${transfer.productName} (${transfer.issuedUnits} → ${transfer.stationName})',
      isSwahili: sw,
    );
    if (pin == null || !mounted) return;
    final res = await ApiService.confirmBarRestockReceipt(
      transferId: transfer.id,
      pin: pin,
    );
    if (res['success'] == true) {
      await widget.onRefresh();
      widget.onNotify(sw ? 'Mzigo umepokelewa kaunta.' : 'Received at counter.');
    } else {
      widget.onNotify(res['error']?.toString() ?? (sw ? 'Imeshindwa' : 'Failed'), isError: true);
    }
  }

  Future<void> _quickStock(BarCatalogItem initial, {bool receive = false}) async {
    final sw = widget.isSwahili;
    var product = initial;
    var station = widget.snapshot.stations.any((s) => s.id == product.defaultStationId)
        ? product.defaultStationId : widget.snapshot.stations.firstOrNull?.id;
    final quantity = TextEditingController(text: '24');
    final cost = TextEditingController(text: initial.costPriceTzs.toStringAsFixed(0));
    final selling = TextEditingController(text: initial.priceTzs.toStringAsFixed(0));
    PickedSlipFile? attachment;
    String? error;
    bool busy = false;
    await showDialog<void>(context: context, barrierDismissible: false, builder: (dialog) => StatefulBuilder(
      builder: (dialog, update) => AlertDialog(
        title: Text(receive ? (sw ? 'Pokea Stoo Kuu' : 'Receive Main Store Stock') : (sw ? 'Peleka Kaunta' : 'Send to Counter')),
        content: SizedBox(width: 380, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<String>(initialValue: product.id, isExpanded: true,
            items: widget.snapshot.products.map((p) => DropdownMenuItem(value: p.id, child: Text(p.name, overflow: TextOverflow.ellipsis))).toList(),
            onChanged: busy ? null : (id) => update(() {
              product = widget.snapshot.products.firstWhere((p) => p.id == id);
              cost.text = product.costPriceTzs.toStringAsFixed(0);
              selling.text = product.priceTzs.toStringAsFixed(0);
            })),
          if (!receive) DropdownButtonFormField<String>(initialValue: station, isExpanded: true,
            decoration: InputDecoration(labelText: sw ? 'Kaunta' : 'Counter'),
            items: widget.snapshot.stations.map((s) => DropdownMenuItem(value: s.id, child: Text(s.name))).toList(),
            onChanged: busy ? null : (id) => update(() => station = id)),
          TextField(controller: quantity, enabled: !busy, keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: sw ? 'Idadi ya vipande' : 'Units')),
          if (receive) TextField(controller: cost, enabled: !busy, keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: sw ? 'Bei ya kununua kipande (hiari)' : 'Purchase cost per unit (optional)', hintText: '0')),
          if (receive) TextField(controller: selling, enabled: !busy, keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: sw ? 'Bei ya kuuza (TZS)' : 'Selling price (TZS)')),
          if (receive) TextButton.icon(onPressed: busy ? null : () async {
            final picked = await pickSupplierSlipFile();
            if (picked != null && dialog.mounted) update(() => attachment = picked);
          }, icon: const Icon(Icons.attach_file), label: Text(attachment?.fileName ??
            (sw ? 'Ambatisha risiti (hiari)' : 'Attach receipt (optional)'))),
          if (error != null) Text(error!, style: const TextStyle(color: Colors.red)),
        ]))),
        actions: [TextButton(onPressed: busy ? null : () => Navigator.pop(dialog), child: Text(sw ? 'Funga' : 'Close')),
          FilledButton(onPressed: busy ? null : () async {
            final units = int.tryParse(quantity.text);
            final rawCost = cost.text.trim();
            final price = rawCost.isEmpty ? 0.0 : double.tryParse(rawCost);
            final salePrice = double.tryParse(selling.text);
            if (receive && (salePrice == null || !salePrice.isFinite || salePrice < 0)) {
              update(() => error = sw ? 'Kagua bei ya kuuza.' : 'Invalid selling price.'); return;
            }
            if (units == null || units <= 0 || (!receive && station == null) || (receive && (price == null || !price.isFinite || price < 0))) {
              update(() => error = sw ? 'Kagua idadi na bei.' : 'Check quantity and cost.'); return;
            }
            update(() { busy = true; error = null; });
            try {
              Map<String,dynamic> result;
              if (receive) {
                if (salePrice != product.priceTzs && !await ApiService.setStorePrice(product.id, salePrice!)) {
                  update(() { busy = false; error = sw ? 'Bei haijahifadhiwa.' : 'Price could not be saved.'; }); return;
                }
                result = await ApiService.submitBarGrn(barProductId: product.id, supplierName: 'General Supplier',
                  cratesReceived: 0, looseUnitsReceived: units, unitCostTzs: price!,
                  invoiceAttachmentName: attachment?.fileName, invoiceAttachmentDataUrl: attachment?.dataUrl);
              } else {
                result = await ApiService.createBarRestockRequest(barStationId: station!, barProductId: product.id, requestedUnits: units);
                if (result['success'] == true) {
                  result = await ApiService.fulfillBarRestock(transferId: (result['data'] as Map)['id'].toString(), issuedUnits: units, emptyBottlesReturned: 0);
                }
              }
              if (!dialog.mounted) return;
              if (result['success'] == true) {
                Navigator.pop(dialog);
                await widget.onRefresh();
                widget.onNotify(sw ? 'Stock imehifadhiwa.' : 'Stock saved.');
              } else { update(() { busy = false; error = result['error']?.toString() ?? 'Failed'; }); }
            } catch (_) { if (dialog.mounted) update(() { busy = false; error = sw ? 'Imeshindwa. Kagua mtandao.' : 'Failed. Check connection.'; }); }
          }, child: Text(busy ? (sw ? 'Inahifadhi...' : 'Saving...') : (sw ? 'Hifadhi' : 'Save')))],
      ),
    ));
  }

  Future<void> _editStorePrice(BarCatalogItem product) async {
    final sw = widget.isSwahili;
    final controller = TextEditingController(text: product.priceTzs.toStringAsFixed(0));
    String? error;
    bool busy = false;
    await showDialog<void>(context: context, barrierDismissible: false, builder: (dialog) => StatefulBuilder(
      builder: (dialog, update) => AlertDialog(title: Text(sw ? 'Badili bei · ${product.name}' : 'Edit price · ${product.name}'),
        content: TextField(controller: controller, enabled: !busy, keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: 'TZS', errorText: error)),
        actions: [TextButton(onPressed: busy ? null : () => Navigator.pop(dialog), child: Text(sw ? 'Funga' : 'Close')),
          FilledButton(onPressed: busy ? null : () async {
            final price = double.tryParse(controller.text);
            if (price == null || !price.isFinite || price < 0) { update(() => error = sw ? 'Bei si sahihi' : 'Invalid price'); return; }
            update(() { busy = true; error = null; });
            try {
              final saved = await ApiService.setStorePrice(product.id, price);
              if (!dialog.mounted) return;
              if (!saved) { update(() { busy = false; error = sw ? 'Imeshindwa kuhifadhi' : 'Could not save'; }); return; }
              Navigator.pop(dialog);
              await widget.onRefresh();
            } catch (_) { if (dialog.mounted) update(() { busy = false; error = sw ? 'Kagua mtandao' : 'Check connection'; }); }
          }, child: Text(sw ? 'Hifadhi' : 'Save'))],
      )));
    controller.dispose();
  }

  Future<void> _addProduct() async {
    final unit = widget.snapshot.businessUnitId;
    if (unit == null) return;
    final name = TextEditingController();
    final price = TextEditingController();
    final categories = widget.snapshot.products.map((p) => p.category).where((c) => c.isNotEmpty).toSet().toList()..sort();
    String category = categories.isEmpty ? 'Other' : categories.first;
    String? station;
    String? error;
    bool busy = false;
    await showDialog<void>(context: context, barrierDismissible: false, builder: (dialog) => StatefulBuilder(
      builder: (dialog, update) => AlertDialog(title: Text(widget.isSwahili ? 'Bidhaa mpya' : 'New product'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, decoration: const InputDecoration(labelText: 'Name')),
          TextField(controller: price, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Selling price TZS')),
          DropdownButtonFormField<String>(initialValue: category, decoration: const InputDecoration(labelText: 'Category'),
            items: (categories.isEmpty ? ['Other'] : categories).map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
            onChanged: (v) => update(() => category = v ?? category)),
          DropdownButtonFormField<String>(initialValue: station, decoration: const InputDecoration(labelText: 'Counter / Station'),
            items: widget.snapshot.stations.map((s) => DropdownMenuItem(value: s.id, child: Text(s.name))).toList(),
            onChanged: (v) => update(() => station = v)),
          if (error != null) Text(error!, style: const TextStyle(color: Colors.red)),
        ])),
        actions: [TextButton(onPressed: busy ? null : () => Navigator.pop(dialog), child: const Text('Close')),
          FilledButton(onPressed: busy ? null : () async {
            final amount = double.tryParse(price.text);
            if (name.text.trim().isEmpty || amount == null || !amount.isFinite || amount < 0 || station == null) {
              update(() => error = 'Enter name, price and counter.'); return;
            }
            update(() { busy = true; error = null; });
            final result = await ApiService.createBarProduct(businessUnitId: unit,
              code: 'POS-${DateTime.now().microsecondsSinceEpoch}', name: name.text, category: category,
              unitType: 'BTL', volumeMl: 750, priceTzs: amount, defaultStationId: station);
            if (!dialog.mounted) return;
            if (result['success'] == true) { Navigator.pop(dialog); await widget.onRefresh(); }
            else { update(() { busy = false; error = result['error']?.toString() ?? 'Failed'; }); }
          }, child: const Text('Save'))],
      )));
  }

  Future<void> _removeStock(BarCatalogItem product) async {
    final sw = widget.isSwahili;
    final qty = TextEditingController();
    final reason = TextEditingController();
    final confirmed = await showDialog<bool>(context: context, builder: (dialog) => AlertDialog(
      title: Text(sw ? 'Ondoa stoo · ${product.name}' : 'Remove stock · ${product.name}'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: qty, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Units')),
        TextField(controller: reason, decoration: InputDecoration(labelText: sw ? 'Sababu' : 'Reason')),
      ]),
      actions: [TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Close')),
        FilledButton(onPressed: () {
          if ((int.tryParse(qty.text) ?? 0) > 0 && reason.text.trim().isNotEmpty) Navigator.pop(dialog, true);
        }, child: Text(sw ? 'Ondoa' : 'Remove'))],
    ));
    if (!mounted || confirmed != true) return;
    final pin = await BarClassic.promptPin(context, title: sw ? 'Thibitisha kuondoa' : 'Confirm removal',
      subtitle: product.name, isSwahili: sw);
    if (pin == null || !mounted) return;
    final result = await ApiService.adjustStoreStock(product.id, -int.parse(qty.text), reason.text.trim(), pin);
    widget.onNotify(result['success'] == true ? (sw ? 'Stoo imesasishwa' : 'Stock updated') :
      result['error'].toString(), isError: result['success'] != true);
    await widget.onRefresh();
  }

  Future<void> _receiveBatch() async {
    PickedSlipFile? attachment;
    final quantities = <String, TextEditingController>{};
    final costs = <String, TextEditingController>{};
    String search = '';
    String? error;
    bool busy = false;
    final products = widget.snapshot.products;
    await showDialog<void>(context: context, barrierDismissible: false,
      builder: (dialog) => StatefulBuilder(builder: (dialog, update) => PopScope(
        canPop: !busy,
        child: AlertDialog(
          title: Text(widget.isSwahili ? 'Pokea bidhaa nyingi' : 'Receive multiple products'),
          content: SizedBox(width: 480, height: 420, child: Column(children: [
            TextField(enabled: !busy, decoration: InputDecoration(
              hintText: widget.isSwahili ? 'Tafuta bidhaa' : 'Search products'),
              onChanged: (v) => update(() => search = v.toLowerCase())),
            Expanded(child: ListView(children: [
              for (final p in products.where((p) => p.name.toLowerCase().contains(search) || quantities.containsKey(p.id)))
                if (quantities.containsKey(p.id))
                  Column(children: [
                    Text(p.name),
                    Row(children: [
                      Expanded(child: TextField(controller: quantities[p.id], enabled: !busy,
                        keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Units'))),
                      Expanded(child: TextField(controller: costs[p.id], enabled: !busy,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(labelText: widget.isSwahili ? 'Bei ya kipande (hiari)' : 'Cost TZS (optional)', hintText: '0'))),
                      IconButton(onPressed: busy ? null : () => update(() {
                        quantities.remove(p.id); costs.remove(p.id);
                      }), icon: const Icon(Icons.delete_outline)),
                    ]),
                  ])
                else ListTile(title: Text(p.name), trailing: IconButton(
                  onPressed: busy ? null : () => update(() {
                    quantities[p.id] = TextEditingController(text: '1');
                    costs[p.id] = TextEditingController(text: p.costPriceTzs.toStringAsFixed(0));
                  }), icon: const Icon(Icons.add))),
            ])),
            TextButton.icon(onPressed: busy ? null : () async {
              final picked = await pickSupplierSlipFile();
              if (picked != null && dialog.mounted) update(() => attachment = picked);
            }, icon: const Icon(Icons.attach_file), label: Text(attachment?.fileName ??
              (widget.isSwahili ? 'Ambatisha risiti (hiari)' : 'Attach receipt (optional)'))),
            if (error != null) Text(error!, style: const TextStyle(color: Colors.red)),
          ])),
          actions: [
            TextButton(onPressed: busy ? null : () => Navigator.pop(dialog), child: const Text('Close')),
            FilledButton(onPressed: busy ? null : () async {
              final ids = quantities.keys.toList();
              if (ids.isEmpty || ids.any((id) {
                final raw = costs[id]!.text.trim();
                final parsed = raw.isEmpty ? 0.0 : double.tryParse(raw);
                return (int.tryParse(quantities[id]!.text) ?? 0) <= 0 || parsed == null || !parsed.isFinite || parsed < 0;
              })) {
                update(() => error = widget.isSwahili ? 'Kagua idadi na bei.' : 'Enter valid quantities and costs.'); return;
              }
              update(() { busy = true; error = null; });
              final result = await ApiService.submitBarGrnBatch([
                for (final id in ids) {
                  'barProductId': id, 'supplierName': 'General Supplier', 'cratesReceived': 0,
                  'looseUnitsReceived': int.parse(quantities[id]!.text),
                  'unitCostTzs': double.tryParse(costs[id]!.text.trim()) ?? 0,
                  if (id == ids.first && attachment != null) 'invoiceAttachmentName': attachment!.fileName,
                  if (id == ids.first && attachment != null) 'invoiceAttachmentDataUrl': attachment!.dataUrl,
                },
              ]);
              if (!dialog.mounted) return;
              if (result['success'] != true) {
                update(() { busy = false; error = result['error']?.toString() ?? 'Failed'; });
                return;
              }
              if (dialog.mounted) Navigator.pop(dialog);
              await widget.onRefresh();
            }, child: Text(busy ? 'Saving...' : 'Receive')),
          ],
        ),
      )));
    await widget.onRefresh();
  }

  Future<void> _issueBatch() async {
    final sw = widget.isSwahili;
    final quantity = <String, TextEditingController>{};
    String? station, error;
    String query = '';
    bool busy = false;
    final random = Random.secure();
    final requestId = [8,4,4,4,12].map((n) => List.generate(n, (_) => random.nextInt(16).toRadixString(16)).join()).join('-');
    await showDialog<void>(context: context, barrierDismissible: false, builder: (dialog) => StatefulBuilder(
      builder: (ctx, update) => PopScope(canPop: !busy, child: AlertDialog(
        title: Text(sw ? 'Toa bidhaa nyingi' : 'Issue multiple products'),
        content: SizedBox(width: 620, height: 460, child: Column(children: [
          DropdownButtonFormField<String>(isExpanded: true, initialValue: station,
            decoration: InputDecoration(labelText: sw ? 'Eneo linalopokea' : 'Destination'),
            items: [for (final s in widget.snapshot.stations) DropdownMenuItem(value: s.id, child: Text(s.name))],
            onChanged: busy ? null : (v) => update(() => station = v)),
          TextField(enabled: !busy, decoration: InputDecoration(prefixIcon: const Icon(Icons.search),
            hintText: sw ? 'Tafuta bidhaa' : 'Search products'), onChanged: (v) => update(() => query = v.toLowerCase())),
          Expanded(child: ListView(children: [
            for (final p in widget.snapshot.products.where((p) => p.name.toLowerCase().contains(query) || quantity.containsKey(p.id)))
              ListTile(title: Text(p.name), subtitle: Text(p.mainStoreFormatted),
                trailing: quantity.containsKey(p.id) ? SizedBox(width: 150, child: Row(children: [
                  Expanded(child: TextField(controller: quantity[p.id], enabled: !busy,
                    keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Units'))),
                  IconButton(onPressed: busy ? null : () => update(() => quantity.remove(p.id)), icon: const Icon(Icons.close)),
                ])) : IconButton(onPressed: busy ? null : () => update(() =>
                  quantity[p.id] = TextEditingController(text: '1')), icon: const Icon(Icons.add_circle_outline))),
          ])),
          Text(sw ? 'Bidhaa ${quantity.length} zimechaguliwa' : '${quantity.length} products selected'),
          if (error != null) Text(error!, style: const TextStyle(color: Colors.red)),
          if (busy) const LinearProgressIndicator(),
        ])),
        actions: [
          TextButton(onPressed: busy ? null : () => Navigator.pop(dialog), child: Text(sw ? 'Funga' : 'Close')),
          FilledButton(onPressed: busy ? null : () async {
            if (station == null || quantity.isEmpty || quantity.values.any((c) => (int.tryParse(c.text) ?? 0) <= 0)) {
              update(() => error = sw ? 'Chagua eneo na idadi sahihi.' : 'Choose destination and valid quantities.'); return;
            }
            String? pin;
            if (!widget.storeManager) {
              pin = await BarClassic.promptPin(ctx, title: sw ? 'Thibitisha' : 'Confirm', subtitle: 'PIN', isSwahili: sw);
              if (pin == null || !ctx.mounted) return;
            }
            update(() { busy = true; error = null; });
            final result = await ApiService.issueBarStockBatch({'requestId': requestId, 'stationId': station, 'pin': pin,
              'lines': [for (final e in quantity.entries) {'productId': e.key, 'units': int.parse(e.value.text)}]});
            if (!ctx.mounted) return;
            if (result['success'] == true) {
              Navigator.pop(dialog);
              await widget.onRefresh();
              widget.onNotify(sw ? 'Mzigo wote umetolewa.' : 'All stock issued.');
            } else { update(() { busy = false; error = result['error']?.toString() ?? 'Failed'; }); }
          }, child: Text(sw ? 'TOA MZIGO WOTE' : 'ISSUE ALL')),
        ],
      ))));
  }

  void _showRequests(List<dynamic> pending, List<dynamic> incoming) {
    showDialog<void>(context: context, builder: (dialog) => AlertDialog(
      title: Text(widget.isSwahili ? 'Maombi ya kaunta' : 'Counter requests'),
      content: SizedBox(width: 400, child: ListView(shrinkWrap: true, children: [
        for (final r in pending)
          ListTile(title: Text('${r.productName} · ${r.requestedUnits} → ${r.stationName}'),
            trailing: IconButton(icon: const Icon(Icons.check), onPressed: () {
              Navigator.pop(dialog); _approveAndMove(r);
            })),
        for (final r in incoming)
          ListTile(title: Text('${r.productName} · ${r.issuedUnits} → ${r.stationName}'),
            trailing: IconButton(icon: const Icon(Icons.check), onPressed: () {
              Navigator.pop(dialog); _confirmCounterReceipt(r);
            })),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('Close'))],
    ));
  }

  @override
  Widget build(BuildContext context) {
    if(widget.storeManager) return StockManagerWorkspace(snapshot:widget.snapshot,sw:widget.isSwahili,
      transferPinRequired: widget.canApproveAndMove,
      canApproveStock: widget.canApproveAndMove,
      refresh:widget.onRefresh,notify:widget.onNotify);
    final sw = widget.isSwahili;
    final palette = BarPosPalette.of(widget.darkMode);
    final stockItems = widget.snapshot.products.toList();
    final categoryItems = stockItems.where((p) => _category == null || p.category == _category).toList();
    final filtered = _search.trim().isEmpty
        ? categoryItems
        : categoryItems.where((p) => p.name.toLowerCase().contains(_search.trim().toLowerCase())).toList();

    final pendingRequests = widget.snapshot.restockTransfers.where((r) => r.status == 'Pending').toList();
    final incomingDeliveries = widget.snapshot.restockTransfers.where((r) => r.status == 'Dispatched').toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                sw ? 'Usimamizi wa Stoo' : 'Stock Management',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: palette.ink),
              ),
            ),
            if ((widget.canApproveAndMove && pendingRequests.isNotEmpty) || incomingDeliveries.isNotEmpty)
              IconButton(tooltip: 'Requests', onPressed: () => _showRequests(widget.canApproveAndMove ? pendingRequests : [], incomingDeliveries), icon: Badge(label: Text(((widget.canApproveAndMove ? pendingRequests.length : 0) + incomingDeliveries.length).toString()), child: const Icon(Icons.notifications_outlined))),
            if (widget.canApproveAndMove && !widget.storeManager) PosReports(snapshot: widget.snapshot, sw: sw, stock: true),
            if (widget.storeManager)
              IconButton(tooltip: 'New product', onPressed: _addProduct, icon: const Icon(Icons.add_box_outlined)),
            if (widget.canApproveAndMove && !widget.storeManager)
              ElevatedButton.icon(
                onPressed: _receiveBatch,
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryBlue, foregroundColor: Colors.white),
                icon: const Icon(Icons.local_shipping_outlined, size: 16),
                label: Text(sw ? 'Pokea Mzigo' : 'Receive Stock', style: const TextStyle(fontSize: 12)),
              ),
          ],
        ),
        const SizedBox(height: 12),

        if (widget.storeManager) Padding(padding: const EdgeInsets.only(bottom: 14),
          child: Wrap(spacing: 10, runSpacing: 10, children: [
            FilledButton.icon(onPressed: _receiveBatch, icon: const Icon(Icons.add_box_outlined),
              label: Text(sw ? 'Pokea Stoo Kuu' : 'Receive Stock')),
            OutlinedButton.icon(onPressed: _issueBatch, icon: const Icon(Icons.swap_horiz),
              label: Text(sw ? 'Toa Mzigo' : 'Issue Stock')),
            PosReports(snapshot: widget.snapshot, sw: sw, stock: true),
          ])),
        SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
          for (final category in <String?>[null, ...stockItems.map((p) => p.category).toSet()])
            Padding(padding: const EdgeInsets.only(right: 8, bottom: 12), child: ChoiceChip(
              label: Padding(padding: const EdgeInsets.all(8), child: Text(category ?? (sw ? 'Zote' : 'All'))),
              selected: _category == category, onSelected: (_) => setState(() => _category = category))),
        ])),
        TextField(
          onChanged: (v) => setState(() => _search = v),
          decoration: InputDecoration(
            hintText: sw ? 'Tafuta kinywaji...' : 'Search item...',
            prefixIcon: const Icon(Icons.search_rounded, size: 18),
            isDense: true,
            border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
          ),
        ),
        const SizedBox(height: 10),
        MagiqueDataTable<BarCatalogItem>(
          items: filtered, itemId: (p) => p.id, title: sw ? 'Salio la Stoo' : 'Stock Balances',
          searchMatcher: (p, q) => '${p.name} ${p.code} ${p.category}'.toLowerCase().contains(q.toLowerCase()),
          isSwahili: sw, initialPageSize: 10, availablePageSizes: const [10,25,50],
          columns: [
            MagiqueTableColumn<BarCatalogItem>(id: 'name', label: sw ? 'BIDHAA' : 'PRODUCT',
              cellBuilder: (_, p) => Text(p.name)),
            MagiqueTableColumn<BarCatalogItem>(id: 'category', label: sw ? 'KUNDI' : 'CATEGORY',
              cellBuilder: (_, p) => Text(p.category)),
            MagiqueTableColumn<BarCatalogItem>(id: 'main', label: sw ? 'STOO KUU' : 'MAIN STORE',
              cellBuilder: (_, p) => Text(p.mainStoreFormatted)),
            MagiqueTableColumn<BarCatalogItem>(id: 'counter', label: sw ? 'KAUNTA' : 'COUNTER',
              cellBuilder: (_, p) => Text(p.counterStockFormatted)),
            MagiqueTableColumn<BarCatalogItem>(id: 'action', label: sw ? 'HATUA' : 'ACTION', isActionColumn: true,
              cellBuilder: (_, p) => Row(mainAxisSize: MainAxisSize.min, children: [
                if (widget.storeManager) IconButton(tooltip: sw ? 'Bei' : 'Price', onPressed: () => _editStorePrice(p),
                  icon: const Icon(Icons.edit_outlined)),
                if (widget.storeManager) IconButton(tooltip: sw ? 'Ondoa stoo' : 'Remove stock',
                  onPressed: () => _removeStock(p), icon: const Icon(Icons.remove_circle_outline)),
                IconButton(tooltip: sw ? 'Toa' : 'Issue', onPressed: () => _requestForCounter(p),
                  icon: const Icon(Icons.arrow_forward)),
              ])),
          ]),

      ],
    );
  }
}
class _FastCountBlock extends StatelessWidget {
  final int value;
  final List<int> presets;
  final String label;
  final bool isSwahili;
  final ValueChanged<int> onChanged;

  const _FastCountBlock({
    required this.value,
    required this.presets,
    required this.label,
    required this.isSwahili,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borderLight),
        boxShadow: const [
          BoxShadow(
            color: Color(0x08000000),
            blurRadius: 4,
            offset: Offset(0, 2),
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              Text(
                value.toString(),
                style: const TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w900,
                  color: AppColors.primaryBlue,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in presets)
                InkWell(
                  onTap: () => onChanged(value + p),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: AppColors.primaryBlue.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.primaryBlue.withOpacity(0.3)),
                    ),
                    child: Text(
                      '+$p',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primaryBlue,
                      ),
                    ),
                  ),
                ),
              InkWell(
                onTap: () => onChanged(0),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.red.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.red.withOpacity(0.3)),
                  ),
                  child: Text(
                    isSwahili ? 'Futa' : 'Clear',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.red,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
