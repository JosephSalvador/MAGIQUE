import 'package:flutter/material.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_core/core/utils/slip_file_picker.dart';
import 'package:magique_ui/magique_ui.dart';
import '../bar_ui_kit.dart';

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
            decoration: InputDecoration(labelText: sw ? 'Bei ya kununua kipande (TZS)' : 'Purchase cost per unit (TZS)')),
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
            final price = double.tryParse(cost.text);
            final salePrice = double.tryParse(selling.text);
            if (receive && (salePrice == null || !salePrice.isFinite || salePrice < 0)) {
              update(() => error = sw ? 'Kagua bei ya kuuza.' : 'Invalid selling price.'); return;
            }
            if (units == null || units <= 0 || (!receive && station == null) || (receive && (price == null || price <= 0))) {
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

  Future<void> _openReceiveSupplierModal(List<BarCatalogItem> stockItems) async {
    if (stockItems.isEmpty) return;
    if (widget.storeManager) { await _quickStock(stockItems.first, receive: true); return; }
    final sw = widget.isSwahili;
    BarCatalogItem selected = stockItems.first;
    final vendors = await ApiService.fetchFinanceVendors(businessUnitId: widget.snapshot.businessUnitId);
    if (!mounted) return;
    final vendorNames = vendors
        .map((v) => v['name']?.toString() ?? '')
        .where((n) => n.isNotEmpty)
        .toSet()
        .toList();
    if (vendorNames.isEmpty) {
      vendorNames.add('Msambazaji wa Jumla (General Supplier)');
    }
    String selectedSupplier = vendorNames.first;
    final receiptCtrl = TextEditingController();
    int crates = selected.isCrateAndUnit ? 2 : 0;
    int loose = selected.isCrateAndUnit ? 0 : 12;
    PickedSlipFile? slip;

    int step = 0;
    String? errorMsg;
    bool submitting = false;

    await MagiqueFormPanel.show<void>(
      context: context,
      width: 520,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => MagiqueStepFormScaffold(
          title: sw ? 'Pokea Mzigo (Stoo Kuu)' : 'Receive Supplier Stock',
          subtitle: sw ? 'Ingiza mzigo mpya na pakia slip/invoice' : 'Record delivery & attach slip/invoice',
          icon: Icons.local_shipping_rounded,
          steps: sw ? const ['Bidhaa & Idadi', 'Msambazaji & Slip', 'Tayari'] : const ['Item & Qty', 'Supplier & Slip', 'Done'],
          currentStep: step,
          errorMessage: errorMsg,
          isSubmitting: submitting,
          submitLabel: sw ? 'Hifadhi Mzigo' : 'Save Stock',
          onClose: () => Navigator.pop(ctx),
          onBack: () => setDlg(() {
            errorMsg = null;
            step = (step - 1).clamp(0, 2);
          }),
          onStepTap: (i) => setDlg(() => step = i),
          onNext: () {
            if (crates <= 0 && loose <= 0) {
              setDlg(() => errorMsg = sw ? 'Weka idadi ya kreti au chupa.' : 'Enter quantity.');
              return;
            }
            setDlg(() {
              errorMsg = null;
              step = 1;
            });
          },
          onSubmit: () async {
            if (selectedSupplier.trim().isEmpty) {
              setDlg(() => errorMsg = sw ? 'Chagua msambazaji.' : 'Select a supplier.');
              return;
            }
            setDlg(() {
              submitting = true;
              errorMsg = null;
            });
            final res = await ApiService.submitBarGrn(
              barProductId: selected.id,
              supplierName: selectedSupplier.trim(),
              supplierInvoiceRef: receiptCtrl.text.trim().isEmpty ? null : receiptCtrl.text.trim(),
              cratesReceived: crates,
              looseUnitsReceived: loose,
              unitCostTzs: selected.costPriceTzs,
              invoiceAttachmentName: slip?.fileName,
              invoiceAttachmentDataUrl: slip?.dataUrl,
            );
            setDlg(() => submitting = false);
            if (res['success'] == true) {
              await widget.onRefresh();
              setDlg(() => step = 2);
              widget.onNotify(sw ? 'Mzigo umehifadhiwa Stoo Kuu.' : 'Supplier stock saved.');
            } else {
              setDlg(() => errorMsg = res['error']?.toString() ?? (sw ? 'Imeshindwa' : 'Failed'));
            }
          },
          child: step == 0
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DropdownButtonFormField<BarCatalogItem>(
                      initialValue: selected,
                      decoration: InputDecoration(labelText: sw ? 'Bidhaa *' : 'Item *', border: const OutlineInputBorder()),
                      items: stockItems.map((p) => DropdownMenuItem(value: p, child: Text(p.name))).toList(),
                      onChanged: (v) {
                        if (v != null) {
                          setDlg(() {
                            selected = v;
                            crates = v.isCrateAndUnit ? 1 : 0;
                            loose = v.isCrateAndUnit ? 0 : 1;
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 14),
                    if (selected.isCrateAndUnit)
                      _FastCountBlock(
                        label: sw ? 'Kreti (x${selected.unitsPerCrate})' : 'Crates (x${selected.unitsPerCrate})',
                        value: crates,
                        presets: const [1, 2, 5, 10],
                        isSwahili: sw,
                        onChanged: (v) => setDlg(() {
                          crates = v;
                          loose = 0;
                        }),
                      )
                    else
                      _FastCountBlock(
                        label: sw ? 'Chupa (${selected.unitType})' : 'Units (${selected.unitType})',
                        value: loose,
                        presets: const [1, 6, 12, 24],
                        isSwahili: sw,
                        onChanged: (v) => setDlg(() {
                          crates = 0;
                          loose = v;
                        }),
                      ),
                  ],
                )
              : step == 1
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        DropdownButtonFormField<String>(
                          initialValue: selectedSupplier,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: sw ? 'Msambazaji (kutoka Fedha) *' : 'Supplier (from Finance) *',
                            border: const OutlineInputBorder(),
                          ),
                          items: vendorNames
                              .map((n) => DropdownMenuItem(value: n, child: Text(n, overflow: TextOverflow.ellipsis)))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setDlg(() => selectedSupplier = v);
                          },
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: receiptCtrl,
                          decoration: InputDecoration(labelText: sw ? 'Namba ya Risiti / Invoice' : 'Receipt / Invoice #', border: const OutlineInputBorder()),
                        ),
                        const SizedBox(height: 14),
                        OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await pickSupplierSlipFile();
                            if (picked != null) setDlg(() => slip = picked);
                          },
                          icon: const Icon(Icons.upload_file_outlined, size: 18),
                          label: Text(slip != null ? slip!.fileName : (sw ? 'Pakia Slip / Invoice (PDF/Picha)' : 'Attach Slip / Invoice')),
                          style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                        ),
                      ],
                    )
                  : MagiqueStepDoneView(
                      title: sw ? 'Mzigo Umepokelewa!' : 'Stock Received!',
                      summaryItems: [
                        MapEntry(sw ? 'Bidhaa' : 'Item', selected.name),
                        MapEntry(sw ? 'Msambazaji' : 'Supplier', selectedSupplier.trim()),
                        if (slip != null) MapEntry('Slip', slip!.fileName),
                      ],
                    ),
        ),
      ),
    );

    receiptCtrl.dispose();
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
                        keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Cost TZS'))),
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
            if (error != null) Text(error!, style: const TextStyle(color: Colors.red)),
          ])),
          actions: [
            TextButton(onPressed: busy ? null : () => Navigator.pop(dialog), child: const Text('Close')),
            FilledButton(onPressed: busy ? null : () async {
              final ids = quantities.keys.toList();
              if (ids.isEmpty || ids.any((id) => (int.tryParse(quantities[id]!.text) ?? 0) <= 0 ||
                  (double.tryParse(costs[id]!.text) ?? 0) <= 0)) {
                update(() => error = 'Enter valid quantities and costs.'); return;
              }
              update(() { busy = true; error = null; });
              for (final id in ids) {
                final result = await ApiService.submitBarGrn(barProductId: id, supplierName: 'General Supplier',
                  cratesReceived: 0, looseUnitsReceived: int.parse(quantities[id]!.text),
                  unitCostTzs: double.parse(costs[id]!.text));
                if (!dialog.mounted) return;
                if (result['success'] != true) {
                  update(() { busy = false; error = result['error']?.toString() ?? 'Failed'; });
                  return;
                }
                quantities.remove(id); costs.remove(id);
              }
              if (dialog.mounted) Navigator.pop(dialog);
              await widget.onRefresh();
            }, child: Text(busy ? 'Saving...' : 'Receive')),
          ],
        ),
      )));
    await widget.onRefresh();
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
    final sw = widget.isSwahili;
    final palette = BarPosPalette.of(widget.darkMode);
    final stockItems = widget.snapshot.products.toList();
    final filtered = _search.trim().isEmpty
        ? stockItems
        : stockItems.where((p) => p.name.toLowerCase().contains(_search.trim().toLowerCase())).toList();

    final pendingRequests = widget.snapshot.restockTransfers.where((r) => r.status == 'Pending').toList();
    final incomingDeliveries = widget.snapshot.restockTransfers.where((r) => r.status == 'Dispatched').toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                sw ? 'Stoo & Maombi ya Kaunta' : 'Stock & Counter Requests',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: palette.ink),
              ),
            ),
            if ((widget.canApproveAndMove && pendingRequests.isNotEmpty) || incomingDeliveries.isNotEmpty)
              IconButton(tooltip: 'Requests', onPressed: () => _showRequests(widget.canApproveAndMove ? pendingRequests : [], incomingDeliveries), icon: Badge(label: Text(((widget.canApproveAndMove ? pendingRequests.length : 0) + incomingDeliveries.length).toString()), child: const Icon(Icons.notifications_outlined))),
            if (widget.canApproveAndMove)
              IconButton(tooltip: 'Receive multiple', onPressed: _receiveBatch, icon: const Icon(Icons.playlist_add)),
            if (widget.storeManager)
              IconButton(tooltip: 'New product', onPressed: _addProduct, icon: const Icon(Icons.add_box_outlined)),
            if (widget.canApproveAndMove)
              ElevatedButton.icon(
                onPressed: () => _openReceiveSupplierModal(stockItems),
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryBlue, foregroundColor: Colors.white),
                icon: const Icon(Icons.local_shipping_outlined, size: 16),
                label: Text(sw ? 'Pokea Mzigo' : 'Receive Stock', style: const TextStyle(fontSize: 12)),
              ),
          ],
        ),
        const SizedBox(height: 12),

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
        for (final p in filtered)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: AppRadius.radiusMd,
              border: Border.all(color: palette.border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.name, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: palette.ink)),
                      Text(
                        '${sw ? 'Stoo' : 'Store'}: ${p.mainStoreFormatted} · ${sw ? 'Kaunta' : 'Counter'}: ${p.counterStockFormatted}',
                        style: TextStyle(fontSize: 11.5, color: p.needsRestock ? TrafficLightTone.red.foreground : palette.muted),
                      ),
                    ],
                  ),
                ),
                if (widget.storeManager) IconButton(tooltip: sw ? 'Ondoa stoo' : 'Remove stock',
                  onPressed: () => _removeStock(p), icon: const Icon(Icons.remove_circle_outline)),
                if (widget.storeManager) IconButton(tooltip: sw ? 'Badili bei' : 'Edit price',
                  onPressed: () => _editStorePrice(p), icon: const Icon(Icons.edit_outlined, size: 18)),
                ElevatedButton(
                  onPressed: () => _requestForCounter(p),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: p.needsRestock ? AppColors.primaryBlue : palette.subtleSurface,
                    foregroundColor: p.needsRestock ? Colors.white : palette.ink,
                    elevation: 0,
                  ),
                  child: Text(widget.storeManager ? (sw ? 'Peleka Kaunta' : 'Send to Counter') : (sw ? 'Omba' : 'Request'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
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
