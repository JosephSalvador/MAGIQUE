import 'package:flutter/material.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_core/core/models/bar_models.dart';
import '../bar_ui_kit.dart';

/// Clean modal dialog to register a new Beverage, Spirit, or Kitchen item.
class AddBarProductDialog extends StatefulWidget {
  final String businessUnitId;
  final List<BarStationModel> stations;
  final bool isSwahili;
  final Future<void> Function() onSuccess;
  final void Function(String message, {bool isError}) onNotify;

  const AddBarProductDialog({
    super.key,
    required this.businessUnitId,
    required this.stations,
    required this.isSwahili,
    required this.onSuccess,
    required this.onNotify,
  });

  static Future<void> show({
    required BuildContext context,
    required String businessUnitId,
    required List<BarStationModel> stations,
    required bool isSwahili,
    required Future<void> Function() onSuccess,
    required void Function(String message, {bool isError}) onNotify,
  }) {
    return showDialog(
      context: context,
      builder: (_) => AddBarProductDialog(
        businessUnitId: businessUnitId,
        stations: stations,
        isSwahili: isSwahili,
        onSuccess: onSuccess,
        onNotify: onNotify,
      ),
    );
  }

  @override
  State<AddBarProductDialog> createState() => _AddBarProductDialogState();
}

class _AddBarProductDialogState extends State<AddBarProductDialog> {
  final _nameCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  final _costCtrl = TextEditingController(text: '2500');
  final _priceCtrl = TextEditingController(text: '4000');
  final _totPriceCtrl = TextEditingController(text: '8000');
  final _volumeCtrl = TextEditingController(text: '500');
  final _crateCtrl = TextEditingController(text: '24');
  final _totsCtrl = TextEditingController(text: '25');
  final _initStoreCtrl = TextEditingController(text: '0');
  final _initCounterCtrl = TextEditingController(text: '0');
  final _minReorderCtrl = TextEditingController(text: '12');

  String _category = 'Beer';
  String _unitType = 'BTL';
  String _trackingMode = 'CrateAndUnit';
  String? _stationId;
  final bool _allowWholeBottle = true;
  bool _allowTotSale = false;
  bool _requiresEmpties = true;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    if (widget.stations.isNotEmpty) {
      _stationId = widget.stations.first.id;
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _codeCtrl.dispose();
    _costCtrl.dispose();
    _priceCtrl.dispose();
    _totPriceCtrl.dispose();
    _volumeCtrl.dispose();
    _crateCtrl.dispose();
    _totsCtrl.dispose();
    _initStoreCtrl.dispose();
    _initCounterCtrl.dispose();
    _minReorderCtrl.dispose();
    super.dispose();
  }

  void _onCategoryChanged(String cat) {
    setState(() {
      _category = cat;
      if (cat == 'Whisky' || cat == 'Cognac' || cat == 'Spirit' || cat == 'Wine') {
        _trackingMode = 'BottleAndTot';
        _unitType = 'BTL';
        _volumeCtrl.text = '750';
        _crateCtrl.text = '12';
        _allowTotSale = cat != 'Wine';
        _requiresEmpties = true;
      } else if (cat == 'Food' || cat == 'Chipsi' || cat == 'Shisha' || cat == 'Cocktail') {
        _trackingMode = 'PortionOrService';
        _unitType = cat == 'Shisha' ? 'POT' : 'PLATE';
        _allowTotSale = false;
        _requiresEmpties = false;
      } else {
        _trackingMode = 'CrateAndUnit';
        _unitType = 'BTL';
        _volumeCtrl.text = '500';
        _crateCtrl.text = '24';
        _allowTotSale = false;
        _requiresEmpties = true;
      }
    });
  }

  Future<void> _submit() async {
    final sw = widget.isSwahili;
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      widget.onNotify(sw ? 'Weka jina la kinywaji au bidhaa.' : 'Item name is required.', isError: true);
      return;
    }

    final rawCode = _codeCtrl.text.trim();
    final autoCode = rawCode.isNotEmpty
        ? rawCode.toUpperCase()
        : 'BAR-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';

    final price = double.tryParse(_priceCtrl.text.trim()) ?? 0;
    if (price <= 0) {
      widget.onNotify(sw ? 'Weka bei sahihi ya kuuzia.' : 'Valid selling price is required.', isError: true);
      return;
    }

    setState(() => _submitting = true);
    final res = await ApiService.createBarProduct(
      businessUnitId: widget.businessUnitId,
      code: autoCode,
      name: name,
      category: _category,
      unitType: _unitType,
      volumeMl: int.tryParse(_volumeCtrl.text.trim()) ?? 500,
      priceTzs: price,
      costPriceTzs: double.tryParse(_costCtrl.text.trim()) ?? 0,
      totSellingPriceTzs: _allowTotSale ? (double.tryParse(_totPriceCtrl.text.trim()) ?? 0) : 0,
      initialMainStoreUnits: int.tryParse(_initStoreCtrl.text.trim()) ?? 0,
      initialFrontBarUnits: int.tryParse(_initCounterCtrl.text.trim()) ?? 0,
      minReorderPoint: int.tryParse(_minReorderCtrl.text.trim()) ?? 12,
      defaultStationId: _stationId,
      trackingMode: _trackingMode,
      unitsPerCrate: int.tryParse(_crateCtrl.text.trim()) ?? 24,
      totsPerBottle: int.tryParse(_totsCtrl.text.trim()) ?? 25,
      allowWholeBottleSale: _allowWholeBottle,
      allowTotSale: _allowTotSale,
      requiresEmptyBottleReturn: _requiresEmpties,
    );

    if (!mounted) return;
    setState(() => _submitting = false);

    if (res['success'] == true) {
      Navigator.pop(context);
      await widget.onSuccess();
      widget.onNotify(sw ? '$name imeongezwa kwenye katalogi.' : '$name added to bar catalog.');
    } else {
      widget.onNotify(res['error']?.toString() ?? 'Failed to add bar item', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;

    return AlertDialog(
      backgroundColor: BarClassic.surface,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.radiusMd,
        side: const BorderSide(color: BarClassic.border),
      ),
      title: Text(
        sw ? 'Sajili Kinywaji / Bidhaa Mpya' : 'Add New Bar / Kitchen Item',
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
      ),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _nameCtrl,
                      decoration: InputDecoration(
                        labelText: sw ? 'Jina la Bidhaa *' : 'Item Name *',
                        hintText: 'e.g. Serengeti Lite 500ml',
                        isDense: true,
                        border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _codeCtrl,
                      decoration: InputDecoration(
                        labelText: sw ? 'Msimbo (SKU)' : 'SKU Code',
                        hintText: 'Auto',
                        isDense: true,
                        border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _category,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: sw ? 'Kundi' : 'Category',
                        isDense: true,
                        border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'Beer', child: Text('Beer')),
                        DropdownMenuItem(value: 'SoftDrink', child: Text('Soft Drink / Soda')),
                        DropdownMenuItem(value: 'Whisky', child: Text('Whisky')),
                        DropdownMenuItem(value: 'Cognac', child: Text('Cognac')),
                        DropdownMenuItem(value: 'Spirit', child: Text('Spirit / Gin / Vodka')),
                        DropdownMenuItem(value: 'Wine', child: Text('Wine')),
                        DropdownMenuItem(value: 'Food', child: Text('Food / Jiko')),
                        DropdownMenuItem(value: 'Chipsi', child: Text('Chipsi / Grill')),
                        DropdownMenuItem(value: 'Shisha', child: Text('Shisha')),
                      ],
                      onChanged: (v) {
                        if (v != null) _onCategoryChanged(v);
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<String?>(
                      value: _stationId,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: sw ? 'Kaunta Husika' : 'Assigned Counter',
                        isDense: true,
                        border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
                      ),
                      items: [
                        DropdownMenuItem<String?>(
                          value: null,
                          child: Text(sw ? 'Kaunta Kuu (Default)' : 'General Counter'),
                        ),
                        ...widget.stations.map(
                          (s) => DropdownMenuItem<String?>(value: s.id, child: Text(s.name)),
                        ),
                      ],
                      onChanged: (v) => setState(() => _stationId = v),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _costCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: sw ? 'Bei ya Kununua (TZS)' : 'Cost Price (TZS)',
                        isDense: true,
                        border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _priceCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: sw ? 'Bei ya Kuuza (TZS) *' : 'Selling Price (TZS) *',
                        isDense: true,
                        border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _initStoreCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: sw ? 'Idadi Stoo Kuu' : 'Opening Main Store',
                        isDense: true,
                        border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _initCounterCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: sw ? 'Idadi Kaunta' : 'Opening Counter',
                        isDense: true,
                        border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _minReorderCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: sw ? 'Par / Min Alert' : 'Par Alert',
                        isDense: true,
                        border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(
                  sw ? 'Uza pia kwa Tot / Pima (30ml)' : 'Allow Tot / Peg Pouring Sales',
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
                value: _allowTotSale,
                onChanged: (v) => setState(() {
                  _allowTotSale = v;
                  if (v) _trackingMode = 'BottleAndTot';
                }),
              ),
              if (_allowTotSale) ...[
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _totPriceCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: sw ? 'Bei ya Tot 1 (TZS)' : 'Single Tot Price (TZS)',
                          isDense: true,
                          border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _totsCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: sw ? 'Tots / Chupa' : 'Tots / Bottle',
                          isDense: true,
                          border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(
                  sw ? 'Dai kurudisha Chupa Tupu (Empties)' : 'Require Empty Bottle Return',
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
                value: _requiresEmpties,
                onChanged: (v) => setState(() => _requiresEmpties = v),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.pop(context),
          child: Text(sw ? 'Ghairi' : 'Cancel'),
        ),
        ElevatedButton(
          onPressed: _submitting ? null : _submit,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primaryBlue,
            foregroundColor: Colors.white,
            elevation: 0,
          ),
          child: Text(_submitting ? '...' : (sw ? 'Hifadhi Bidhaa' : 'Save Item')),
        ),
      ],
    );
  }
}
