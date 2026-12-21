import 'package:flutter/material.dart';
import 'package:magique_core/magique_core.dart';
import 'package:magique_ui/magique_ui.dart';

class BarGrnDialog extends StatefulWidget {
  final bool isSwahili;
  final List<BarCatalogItem> products;
  final List<Map<String, dynamic>> availableVendors;
  final Future<void> Function(
    String productId,
    int crates,
    int loose,
    double unitCost,
    String supplierName,
    String? receiptRef,
  ) onSubmit;

  const BarGrnDialog({
    super.key,
    required this.isSwahili,
    required this.products,
    this.availableVendors = const [],
    required this.onSubmit,
  });

  static Future<void> show({
    required BuildContext context,
    required bool isSwahili,
    required List<BarCatalogItem> products,
    List<Map<String, dynamic>> availableVendors = const [],
    required Future<void> Function(
      String productId,
      int crates,
      int loose,
      double unitCost,
      String supplierName,
      String? receiptRef,
    ) onSubmit,
  }) {
    return MagiqueFormPanel.show<void>(
      context: context,
      width: 580,
      barrierDismissible: false,
      builder: (_) => BarGrnDialog(
        isSwahili: isSwahili,
        products: products,
        availableVendors: availableVendors,
        onSubmit: onSubmit,
      ),
    );
  }

  @override
  State<BarGrnDialog> createState() => _BarGrnDialogState();
}

class _BarGrnDialogState extends State<BarGrnDialog> {
  int _step = 0;
  String? _error;
  bool _isSubmitting = false;

  late BarCatalogItem _selected;
  int _cratesReceived = 0;
  int _looseReceived = 0;

  final _receiptCtrl = TextEditingController();
  final _costCtrl = TextEditingController();
  final _totalCostCtrl = TextEditingController();

  List<Map<String, dynamic>> _vendors = [];
  String _selectedSupplierName = 'General Supplier';

  @override
  void initState() {
    super.initState();
    _selected = (widget.products.isNotEmpty
        ? widget.products.first
        : BarCatalogItem(
            id: '',
            businessUnitId: '',
            stationName: '',
            code: '',
            name: 'No Products',
            category: '',
            unitType: 'BTL',
            trackingMode: 'CrateAndUnit',
            priceTzs: 0,
            mainStoreUnits: 0,
            counterSealedUnits: 0,
          ));
    if (_selected.isCrateAndUnit) {
      _cratesReceived = 1;
    } else {
      _looseReceived = 1;
    }
    _costCtrl.text = _selected.costPriceTzs.toStringAsFixed(0);
    _calculateTotalCost();

    _vendors = List<Map<String, dynamic>>.from(widget.availableVendors);
    if (_vendors.isEmpty) {
      _vendors.add({'name': 'TBL'});
      _vendors.add({'name': 'SBL'});
      _vendors.add({'name': 'Coca-Cola Kwanza'});
      _vendors.add({'name': 'Pepsi / SBC'});
      _vendors.add({'name': 'General Supplier'});
    }
    final existing = _vendors.where((v) => v['name'].toString().toLowerCase().contains('tbl')).firstOrNull;
    if (existing != null) {
      _selectedSupplierName = existing['name'].toString();
    } else {
      _selectedSupplierName = _vendors.first['name'].toString();
    }
  }

  @override
  void dispose() {
    _receiptCtrl.dispose();
    _costCtrl.dispose();
    _totalCostCtrl.dispose();
    super.dispose();
  }

  int get _totalUnits => (_cratesReceived * _selected.unitsPerCrate) + _looseReceived;

  void _calculateTotalCost() {
    final unitCost = double.tryParse(_costCtrl.text) ?? 0;
    _totalCostCtrl.text = (unitCost * _totalUnits).toStringAsFixed(0);
  }

  void _calculateUnitCost() {
    if (_totalUnits == 0) return;
    final totalCost = double.tryParse(_totalCostCtrl.text) ?? 0;
    _costCtrl.text = (totalCost / _totalUnits).toStringAsFixed(0);
  }

  void _handleNext() {
    if (_step == 0) {
      if (_selected.id.isEmpty) {
        setState(() => _error = widget.isSwahili ? 'Chagua bidhaa kwanza.' : 'Please select an item first.');
        return;
      }
      if (_totalUnits <= 0) {
        setState(() => _error = widget.isSwahili ? 'Weka idadi inayopokelewa.' : 'Enter received quantity.');
        return;
      }
      setState(() {
        _error = null;
        _step = 1;
      });
    }
  }

  Future<void> _submit() async {
    final unitCost = double.tryParse(_costCtrl.text.trim()) ?? 0;
    if (unitCost < 0) {
      setState(() => _error = widget.isSwahili ? 'Bei ya kununua haiwezi kuwa hasi.' : 'Unit purchase cost cannot be negative.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    try {
      await widget.onSubmit(
        _selected.id,
        _cratesReceived,
        _looseReceived,
        unitCost,
        _selectedSupplierName.trim(),
        _receiptCtrl.text.trim().isEmpty ? null : _receiptCtrl.text.trim(),
      );
      if (mounted) {
        setState(() => _step = 2);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;

    return MagiqueStepFormScaffold(
      title: sw ? 'Pokea Mzigo (GRN)' : 'Receive Stock (GRN)',
      subtitle: sw ? 'Rekodi mzigo wa stoo' : 'Record a store delivery',
      icon: Icons.inventory_2_rounded,
      steps: sw
          ? const ['Bidhaa', 'Risiti', 'Kamilisha']
          : const ['Item', 'Delivery', 'Done'],
      currentStep: _step,
      errorMessage: _error,
      isSubmitting: _isSubmitting,
      nextLabel: sw ? 'Endelea' : 'Next',
      backLabel: sw ? 'Nyuma' : 'Back',
      cancelLabel: sw ? 'Ghairi' : 'Cancel',
      submitLabel: sw ? 'Pokea Mzigo' : 'Receive Stock',
      doneCloseLabel: sw ? 'Funga' : 'Done',
      addAnotherLabel: sw ? 'Pokea Mzigo Mwingine' : 'Receive Another Delivery',
      onClose: () => Navigator.pop(context),
      onBack: () => setState(() {
        _error = null;
        _step = (_step - 1).clamp(0, 1);
      }),
      onStepTap: (idx) => setState(() {
        if (idx > _step) return;
        _error = null;
        _step = idx;
      }),
      onNext: _handleNext,
      onSubmit: _submit,
      onResetForAnother: () => setState(() {
        _step = 0;
        _error = null;
        _receiptCtrl.clear();
        _cratesReceived = _selected.isCrateAndUnit ? 1 : 0;
        _looseReceived = _selected.isCrateAndUnit ? 0 : 1;
        _calculateTotalCost();
      }),
      child: _buildStepBody(sw),
    );
  }

  Widget _buildStepBody(bool sw) {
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
                  _calculateTotalCost();
                });
              }
            },
          ),
          const SizedBox(height: 16),
          if (_selected.isCrateAndUnit)
            _FastCountBlock(
              value: _cratesReceived,
              presets: const [1, 2, 5, 10],
              label: sw
                  ? 'Kreti (x${_selected.unitsPerCrate})'
                  : 'Crates (x${_selected.unitsPerCrate})',
              onChanged: (v) {
                setState(() {
                  _cratesReceived = v;
                  _calculateTotalCost();
                });
              },
            ),
          _FastCountBlock(
            value: _looseReceived,
            presets: const [1, 6, 12, 24],
            label: sw ? 'Rejareja (${_selected.unitType})' : 'Loose (${_selected.unitType})',
            onChanged: (v) {
              setState(() {
                _looseReceived = v;
                _calculateTotalCost();
              });
            },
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
              labelText: sw ? 'Msambazaji *' : 'Supplier *',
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
              labelText: sw ? 'Risiti ya Mzigo' : 'Delivery Receipt #',
              hintText: 'DEL-001 / RCP-001',
              border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _totalCostCtrl,
                  keyboardType: TextInputType.number,
                  onChanged: (v) => _calculateUnitCost(),
                  decoration: InputDecoration(
                    labelText: sw ? 'Gharama ya Jumla' : 'Total Delivery Cost',
                    prefixText: 'TZS ',
                    border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _costCtrl,
                  keyboardType: TextInputType.number,
                  onChanged: (v) => _calculateTotalCost(),
                  decoration: InputDecoration(
                    labelText: sw ? 'Bei ya Chupa Moja' : 'Unit Cost',
                    prefixText: 'TZS ',
                    border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
                  ),
                ),
              ),
            ],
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
          MapEntry(sw ? 'Risiti ya Mzigo' : 'Delivery Receipt #', _receiptCtrl.text.trim()),
      ],
    );
  }
}

class _FastCountBlock extends StatelessWidget {
  final int value;
  final List<int> presets;
  final String label;
  final ValueChanged<int> onChanged;

  const _FastCountBlock({
    required this.value,
    required this.presets,
    required this.label,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: MagiqueQuickStepper(
        value: value,
        min: 0,
        label: label,
        presets: presets,
        onChanged: onChanged,
      ),
    );
  }
}
