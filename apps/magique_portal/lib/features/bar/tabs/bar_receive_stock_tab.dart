import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:magique_bar_ui/magique_bar_ui.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_core/core/utils/slip_file_picker.dart';
import 'package:magique_ui/magique_ui.dart';

/// Dedicated Table-First Stock Receiving Screen (`Pokea Mzigo`).
/// - Main screen: Clean `MagiqueDataTable` of received deliveries & attached slips.
/// - Receive action: Opens Step-by-Step Right Side Panel with Finance Suppliers dropdown
///   (`finance.vendors` + universal `Msambazaji wa Jumla`) and Loyverse PO-style Search & Add
///   so staff only add the 1-5 items actually delivered on the truck.
class BarReceiveStockTab extends StatefulWidget {
  final BarWorkspaceSnapshot snapshot;
  final String? fallbackBusinessUnitId;
  final bool isSwahili;
  final bool canApprove;
  final Future<void> Function() onRefresh;
  final void Function(String message, {bool isError}) onNotify;

  const BarReceiveStockTab({
    super.key,
    required this.snapshot,
    this.fallbackBusinessUnitId,
    required this.isSwahili,
    required this.canApprove,
    required this.onRefresh,
    required this.onNotify,
  });

  /// Opens the Step-by-Step Right Side Panel to receive stock from a Finance Supplier.
  static Future<void> openReceivePanel({
    required BuildContext context,
    required BarWorkspaceSnapshot snapshot,
    required String? businessUnitId,
    required bool isSwahili,
    required Future<void> Function() onRefresh,
    required void Function(String message, {bool isError}) onNotify,
  }) async {
    final stockItems = snapshot.products.where((p) => !p.isPortion).toList();
    if (stockItems.isEmpty) {
      onNotify(
        isSwahili
            ? 'Ongeza bidhaa kwenye Menyu & Stoo kwanza.'
            : 'Please add products in Menu & Stock first.',
        isError: true,
      );
      return;
    }

    final vendors = await ApiService.fetchFinanceVendors(
      businessUnitId: businessUnitId,
      category: 'BeverageSupplier',
    );
    if (!context.mounted) return;

    String selectedSupplier = vendors.isNotEmpty
        ? (vendors.first['name'] ?? 'Msambazaji wa Jumla (General Supplier)')
            .toString()
        : 'Msambazaji wa Jumla (General Supplier)';
    final receiptCtrl = TextEditingController();
    final searchCtrl = TextEditingController();
    PickedSlipFile? slip;
    int step = 0;
    String? errorMsg;
    bool submitting = false;
    String itemSearch = '';

    // Map<productId, ({int crates, int loose})> — ONLY items explicitly added!
    final Map<String, ({int crates, int loose})> lines = {};
    final costs = <String, double>{};
    int savedLinesCount = 0;
    int savedTotalBottles = 0;

    await MagiqueFormPanel.show<void>(
      context: context,
      width: 560,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setPanel) {
          final sw = isSwahili;
          final supplierOptions = <String>{
            selectedSupplier,
            ...vendors
                .map((v) => (v['name'] ?? '').toString().trim())
                .where((n) => n.isNotEmpty),
            'Msambazaji wa Jumla (General Supplier)',
          }.toList();

          final availableToPick = stockItems.where((p) {
            if (lines.containsKey(p.id)) return false;
            if (itemSearch.trim().isEmpty) return true;
            final query = itemSearch.trim().toLowerCase();
            return p.name.toLowerCase().contains(query) ||
                p.code.toLowerCase().contains(query);
          }).toList();

          return MagiqueStepFormScaffold(
            title: sw ? 'Pokea Mzigo (Stoo Kuu)' : 'Receive Stock (Main Store)',
            subtitle: sw
                ? 'Chagua msambazaji kutoka Fedha na ongeza bidhaa zilizofika tu'
                : 'Pick Finance supplier & add only delivered items',
            icon: Icons.local_shipping_rounded,
            steps: sw
                ? const ['Msambazaji & Slip', 'Bidhaa Zilizofika', 'Tayari']
                : const ['Supplier & Slip', 'Delivered Items', 'Done'],
            currentStep: step,
            errorMessage: errorMsg,
            isSubmitting: submitting,
            submitLabel: sw ? 'Hifadhi Mzigo' : 'Save Receipt',
            onClose: () => Navigator.pop(ctx),
            onBack: () => setPanel(() {
              errorMsg = null;
              step = (step - 1).clamp(0, 2);
            }),
            onStepTap: (i) => setPanel(() {
              errorMsg = null;
              step = i;
            }),
            onNext: () {
              if (selectedSupplier.trim().isEmpty) {
                setPanel(() => errorMsg =
                    sw ? 'Chagua msambazaji.' : 'Select a supplier.');
                return;
              }
              setPanel(() {
                errorMsg = null;
                step = 1;
              });
            },
            onSubmit: () async {
              final validEntries = lines.entries
                  .where((e) => e.value.crates > 0 || e.value.loose > 0)
                  .toList();
              if (validEntries.isEmpty) {
                setPanel(() => errorMsg = sw
                    ? 'Ongeza angalau bidhaa moja iliyofika.'
                    : 'Add at least one delivered item.');
                return;
              }
              if (validEntries.any((e) => (costs[e.key] ?? 0) < 0)) {
                setPanel(() => errorMsg = sw
                    ? 'Bei ya kununua haiwezi kuwa hasi.'
                    : 'Purchase price cannot be negative.');
                return;
              }
              setPanel(() {
                submitting = true;
                errorMsg = null;
              });

              int okCount = 0;
              int totalBtl = 0;
              String? lastErr;
              final savedIds = <String>[];
              for (final entry in validEntries) {
                final prod = stockItems.firstWhere((p) => p.id == entry.key);
                final res = await ApiService.submitBarGrn(
                  barProductId: prod.id,
                  supplierName: selectedSupplier,
                  supplierInvoiceRef: receiptCtrl.text.trim().isEmpty
                      ? null
                      : receiptCtrl.text.trim(),
                  cratesReceived: entry.value.crates,
                  looseUnitsReceived: entry.value.loose,
                  unitCostTzs: costs[prod.id] ?? 0,
                  invoiceAttachmentName: slip?.fileName,
                  invoiceAttachmentDataUrl: slip?.dataUrl,
                );
                if (res['success'] == true) {
                  savedIds.add(entry.key);
                  okCount++;
                  totalBtl += (entry.value.crates * prod.unitsPerCrate) +
                      entry.value.loose;
                } else {
                  lastErr = res['error']?.toString();
                }
              }

              setPanel(() {
                submitting = false;
                for (final id in savedIds) {
                  lines.remove(id);
                  costs.remove(id);
                }
              });
              if (savedIds.isNotEmpty) await onRefresh();
              if (savedIds.length != validEntries.length) {
                setPanel(() => errorMsg = lastErr ??
                    (sw
                        ? 'Baadhi ya bidhaa hazikuhifadhiwa.'
                        : 'Some items could not be saved.'));
                return;
              }
              if (okCount > 0) {
                savedLinesCount = okCount;
                savedTotalBottles = totalBtl;
                setPanel(() => step = 2);
                onNotify(sw
                    ? 'Mzigo wa bidhaa $okCount umehifadhiwa Stoo Kuu!'
                    : 'Saved $okCount received item(s)!');
              } else {
                setPanel(() => errorMsg = lastErr ??
                    (sw ? 'Imeshindwa kuhifadhi.' : 'Failed to save receipt.'));
              }
            },
            child: step == 0
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DropdownButtonFormField<String>(
                        initialValue: selectedSupplier,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: sw
                              ? 'Msambazaji (Kutoka Moduli ya Fedha) *'
                              : 'Supplier (From Finance Registry) *',
                          border: const OutlineInputBorder(),
                        ),
                        items: supplierOptions
                            .map((name) => DropdownMenuItem(
                                  value: name,
                                  child: Text(name,
                                      overflow: TextOverflow.ellipsis),
                                ))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setPanel(() => selectedSupplier = v);
                        },
                      ),
                      const SizedBox(height: 6),
                      Text(
                        sw
                            ? 'Wasambazaji wapya husajiliwa kwenye Fedha & Vocha → Benki & Wasambazaji.'
                            : 'New suppliers are registered in Finance → Treasury & Suppliers.',
                        style: const TextStyle(
                            fontSize: 11.5, color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: receiptCtrl,
                        decoration: InputDecoration(
                          labelText: sw
                              ? 'Namba ya Risiti / Delivery Note (Hiari)'
                              : 'Receipt / Delivery Note # (Optional)',
                          hintText: 'INV-2026-088',
                          border: const OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 16),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await pickSupplierSlipFile();
                          if (picked != null) setPanel(() => slip = picked);
                        },
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                              vertical: 14, horizontal: 14),
                        ),
                        icon: Icon(
                          slip != null
                              ? Icons.check_circle_rounded
                              : Icons.upload_file_outlined,
                          color: slip != null
                              ? AppColors.successGreen
                              : AppColors.primaryBlue,
                        ),
                        label: Text(
                          slip != null
                              ? '📎 ${slip!.fileName}'
                              : (sw
                                  ? 'Pakia Slip / Invoice ya Msambazaji (PDF / Picha)'
                                  : 'Attach Supplier Slip / Invoice (PDF / Image)'),
                        ),
                      ),
                    ],
                  )
                : step == 1
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Selected Items List (Clean PO lines!)
                          if (lines.isNotEmpty) ...[
                            Text(
                              sw
                                  ? 'BIDHAA ZILIZOCHAGULIWA (${lines.length})'
                                  : 'SELECTED ITEMS (${lines.length})',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primaryBlue,
                              ),
                            ),
                            const SizedBox(height: 8),
                            for (final entry in lines.entries)
                              Builder(builder: (_) {
                                final prod = stockItems
                                    .firstWhere((p) => p.id == entry.key);
                                final crates = entry.value.crates;
                                final loose = entry.value.loose;
                                return Container(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF8FAFC),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                        color: AppColors.primaryBlue
                                            .withValues(alpha: 0.3)),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              prod.name,
                                              style: const TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ),
                                          IconButton(
                                            visualDensity:
                                                VisualDensity.compact,
                                            onPressed: () => setPanel(
                                                () => lines.remove(entry.key)),
                                            icon: const Icon(
                                                Icons.delete_outline_rounded,
                                                size: 18,
                                                color: AppColors.dangerRed),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      _compactQtyBox(
                                        label: sw
                                            ? 'Idadi (${prod.unitType})'
                                            : 'Qty (${prod.unitType})',
                                        value: (crates * prod.unitsPerCrate) +
                                            loose,
                                        onChanged: (v) =>
                                            setPanel(() => lines[prod.id] = (
                                                  crates: 0,
                                                  loose: v,
                                                )),
                                      ),
                                      const SizedBox(height: 8),
                                      TextFormField(
                                        key: ValueKey('cost-${prod.id}'),
                                        initialValue: (costs[prod.id] ?? 0) <= 0 ? '' : costs[prod.id]!.toString(),
                                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                        decoration: InputDecoration(
                                          labelText: sw ? 'Bei ya kununua kwa kipande (hiari)' : 'Purchase price per unit (optional)',
                                          hintText: '0',
                                          border: const OutlineInputBorder(),
                                        ),
                                        onChanged: (v) => costs[prod.id] = double.tryParse(v.replaceAll(',', '')) ?? 0,
                                      ),
                                    ],
                                  ),
                                );
                              }),
                            const Divider(height: 22),
                          ],

                          // Search & Tap to Add Delivered Item
                          TextField(
                            controller: searchCtrl,
                            onChanged: (v) => setPanel(() => itemSearch = v),
                            decoration: InputDecoration(
                              hintText: sw
                                  ? 'Tafuta bidhaa kwa jina au code...'
                                  : 'Search product by name or code...',
                              prefixIcon:
                                  const Icon(Icons.search_rounded, size: 18),
                              isDense: true,
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                          const SizedBox(height: 10),
                          for (final p in availableToPick.take(12))
                            InkWell(
                              onTap: () => setPanel(() {
                                lines[p.id] = (
                                  crates: 0,
                                  loose: 1,
                                );
                                costs[p.id] = p.costPriceTzs;
                                searchCtrl.clear();
                                itemSearch = '';
                              }),
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 6),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 10),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(8),
                                  border:
                                      Border.all(color: AppColors.borderLight),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.add_circle_outline_rounded,
                                        size: 18, color: AppColors.primaryBlue),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        p.name,
                                        style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700),
                                      ),
                                    ),
                                    Text(
                                      '${sw ? "Stoo" : "Store"}: ${p.mainStoreUnits}',
                                      style: const TextStyle(
                                          fontSize: 11.5,
                                          color: AppColors.textSecondary),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      )
                    : MagiqueStepDoneView(
                        title: sw ? 'Mzigo Umepokelewa!' : 'Delivery Recorded!',
                        subtitle: sw
                            ? 'Stoo Kuu imesasishwa moja kwa moja.'
                            : 'Main Store stock updated.',
                        summaryItems: [
                          MapEntry(
                              sw ? 'Msambazaji' : 'Supplier', selectedSupplier),
                          MapEntry(sw ? 'Aina za Bidhaa' : 'Product Lines',
                              '$savedLinesCount'),
                          MapEntry(sw ? 'Jumla Iliyoingia' : 'Total Units',
                              '+$savedTotalBottles'),
                          if (slip != null)
                            MapEntry('Slip / Invoice', slip!.fileName),
                        ],
                      ),
          );
        },
      ),
    );
    receiptCtrl.dispose();
    searchCtrl.dispose();
  }

  static Widget _compactQtyBox({
    required String label,
    required int value,
    required ValueChanged<int> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary)),
        const SizedBox(height: 4),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.borderLight),
          ),
          child: Row(
            children: [
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: value > 0 ? () => onChanged(value - 1) : null,
                icon: const Icon(Icons.remove_rounded, size: 16),
              ),
              Expanded(
                child: ReceiptQuantityField(value: value, onChanged: onChanged),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () => onChanged(value + 1),
                icon: const Icon(Icons.add_rounded,
                    size: 16, color: AppColors.primaryBlue),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  State<BarReceiveStockTab> createState() => _BarReceiveStockTabState();
}

class ReceiptQuantityField extends StatefulWidget {
  final int value;
  final ValueChanged<int> onChanged;
  const ReceiptQuantityField({super.key, required this.value, required this.onChanged});

  @override
  State<ReceiptQuantityField> createState() => ReceiptQuantityFieldState();
}

class ReceiptQuantityFieldState extends State<ReceiptQuantityField> {
  late final TextEditingController _controller = TextEditingController(text: '${widget.value}');

  @override
  void didUpdateWidget(covariant ReceiptQuantityField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value && int.tryParse(_controller.text) != widget.value) {
      final text = '${widget.value}';
      _controller.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _controller,
    textAlign: TextAlign.center,
    keyboardType: TextInputType.number,
    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
    decoration: const InputDecoration(
      border: InputBorder.none,
      isDense: true,
      contentPadding: EdgeInsets.symmetric(vertical: 8),
    ),
    onChanged: (raw) {
      final value = int.tryParse(raw.trim());
      if (value != null && value >= 0) widget.onChanged(value);
    },
  );
}

class _BarReceiveStockTabState extends State<BarReceiveStockTab> {
  String _statusFilter = 'ALL';
  Timer? _refreshTimer;
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    _refreshTimer = Timer.periodic(const Duration(seconds: 20), (_) async {
      if (!mounted || _refreshing) return;
      _refreshing = true;
      try {
        await widget.onRefresh();
      } finally {
        _refreshing = false;
      }
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<double?> _reviewSummary(BarGrnModel receipt) async {
    final sw = widget.isSwahili;
    var cost = receipt.unitCostTzs;
    final controller = TextEditingController(
        text: cost > 0 ? cost.toStringAsFixed(cost == cost.roundToDouble() ? 0 : 2) : '');
    final result = await showDialog<double>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(builder: (context, update) =>
        AlertDialog(
          title: Text(sw ? 'Muhtasari wa mzigo' : 'Delivery summary'),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(receipt.grnNumber, style: const TextStyle(fontWeight: FontWeight.bold)),
                Text('${sw ? "Bidhaa" : "Product"}: ${receipt.productName}'),
                Text('${sw ? "Msambazaji" : "Supplier"}: ${receipt.supplierName}'),
                if (receipt.supplierInvoiceRef?.isNotEmpty == true)
                  Text('Invoice: ${receipt.supplierInvoiceRef}'),
                Text('${sw ? "Imepokelewa na" : "Received by"}: ${receipt.submittedByName}'),
                Text('${sw ? "Idadi" : "Quantity"}: ${receipt.totalUnits}'),
                const SizedBox(height: 12),
                TextField(
                  controller: controller,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: sw ? 'Bei ya kununua kwa kipande (TZS)' : 'Purchase price per unit (TZS)',
                    border: const OutlineInputBorder()),
                  onChanged: (v) => update(() => cost = double.tryParse(v.replaceAll(',', '')) ?? 0),
                ),
                const SizedBox(height: 10),
                Text('${sw ? "Jumla ya gharama" : "Total cost"}: TZS ${(cost * receipt.totalUnits).toStringAsFixed(2)}',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
                if (receipt.invoiceAttachmentDataUrl?.isNotEmpty == true)
                  TextButton.icon(
                    icon: const Icon(Icons.attachment),
                    label: Text(sw ? 'Fungua attachment' : 'Open attachment'),
                    onPressed: () => _showAttachment(context, receipt),
                  )
                else
                  Text(sw ? 'Hakuna attachment' : 'No attachment'),
              ],
            )),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(sw ? 'Funga' : 'Cancel')),
            FilledButton(
              onPressed: cost.isFinite && cost > 0 && cost <= 999999999
                  ? () => Navigator.pop(dialogContext, cost) : null,
              child: Text(sw ? 'Endelea kuidhinisha' : 'Continue to approve'),
            ),
          ],
        )),
    );
    controller.dispose();
    return result;
  }

  void _showAttachment(BuildContext context, BarGrnModel receipt) {
    final data = receipt.invoiceAttachmentDataUrl ?? '';
    try {
      final comma = data.indexOf(',');
      if (comma < 0 || !data.startsWith('data:')) throw const FormatException();
      final mime = data.substring(5, comma).split(';').first.toLowerCase();
      final bytes = base64Decode(data.substring(comma + 1));
      if (!mime.startsWith('image/') && mime != 'application/pdf') throw const FormatException();
      showDialog<void>(context: context, builder: (ctx) => AlertDialog(
        title: Text(receipt.invoiceAttachmentName ?? 'Attachment'),
        content: SizedBox(width: 650, height: 480,
          child: mime == 'application/pdf'
              ? PdfPreview(build: (_) async => bytes, allowPrinting: false, allowSharing: false,
                  canChangeOrientation: false, canChangePageFormat: false)
              : InteractiveViewer(child: Image.memory(bytes, fit: BoxFit.contain))),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
      ));
    } catch (_) {
      widget.onNotify(widget.isSwahili ? 'Attachment haijafunguka.' : 'Cannot open attachment.', isError: true);
    }
  }

  Future<void> _reviewReceipt(BarGrnModel receipt, bool approve) async {
    final sw = widget.isSwahili;
    final cost = approve ? await _reviewSummary(receipt) : null;
    if (!mounted || (approve && cost == null)) return;
    final pin = await BarClassic.promptPin(
      context,
      title: approve
          ? (sw
              ? 'Idhinisha Mzigo · ${receipt.grnNumber}'
              : 'Approve · ${receipt.grnNumber}')
          : (sw ? 'Kataa Mzigo' : 'Reject Receipt'),
      subtitle: '${receipt.productName} · ${receipt.totalUnits} · TZS ${((cost ?? 0) * receipt.totalUnits).toStringAsFixed(2)}',
      isSwahili: sw,
    );
    if (pin == null) return;
    final res = await ApiService.reviewBarGrn(
        grnId: receipt.id, approve: approve, pin: pin, unitCostTzs: cost);
    if (res['success'] == true) {
      await widget.onRefresh();
      widget.onNotify(approve
          ? (sw ? 'Mzigo umeidhinishwa.' : 'Approved.')
          : (sw ? 'Mzigo umekataliwa.' : 'Rejected.'));
    } else {
      widget.onNotify(
          res['error']?.toString() ?? (sw ? 'Imeshindwa' : 'Action failed'),
          isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;
    final all = widget.snapshot.grnReceipts;
    final pending = all.where((g) => g.status == 'Pending').toList();
    final approved = all.where((g) => g.status == 'Approved').toList();
    final filtered = _statusFilter == 'PENDING'
        ? pending
        : (_statusFilter == 'APPROVED' ? approved : all);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MagiqueInteractiveKpiStrip(
          cards: [
            MagiqueInteractiveKpiCard(
              label: sw ? 'Mizigo Yote' : 'All Deliveries',
              value: '${all.length}',
              icon: Icons.local_shipping_outlined,
              iconColor: AppColors.primaryBlue,
              iconBg: AppColors.primaryBlueTint,
              isSelected: _statusFilter == 'ALL',
              onTap: () => setState(() => _statusFilter = 'ALL'),
            ),
            MagiqueInteractiveKpiCard(
              label: sw ? 'Imeidhinishwa' : 'Approved',
              value: '${approved.length}',
              icon: Icons.verified_outlined,
              iconColor: AppColors.successGreen,
              iconBg: AppColors.successBg,
              isSelected: _statusFilter == 'APPROVED',
              onTap: () => setState(() => _statusFilter =
                  _statusFilter == 'APPROVED' ? 'ALL' : 'APPROVED'),
            ),
            MagiqueInteractiveKpiCard(
              label: sw ? 'Inasubiri Idhini' : 'Awaiting Approval',
              value: '${pending.length}',
              icon: Icons.pending_actions_rounded,
              iconColor: AppColors.warningAmber,
              iconBg: AppColors.warningBg,
              isSelected: _statusFilter == 'PENDING',
              onTap: () => setState(() => _statusFilter =
                  _statusFilter == 'PENDING' ? 'ALL' : 'PENDING'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        MagiqueDataTable<BarGrnModel>(
          items: filtered,
          itemId: (g) => g.id,
          title: sw ? 'Historia ya Mizigo Iliyopokelewa' : 'Stock Deliveries',
          isSwahili: sw,
          searchHint: sw
              ? 'Tafuta msambazaji, bidhaa au risiti...'
              : 'Search supplier, product or receipt...',
          searchMatcher: (g, q) =>
              g.productName.toLowerCase().contains(q) ||
              g.supplierName.toLowerCase().contains(q) ||
              g.grnNumber.toLowerCase().contains(q) ||
              (g.supplierInvoiceRef ?? '').toLowerCase().contains(q),
          emptyTitle:
              sw ? 'Hakuna mzigo uliopokelewa bado' : 'No deliveries yet',
          emptySubtitle: sw
              ? 'Bonyeza "+ Pokea Mzigo" juu kulia kurekodi mzigo mpya.'
              : 'Click "+ Receive Stock" top right to record a delivery.',
          columns: [
            MagiqueTableColumn<BarGrnModel>(
              id: 'ref',
              label: sw ? 'NAMBA' : 'REF #',
              sortable: true,
              comparator: (a, b) => a.grnNumber.compareTo(b.grnNumber),
              cellBuilder: (_, g) => Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(g.grnNumber,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 12.5)),
                  if (g.supplierInvoiceRef != null &&
                      g.supplierInvoiceRef!.isNotEmpty)
                    Text('Inv: ${g.supplierInvoiceRef}',
                        style: const TextStyle(
                            fontSize: 11, color: AppColors.textMuted)),
                ],
              ),
            ),
            MagiqueTableColumn<BarGrnModel>(
              id: 'supplier',
              label: sw ? 'MSAMBAZAJI' : 'SUPPLIER',
              sortable: true,
              comparator: (a, b) => a.supplierName.compareTo(b.supplierName),
              cellBuilder: (_, g) => Text(g.supplierName,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 12.5)),
            ),
            MagiqueTableColumn<BarGrnModel>(
              id: 'product',
              label: sw ? 'BIDHAA & IDADI' : 'ITEM & QTY',
              cellBuilder: (_, g) => Text(
                '${g.productName} (+${g.totalUnits})',
                style: const TextStyle(
                    fontWeight: FontWeight.w700, fontSize: 12.5),
              ),
            ),
            MagiqueTableColumn<BarGrnModel>(
              id: 'slip',
              label: 'SLIP / INVOICE',
              cellBuilder: (_, g) => g.invoiceAttachmentName != null &&
                      g.invoiceAttachmentName!.isNotEmpty
                  ? InkWell(
                      onTap: g.invoiceAttachmentDataUrl?.isNotEmpty == true
                          ? () => _showAttachment(context, g) : null,
                      child: Text('📎 ${g.invoiceAttachmentName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primaryBlue)))
                  : const Text('—',
                      style: TextStyle(color: AppColors.textMuted)),
            ),
            MagiqueTableColumn<BarGrnModel>(
              id: 'status',
              label: sw ? 'HALI' : 'STATUS',
              cellBuilder: (_, g) {
                final isApproved = g.status == 'Approved';
                final isPending = g.status == 'Pending';
                return MagiqueStatusBadge.trafficLight(
                  status: isApproved
                      ? (sw ? 'Imeingia Stoo' : 'Approved')
                      : (isPending
                          ? (sw ? 'Inasubiri PIN' : 'Pending')
                          : g.status),
                  tone: isApproved
                      ? TrafficLightTone.green
                      : (isPending
                          ? TrafficLightTone.amber
                          : TrafficLightTone.red),
                );
              },
            ),
            MagiqueTableColumn<BarGrnModel>(
              id: 'actions',
              label: sw ? 'HATUA' : 'ACTION',
              isActionColumn: true,
              cellBuilder: (_, g) {
                if (g.status == 'Pending' && widget.canApprove) {
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextButton(
                        onPressed: () => _reviewReceipt(g, false),
                        child: Text(sw ? 'Kataa' : 'Reject',
                            style: const TextStyle(color: AppColors.dangerRed)),
                      ),
                      ElevatedButton(
                        onPressed: () => _reviewReceipt(g, true),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.successGreen,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                        ),
                        child: Text(sw ? 'Idhinisha' : 'Approve',
                            style: const TextStyle(fontSize: 12)),
                      ),
                    ],
                  );
                }
                return Text(g.submittedByName,
                    style: const TextStyle(
                        fontSize: 11.5, color: AppColors.textSecondary));
              },
            ),
          ],
        ),
      ],
    );
  }
}
