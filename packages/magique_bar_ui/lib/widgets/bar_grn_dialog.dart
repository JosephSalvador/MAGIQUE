import 'package:flutter/material.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';
import '../bar_ui_kit.dart';

/// Step-by-step Right Panel form for receiving supplier stock into the main store.
class BarGrnDialog extends StatefulWidget {
  final List<BarCatalogItem> products;
  final BarCatalogItem? initialItem;
  final bool isSwahili;
  final Future<void> Function() onSuccess;
  final void Function(String message, {bool isError}) onNotify;

  const BarGrnDialog({
    super.key,
    required this.products,
    this.initialItem,
    required this.isSwahili,
    required this.onSuccess,
    required this.onNotify,
  });

  static Future<void> show({
    required BuildContext context,
    required List<BarCatalogItem> products,
    BarCatalogItem? initialItem,
    required bool isSwahili,
    required Future<void> Function() onSuccess,
    required void Function(String message, {bool isError}) onNotify,
  }) {
    return MagiqueFormPanel.show<void>(
      context: context,
      width: 540,
      builder: (_) => BarGrnDialog(
        products: products,
        initialItem: initialItem,
        isSwahili: isSwahili,
        onSuccess: onSuccess,
        onNotify: onNotify,
      ),
    );
  }

  @override
  State<BarGrnDialog> createState() => _BarGrnDialogState();
}

class _BarGrnDialogState extends State<BarGrnDialog> {
  int _step = 0;
  String? _error;
  late BarCatalogItem _selected;
  List<Map<String, dynamic>> _vendors = const [
    {'id': 'general', 'name': 'Msambazaji wa Jumla (General Supplier)', 'isDefaultGeneral': true},
  ];
  String _selectedSupplierName = 'Msambazaji wa Jumla (General Supplier)';
  final _receiptCtrl = TextEditingController();
  late int _cratesReceived;
  late int _looseReceived;
  late final TextEditingController _costCtrl;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _selected = widget.initialItem ??
        (widget.products.isNotEmpty
            ? widget.products.first
            : BarCatalogItem(
                id: '',
                businessUnitId: '',
                stationName: '',
                code: '',
                name: 'No Products',
                category: 'Other',
                unitType: 'Bottle',
                trackingMode: 'CrateAndUnit',
                priceTzs: 0,
                mainStoreUnits: 0,
                counterSealedUnits: 0,
              ));
    _cratesReceived = _selected.isCrateAndUnit ? 2 : 0;
    _looseReceived = _selected.isCrateAndUnit ? 0 : 6;
    _costCtrl =
        TextEditingController(text: _selected.costPriceTzs.toStringAsFixed(0));
    _loadVendors();
  }

  Future<void> _loadVendors() async {
    final list = await ApiService.fetchFinanceVendors(
      businessUnitId: _selected.businessUnitId.isEmpty ? null : _selected.businessUnitId,
    );
    if (!mounted || list.isEmpty) return;
    setState(() {
      _vendors = list;
      if (!_vendors.any((v) => v['name']?.toString() == _selectedSupplierName)) {
        _selectedSupplierName = _vendors.first['name']?.toString() ?? 'Msambazaji wa Jumla (General Supplier)';
      }
    });
  }

  @override
  void dispose() {
    _receiptCtrl.dispose();
    _costCtrl.dispose();
    super.dispose();
  }

  int get _totalUnits =>
      (_cratesReceived * _selected.unitsPerCrate) + _looseReceived;

  void _handleNext() {
    final sw = widget.isSwahili;
    if (_selected.id.isEmpty) {
      setState(() => _error = sw ? 'Chagua bidhaa kwanza.' : 'Select an item first.');
      return;
    }
    if (_cratesReceived <= 0 && _looseReceived <= 0) {
      setState(() => _error = sw
          ? 'Weka idadi ya kreti au chupa kwanza.'
          : 'Enter at least 1 crate or loose unit.');
      return;
    }
    setState(() {
      _error = null;
      _step = 1;
    });
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final sw = widget.isSwahili;
    if (_selectedSupplierName.trim().isEmpty) {
      setState(() => _error =
          sw ? 'Chagua msambazaji.' : 'Select a supplier.');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    final res = await ApiService.submitBarGrn(
      barProductId: _selected.id,
      supplierName: _selectedSupplierName.trim(),
      supplierInvoiceRef:
          _receiptCtrl.text.trim().isEmpty ? null : _receiptCtrl.text.trim(),
      cratesReceived: _cratesReceived,
      looseUnitsReceived: _looseReceived,
      unitCostTzs:
          double.tryParse(_costCtrl.text.trim()) ?? _selected.costPriceTzs,
    );

    if (!mounted) return;
    setState(() => _submitting = false);

    if (res['success'] == true) {
      await widget.onSuccess();
      if (!mounted) return;
      setState(() => _step = 2);
      widget.onNotify(sw ? 'Mzigo umepokelewa' : 'Stock received');
    } else {
      setState(() {
        _error = res['error']?.toString() ??
            (sw ? 'Imeshindwa kupokea mzigo.' : 'Failed to receive stock.');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;
    final s = BarClassic.strings(sw);

    return MagiqueStepFormScaffold(
      title: sw ? 'Pokea Mzigo (Stoo Kuu)' : 'Receive Stock',
      subtitle: sw
          ? 'Ingiza mzigo mpya kutoka kwa msambazaji'
          : 'Record incoming stock delivery',
      icon: Icons.local_shipping_rounded,
      iconColor: AppColors.primaryBlue,
      steps: sw
          ? const ['Bidhaa & Idadi', 'Msambazaji & Risiti', 'Tayari']
          : const ['Item & Quantity', 'Supplier & Slip', 'Done'],
      nextLabel: sw ? 'Endelea' : 'Next',
      currentStep: _step,
      errorMessage: _error,
      isSubmitting: _submitting,
      submitLabel: sw ? 'Hifadhi Mzigo' : 'Confirm Receipt',
      addAnotherLabel: sw ? 'Pokea Mzigo Mwingine' : 'Receive Another',
      onClose: () => Navigator.of(context).pop(),
      onBack: () => setState(() {
        _error = null;
        _step = (_step - 1).clamp(0, 2);
      }),
      onStepTap: (idx) => setState(() {
        _error = null;
        _step = idx;
      }),
      onNext: _handleNext,
      onSubmit: _submit,
      onResetForAnother: () => setState(() {
        _step = 0;
        _error = null;
        _receiptCtrl.clear();
      }),
      child: _buildStepBody(sw, s.deliveryReceiptRef),
    );
  }

  Widget _buildStepBody(bool sw, String deliveryReceiptRef) {
    if (_step == 0) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonFormField<String>(
            value: _selected.id.isEmpty ? null : _selected.id,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: sw ? 'Bidhaa *' : 'Item *',
              border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
            ),
            items: widget.products
                .map((p) => DropdownMenuItem(value: p.id, child: Text(p.name)))
                .toList(),
            onChanged: (id) {
              final found = widget.products.where((p) => p.id == id).firstOrNull;
              if (found != null) {
                setState(() {
                  _selected = found;
                  _cratesReceived = found.isCrateAndUnit ? 1 : 0;
                  _looseReceived = found.isCrateAndUnit ? 0 : 1;
                  _costCtrl.text = found.costPriceTzs.toStringAsFixed(0);
                });
              }
            },
          ),
          const SizedBox(height: 16),
          if (_selected.isCrateAndUnit)
            MagiqueQuickStepper(
              value: _cratesReceived,
              min: 0,
              presets: const [1, 2, 5, 10],
              label: sw
                  ? 'Kreti (x${_selected.unitsPerCrate})'
                  : 'Crates (x${_selected.unitsPerCrate})',
              onChanged: (v) => setState(() {
                _cratesReceived = v;
              }),
            ),
          MagiqueQuickStepper(
              value: _looseReceived,
              min: 0,
              presets: const [1, 6, 12],
              label: sw ? 'Chupa (${_selected.unitType})' : 'Units (${_selected.unitType})',
              onChanged: (v) => setState(() {
                _looseReceived = v;
              }),
            ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Row(
              children: [
                Text(
                  sw ? 'Jumla Inayoingia:' : 'Total Incoming:',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                const Spacer(),
                Text(
                  '+$_totalUnits ${_selected.unitType}',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primaryBlue,
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    if (_step == 1) {
      final vendorNames = _vendors
          .map((v) => v['name']?.toString() ?? '')
          .where((n) => n.isNotEmpty)
          .toSet()
          .toList();
      if (!vendorNames.contains(_selectedSupplierName)) {
        vendorNames.insert(0, _selectedSupplierName);
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonFormField<String>(
            initialValue: _selectedSupplierName,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: sw ? 'Msambazaji (kutoka Fedha) *' : 'Supplier (from Finance) *',
              border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
            ),
            items: vendorNames
                .map((n) => DropdownMenuItem(value: n, child: Text(n, overflow: TextOverflow.ellipsis)))
                .toList(),
            onChanged: (v) {
              if (v != null) setState(() => _selectedSupplierName = v);
            },
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _receiptCtrl,
            decoration: InputDecoration(
              labelText: deliveryReceiptRef,
              hintText: 'INV-001 / RCP-001',
              border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _costCtrl,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: sw ? 'Bei ya Kununua kwa Chupa (TZS)' : 'Unit Cost (TZS)',
              prefixText: 'TZS ',
              border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
            ),
          ),
        ],
      );
    }

    return MagiqueStepDoneView(
      title: sw ? 'Mzigo Umepokelewa!' : 'Stock Received!',
      subtitle: sw
          ? 'Stoo Kuu imesasishwa moja kwa moja.'
          : 'Main Store balance has been updated.',
      summaryItems: [
        MapEntry(sw ? 'Bidhaa' : 'Item', _selected.name),
        MapEntry(sw ? 'Idadi' : 'Quantity', '+$_totalUnits ${_selected.unitType}'),
        MapEntry(sw ? 'Msambazaji' : 'Supplier', _selectedSupplierName.trim()),
        if (_receiptCtrl.text.trim().isNotEmpty)
          MapEntry(sw ? 'Namba ya Risiti' : 'Receipt Ref', _receiptCtrl.text.trim()),
      ],
    );
  }
}
