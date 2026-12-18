import 'package:flutter/material.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';
import '../bar_ui_kit.dart';

/// Step-by-step Right Panel form to register a new Beverage, Spirit, or Kitchen item.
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
    return MagiqueFormPanel.show<void>(
      context: context,
      width: 540,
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
  int _step = 0;
  String? _error;

  final _nameCtrl = TextEditingController();
  final _costCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _totPriceCtrl = TextEditingController();
  final _volumeCtrl = TextEditingController(text: '500');
  final _crateCtrl = TextEditingController(text: '24');
  final _totsCtrl = TextEditingController();
  final _minReorderCtrl = TextEditingController(text: '12');

  int _startStock = 0;
  String _category = 'Beer';
  String _unitType = 'BTL';
  String _trackingMode = 'CrateAndUnit';
  String? _stationId;
  IconData _pickedIcon = Icons.sports_bar_rounded;
  bool _allowTotSale = false;
  bool _requiresEmpties = true;
  bool _submitting = false;

  String _savedName = '';
  String _savedStation = '';
  double _savedPrice = 0;
  int _savedStock = 0;

  static const _quickCategories =
      <({String value, String en, String sw, IconData icon})>[
    (value: 'Beer', en: 'Beer', sw: 'Bia', icon: Icons.sports_bar_rounded),
    (value: 'SoftDrink', en: 'Soda', sw: 'Soda', icon: Icons.local_drink_rounded),
    (value: 'Whisky', en: 'Whisky', sw: 'Whisky', icon: Icons.wine_bar_rounded),
    (value: 'Spirit', en: 'Spirit', sw: 'Spirit', icon: Icons.liquor_rounded),
    (value: 'Wine', en: 'Wine', sw: 'Divai', icon: Icons.wine_bar_outlined),
    (value: 'Food', en: 'Food', sw: 'Chakula', icon: Icons.restaurant_rounded),
    (value: 'Shisha', en: 'Shisha', sw: 'Shisha', icon: Icons.air_rounded),
  ];

  static const _quickIcons = <IconData>[
    Icons.sports_bar_rounded,
    Icons.local_drink_rounded,
    Icons.wine_bar_rounded,
    Icons.liquor_rounded,
    Icons.local_bar_rounded,
    Icons.restaurant_rounded,
    Icons.coffee_rounded,
  ];

  @override
  void initState() {
    super.initState();
    _stationId = _resolveStationForCategory(_category);
  }

  String? _resolveStationForCategory(String cat) {
    if (widget.stations.isEmpty) return null;
    final wantsKitchen = cat == 'Food' || cat == 'Chipsi';
    for (final s in widget.stations) {
      final isKitchen = s.stationType.toLowerCase() == 'kitchen' ||
          s.name.toLowerCase().contains('jiko') ||
          s.name.toLowerCase().contains('kitchen');
      if (wantsKitchen == isKitchen) {
        return s.id;
      }
    }
    return widget.stations.first.id;
  }

  String _currentStationLabel(bool sw) {
    final matched = widget.stations.where((st) => st.id == _stationId).firstOrNull;
    if (matched != null) return matched.name;
    return (_category == 'Food' || _category == 'Chipsi')
        ? (sw ? 'Jiko & Grill' : 'Kitchen')
        : (sw ? 'Kaunta Kuu' : 'Main Bar');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _costCtrl.dispose();
    _priceCtrl.dispose();
    _totPriceCtrl.dispose();
    _volumeCtrl.dispose();
    _crateCtrl.dispose();
    _totsCtrl.dispose();
    _minReorderCtrl.dispose();
    super.dispose();
  }

  void _onCategoryChanged(String cat) {
    final matched = _quickCategories.where((c) => c.value == cat).firstOrNull;
    setState(() {
      _category = cat;
      _stationId = _resolveStationForCategory(cat);
      if (matched != null) {
        _pickedIcon = matched.icon;
      }
      if (cat == 'Whisky' || cat == 'Cognac' || cat == 'Spirit' || cat == 'Wine') {
        _trackingMode = 'BottleAndTot';
        _unitType = 'BTL';
        _volumeCtrl.text = '750';
        _crateCtrl.text = '12';
        _allowTotSale = cat != 'Wine';
        _requiresEmpties = false;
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

  void _cycleIcon() {
    final idx = _quickIcons.indexOf(_pickedIcon);
    setState(() => _pickedIcon = _quickIcons[(idx + 1) % _quickIcons.length]);
  }

  void _handleNext() {
    final sw = widget.isSwahili;
    if (_step == 0) {
      if (_nameCtrl.text.trim().isEmpty) {
        setState(() => _error = sw ? 'Weka jina la bidhaa kwanza.' : 'Please enter item name first.');
        return;
      }
      setState(() {
        _error = null;
        _step = 1;
      });
    }
  }

  Future<void> _submit() async {
    final sw = widget.isSwahili;
    final name = _nameCtrl.text.trim();
    final price = double.tryParse(_priceCtrl.text.trim()) ?? 0;
    if (price <= 0) {
      setState(() => _error = sw ? 'Weka bei sahihi ya kuuza.' : 'Enter a valid selling price.');
      return;
    }

    final autoCode = 'BAR-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
    setState(() {
      _submitting = true;
      _error = null;
    });

    final isFood = _trackingMode == 'PortionOrService' ||
        _trackingMode == 'Portion' ||
        _category == 'Food' ||
        _category == 'Shisha';
    final res = await ApiService.createBarProduct(
      businessUnitId: widget.businessUnitId,
      code: autoCode,
      name: name,
      category: _category,
      unitType: _unitType,
      volumeMl: int.tryParse(_volumeCtrl.text.trim()) ?? 500,
      priceTzs: price,
      costPriceTzs: double.tryParse(_costCtrl.text.trim()) ?? 0,
      totSellingPriceTzs:
          _allowTotSale ? (double.tryParse(_totPriceCtrl.text.trim()) ?? 0) : 0,
      initialMainStoreUnits: isFood ? 0 : _startStock,
      initialFrontBarUnits: 0,
      minReorderPoint: int.tryParse(_minReorderCtrl.text.trim()) ?? 12,
      defaultStationId: _stationId,
      trackingMode: _trackingMode,
      unitsPerCrate: int.tryParse(_crateCtrl.text.trim()) ?? 24,
      totsPerBottle: int.tryParse(_totsCtrl.text.trim()) ?? 25,
      allowWholeBottleSale: true,
      allowTotSale: _allowTotSale,
      requiresEmptyBottleReturn: _requiresEmpties,
      imageUrl: '',
      allergenTags: '',
      isPopularQuickPick: false,
    );

    if (!mounted) return;
    setState(() => _submitting = false);

    if (res['success'] == true) {
      _savedName = name;
      _savedStation = _currentStationLabel(sw);
      _savedPrice = price;
      _savedStock = _startStock;
      await widget.onSuccess();
      if (!mounted) return;
      setState(() => _step = 2);
      widget.onNotify(sw ? '$name imeongezwa' : '$name added');
    } else {
      setState(() {
        _error = res['error']?.toString() ??
            (sw ? 'Imeshindwa kuhifadhi bidhaa.' : 'Failed to save item.');
      });
    }
  }

  void _resetForAnother() {
    setState(() {
      _step = 0;
      _error = null;
      _nameCtrl.clear();
      _priceCtrl.clear();
      _totPriceCtrl.clear();
      _costCtrl.clear();
      _totsCtrl.clear();
      _startStock = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;
    final catStyle = BarClassic.categoryStyle(_category);

    return MagiqueStepFormScaffold(
      title: sw ? 'Ongeza Bidhaa Mpya' : 'Add Menu Item',
      subtitle: sw ? 'Sajili kinywaji au chakula hatua kwa hatua' : 'Register beverage or food step by step',
      icon: _pickedIcon,
      iconColor: catStyle.accent,
      steps: sw
          ? const ['Bidhaa & Aina', 'Bei & Stoo', 'Tayari']
          : const ['Item & Category', 'Price & Stock', 'Done'],
      nextLabel: sw ? 'Endelea' : 'Next',
      currentStep: _step,
      errorMessage: _error,
      isSubmitting: _submitting,
      submitLabel: sw ? 'Hifadhi Bidhaa' : 'Save Item',
      addAnotherLabel: sw ? 'Ongeza Bidhaa Nyingine' : 'Add Another Item',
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
      onResetForAnother: _resetForAnother,
      child: _buildStepBody(sw, catStyle),
    );
  }

  Widget _buildStepBody(bool sw, ({Color tint, Color accent, IconData icon}) catStyle) {
    if (_step == 0) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              InkWell(
                onTap: _cycleIcon,
                borderRadius: AppRadius.radiusMd,
                child: Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: catStyle.tint,
                    borderRadius: AppRadius.radiusMd,
                    border: Border.all(
                      color: catStyle.accent.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Icon(_pickedIcon, size: 28, color: catStyle.accent),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _nameCtrl,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: sw ? 'Jina la Bidhaa *' : 'Item Name *',
                    hintText: 'Serengeti Lite 500ml',
                    border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            sw ? 'Chagua Aina (Kaunta inachaguliwa kiotomatiki)' : 'Select Category (Counter auto-matched)',
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _quickCategories.map((c) {
              final selected = _category == c.value;
              return ChoiceChip(
                showCheckmark: false,
                avatar: Icon(
                  c.icon,
                  size: 16,
                  color: selected ? Colors.white : AppColors.textPrimary,
                ),
                label: Text(
                  sw ? c.sw : c.en,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : AppColors.textPrimary,
                  ),
                ),
                selected: selected,
                selectedColor: AppColors.primaryBlue,
                backgroundColor: AppColors.subtleSurface,
                onSelected: (_) => _onCategoryChanged(c.value),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.primaryBlue.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: AppColors.primaryBlue.withValues(alpha: 0.22),
              ),
            ),
            child: Row(
              children: [
                const Icon(Icons.auto_awesome_rounded,
                    size: 16, color: AppColors.primaryBlue),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    sw
                        ? 'Kaunta (Kiotomatiki): ${_currentStationLabel(sw)}'
                        : 'Auto Counter: ${_currentStationLabel(sw)}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryBlue,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    if (_step == 1) {
      final isFood = _trackingMode == 'PortionOrService' ||
          _trackingMode == 'Portion' ||
          _category == 'Food' ||
          _category == 'Shisha';
      final canOfferTots = !isFood &&
          (_category == 'Whisky' ||
              _category == 'Spirit' ||
              _category == 'Wine' ||
              _category == 'Cognac');

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _priceCtrl,
            keyboardType: TextInputType.number,
            style: AppTypography.tabularStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
            decoration: InputDecoration(
              labelText: sw ? 'Bei ya Kuuza (TZS) *' : 'Sell Price (TZS) *',
              hintText: sw ? 'mf. 4000' : 'e.g. 4000',
              prefixText: 'TZS ',
              border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
            ),
          ),
          if (canOfferTots) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Material(type: MaterialType.transparency, child: SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(
                  sw ? 'Ruhusu Kuuza kwa Tot?' : 'Allow Selling by Tot?',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  sw
                      ? 'Washa kama kinywaji hiki kinauzwa pia kwa tot (30ml) mbali na chupa nzima'
                      : 'Enable to sell by single/double tot (30ml) in addition to full bottle',
                  style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                ),
                value: _allowTotSale,
                onChanged: (v) => setState(() => _allowTotSale = v),
              )),
            ),
            if (_allowTotSale) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: _totPriceCtrl,
                      keyboardType: TextInputType.number,
                      style: AppTypography.tabularStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                      decoration: InputDecoration(
                        labelText: sw ? 'Bei ya Tot (30ml)' : 'Tot Price (30ml)',
                        hintText: sw ? 'mf. 6000' : 'e.g. 6000',
                        prefixText: 'TZS ',
                        border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _totsCtrl,
                      keyboardType: TextInputType.number,
                      style: AppTypography.tabularStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                      decoration: InputDecoration(
                        labelText: sw ? 'Tots / Chupa' : 'Tots / Bottle',
                        hintText: '25',
                        border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
          const SizedBox(height: 16),
          if (isFood)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.successBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppColors.successGreen.withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.restaurant_rounded,
                      size: 18, color: AppColors.successGreen),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      sw
                          ? 'Chakula kinaandaliwa jikoni baada ya oda. Mfumo haufuatilii stock ya vyakula au viambato.'
                          : 'Food is prepared in the Kitchen on order. Food and ingredient stock are not tracked.',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            MagiqueQuickStepper(
              value: _startStock,
              min: 0,
              presets: const [6, 12, 24],
              unitLabel: _unitType,
              label: sw ? 'Stoo ya Mwanzo (Stoo Kuu)' : 'Starting Main Store Stock',
              onChanged: (v) => setState(() => _startStock = v),
            ),
          if (_category == 'Beer' || _category == 'SoftDrink') ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Material(type: MaterialType.transparency, child: SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(
                  sw ? 'Chupa ya Kurudisha (Kreti)?' : 'Returnable Glass Bottle?',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  sw
                      ? 'Zima kama ni kopo (Can) au chupa ya plastiki ya kutupa'
                      : 'Turn off for cans or disposable plastic bottles',
                  style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                ),
                value: _requiresEmpties,
                onChanged: (v) => setState(() => _requiresEmpties = v),
              )),
            ),
          ],
        ],
      );
    }

    return MagiqueStepDoneView(
      title: sw ? 'Bidhaa Imehifadhiwa!' : 'Item Added Successfully!',
      subtitle: sw
          ? 'Sasa inapatikana kwenye menyu na POS.'
          : 'Now available on the menu and POS.',
      summaryItems: [
        MapEntry(sw ? 'Bidhaa' : 'Item', _savedName),
        MapEntry(sw ? 'Kaunta' : 'Counter', _savedStation),
        MapEntry(sw ? 'Bei ya Kuuza' : 'Sell Price',
            'TZS ${_savedPrice.toStringAsFixed(0)}'),
        if (_trackingMode == 'PortionOrService' ||
            _trackingMode == 'Portion' ||
            _category == 'Food' ||
            _category == 'Shisha')
          MapEntry(sw ? 'Uandaaji' : 'Preparation',
              sw ? 'Jikoni (kwa oda)' : 'Kitchen (made to order)')
        else
          MapEntry(sw ? 'Stoo ya Mwanzo' : 'Starting Stock',
              '$_savedStock $_unitType'),
      ],
    );
  }
}
