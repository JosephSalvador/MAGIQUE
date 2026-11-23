import 'package:flutter/material.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/models/app_models.dart';
import '../../../../core/services/api_service.dart';
import '../../../../core/state/app_state.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tokens/design_tokens.dart';
import '../../../../core/utils/responsive.dart';

class QuickRegisterTab extends StatefulWidget {
  final AppState state;
  final VoidCallback onRegistrationSuccess;

  const QuickRegisterTab({
    super.key,
    required this.state,
    required this.onRegistrationSuccess,
  });

  @override
  State<QuickRegisterTab> createState() => _QuickRegisterTabState();
}

class _QuickRegisterTabState extends State<QuickRegisterTab> {
  AssetClass _assetClass = AssetClass.mediaAndProduction;
  AssetTrackingType _trackingType = AssetTrackingType.serialized;
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _serialController = TextEditingController();
  final TextEditingController _valueController = TextEditingController(text: '3500000');
  final TextEditingController _qtyController = TextEditingController(text: '1');
  final TextEditingController _storageController = TextEditingController(text: 'Shelf A-1');
  final TextEditingController _customTagController = TextEditingController();
  final TextEditingController _plateController = TextEditingController();
  final TextEditingController _mileageController = TextEditingController(text: '0');
  final TextEditingController _processorController = TextEditingController();
  final TextEditingController _ramController = TextEditingController(text: '16');
  final TextEditingController _storageSsdController = TextEditingController(text: '512GB');
  final TextEditingController _voltageController = TextEditingController(text: '240V');
  final TextEditingController _refrigerantController = TextEditingController(text: 'R134a');
  final TextEditingController _lensMountController = TextEditingController(text: 'Sony E-Mount');
  final TextEditingController _usefulLifeYearsController = TextEditingController(text: '4');
  final TextEditingController _salvageValueController = TextEditingController(text: '0');
  String _category = 'Cameras';
  bool _isRegistering = false;

  @override
  void dispose() {
    _nameController.dispose();
    _serialController.dispose();
    _valueController.dispose();
    _qtyController.dispose();
    _storageController.dispose();
    _customTagController.dispose();
    _plateController.dispose();
    _mileageController.dispose();
    _processorController.dispose();
    _ramController.dispose();
    _storageSsdController.dispose();
    _voltageController.dispose();
    _refrigerantController.dispose();
    _lensMountController.dispose();
    _usefulLifeYearsController.dispose();
    _salvageValueController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(widget.state.currentLanguage);
    final nextNumber = widget.state.assets.length + 1;
    final suggestedTag = _trackingType == AssetTrackingType.bulkQuantity
        ? 'MQ-${_category.length >= 3 ? _category.substring(0, 3).toUpperCase() : "BLK"}-${nextNumber.toString().padLeft(2, '0')}'
        : 'MQ-${nextNumber.toString().padLeft(4, '0')}';

    return ResponsiveGrid(
      desktopColumns: 2,
      tabletColumns: 1,
      mobileColumns: 1,
      spacing: AppSpacing.lg,
      runSpacing: AppSpacing.lg,
      children: [
        // Registration Form Card
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadius.radiusLg,
            side: const BorderSide(color: AppColors.borderLight),
          ),
          child: Padding(
            padding: AppSpacing.paddingXl,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(Icons.bolt_rounded, color: AppColors.primaryBlue, size: 22),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        s.registerTitle,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  s.registerSubtitle,
                  style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                ),
                const SizedBox(height: AppSpacing.lg),

                // Tracking Mode Selector
                Row(
                  children: [
                    Expanded(
                      child: ChoiceChip(
                        avatar: const Icon(Icons.qr_code_2_rounded, size: 16),
                        label: Text(s.chipSerialized),
                        selected: _trackingType == AssetTrackingType.serialized,
                        onSelected: (val) {
                          if (val) setState(() => _trackingType = AssetTrackingType.serialized);
                        },
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: ChoiceChip(
                        avatar: const Icon(Icons.inventory_2_outlined, size: 16),
                        label: Text(s.chipBulk),
                        selected: _trackingType == AssetTrackingType.bulkQuantity,
                        onSelected: (val) {
                          if (val) setState(() => _trackingType = AssetTrackingType.bulkQuantity);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.base),

                // Universal Asset Class Selector
                Text(s.fieldAssetClass, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: AppSpacing.xxs),
                DropdownButtonFormField<AssetClass>(
                  value: _assetClass,
                  isExpanded: true,
                  items: [
                    AssetClass.mediaAndProduction,
                    AssetClass.itAndOffice,
                    AssetClass.hospitalityAndMachinery,
                    AssetClass.vehiclesAndFleet,
                    AssetClass.bulkAndConsumables,
                  ].map((ac) => DropdownMenuItem(
                    value: ac,
                    child: Text(s.assetClassLabel(ac), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  )).toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setState(() {
                        _assetClass = val;
                        if (val == AssetClass.vehiclesAndFleet) {
                          _category = 'Vehicles';
                        } else if (val == AssetClass.itAndOffice) {
                          _category = 'Computers';
                        } else if (val == AssetClass.hospitalityAndMachinery) {
                          _category = 'Hospitality Equipment';
                        } else if (val == AssetClass.bulkAndConsumables) {
                          _category = 'Cables & Staging';
                          _trackingType = AssetTrackingType.bulkQuantity;
                        } else {
                          _category = 'Cameras';
                        }
                      });
                    }
                  },
                ),
                const SizedBox(height: AppSpacing.md),

                // Name
                Text(s.fieldEquipmentName, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: AppSpacing.xxs),
                TextField(
                  controller: _nameController,
                  decoration: InputDecoration(hintText: s.hintEquipmentName),
                ),
                const SizedBox(height: AppSpacing.md),

                // Category & Qty
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s.fieldCategory, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                          const SizedBox(height: AppSpacing.xxs),
                          DropdownButtonFormField<String>(
                            value: _category,
                            isExpanded: true,
                            items: [
                              'Cameras',
                              'Audio & Sound',
                              'Lighting & Rigging',
                              'Computers',
                              'Cables & Staging',
                              'Vehicles',
                              'Hospitality Equipment',
                              'Instruments',
                            ].map((c) => DropdownMenuItem(value: c, child: Text(c, overflow: TextOverflow.ellipsis))).toList(),
                            onChanged: (val) {
                              if (val != null) setState(() => _category = val);
                            },
                          ),
                        ],
                      ),
                    ),
                    if (_trackingType == AssetTrackingType.bulkQuantity) ...[
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s.fieldQuantity, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                            const SizedBox(height: AppSpacing.xxs),
                            TextField(
                              controller: _qtyController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(hintText: '50'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: AppSpacing.md),

                // Serial & Valuation
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _trackingType == AssetTrackingType.serialized ? s.fieldSerialNumber : s.fieldBatchCode,
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: AppSpacing.xxs),
                          TextField(
                            controller: _serialController,
                            decoration: const InputDecoration(hintText: 'SN-8829104'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s.fieldValueTzs, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                          const SizedBox(height: AppSpacing.xxs),
                          TextField(
                            controller: _valueController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(hintText: '3,500,000'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),

                // Class-Specific Dynamic Specifications
                if (_assetClass == AssetClass.vehiclesAndFleet) ...[
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s.fieldPlateNumber, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                            const SizedBox(height: AppSpacing.xxs),
                            TextField(
                              controller: _plateController,
                              decoration: InputDecoration(hintText: s.hintPlateNumber),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s.fieldMileageKm, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                            const SizedBox(height: AppSpacing.xxs),
                            TextField(
                              controller: _mileageController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(hintText: '84000'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                ] else if (_assetClass == AssetClass.itAndOffice) ...[
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s.fieldProcessor, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                            const SizedBox(height: AppSpacing.xxs),
                            TextField(
                              controller: _processorController,
                              decoration: InputDecoration(hintText: s.hintProcessor),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s.fieldRamGb, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                            const SizedBox(height: AppSpacing.xxs),
                            TextField(
                              controller: _ramController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(hintText: '16'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s.fieldStorageSsd, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                            const SizedBox(height: AppSpacing.xxs),
                            TextField(
                              controller: _storageSsdController,
                              decoration: InputDecoration(hintText: s.hintStorageSsd),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                ] else if (_assetClass == AssetClass.hospitalityAndMachinery) ...[
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s.fieldVoltage, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                            const SizedBox(height: AppSpacing.xxs),
                            TextField(
                              controller: _voltageController,
                              decoration: InputDecoration(hintText: s.hintVoltage),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s.fieldRefrigerant, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                            const SizedBox(height: AppSpacing.xxs),
                            TextField(
                              controller: _refrigerantController,
                              decoration: InputDecoration(hintText: s.hintRefrigerant),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                ] else if (_assetClass == AssetClass.mediaAndProduction) ...[
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s.fieldLensMount, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                            const SizedBox(height: AppSpacing.xxs),
                            TextField(
                              controller: _lensMountController,
                              decoration: InputDecoration(hintText: s.hintLensMount),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],

                // Financial Depreciation & Salvage Row
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s.fieldDepreciationYears, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                          const SizedBox(height: AppSpacing.xxs),
                          TextField(
                            controller: _usefulLifeYearsController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(hintText: '4'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s.fieldSalvageValue, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                          const SizedBox(height: AppSpacing.xxs),
                          TextField(
                            controller: _salvageValueController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(hintText: '0'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),

                // Storage Rack
                Text(s.fieldStorageRack, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: AppSpacing.xxs),
                TextField(
                  controller: _storageController,
                  decoration: InputDecoration(hintText: s.hintStorageRack),
                ),
                const SizedBox(height: AppSpacing.lg),

                // Register Action
                ElevatedButton(
                  onPressed: _isRegistering ? null : () => _handleRegister(suggestedTag),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryBlue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                  ),
                  child: _isRegistering
                      ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.check_circle_outline_rounded, size: 18),
                            const SizedBox(width: AppSpacing.sm),
                            Text(s.btnRegisterItem(suggestedTag), style: const TextStyle(fontWeight: FontWeight.w700)),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ),

        // Physical Tag Preview Card
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadius.radiusLg,
            side: const BorderSide(color: AppColors.borderLight),
          ),
          child: Padding(
            padding: AppSpacing.paddingXl,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.previewStickerTitle,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  s.previewStickerSubtitle,
                  style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                ),
                const SizedBox(height: AppSpacing.xl),

                Container(
                  width: double.infinity,
                  padding: AppSpacing.paddingBase,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: AppRadius.radiusMd,
                    border: Border.all(color: Colors.black87, width: 2),
                  ),
                  child: Column(
                    children: [
                      Text(
                        (widget.state.currentPersona.businessUnitName ?? 'MAGIQUE GROUP').toUpperCase(),
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1.2),
                      ),
                      const Divider(color: Colors.black87, height: 16),
                      Text(
                        suggestedTag,
                        style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900, letterSpacing: 2),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _nameController.text.isNotEmpty ? _nameController.text : 'Sony Cinema Camera Body',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                      Text(
                        '${widget.state.isSwahili ? "AINA" : "CATEGORY"}: ${_category.toUpperCase()} • ${widget.state.isSwahili ? "STOO" : "LOCATION"}: ${widget.state.currentPersona.officeLocation ?? "Masaki Hub"}',
                        style: const TextStyle(fontSize: 9, color: Colors.black54),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _handleRegister(String suggestedTag) async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(widget.state.isSwahili ? 'Tafadhali andika jina la kifaa.' : 'Please enter equipment name.')),
      );
      return;
    }

    setState(() => _isRegistering = true);
    final valTzs = double.tryParse(_valueController.text.replaceAll(',', '')) ?? 0.0;
    final qty = int.tryParse(_qtyController.text) ?? 1;
    final buId = widget.state.currentPersona.businessUnitId ?? '11111111-1111-1111-1111-111111111111';
    final office = widget.state.currentPersona.officeLocation ?? 'Masaki Creative Hub';

    final Map<String, dynamic> classAttrs = {};
    if (_assetClass == AssetClass.vehiclesAndFleet) {
      if (_plateController.text.trim().isNotEmpty) classAttrs['plateNumber'] = _plateController.text.trim();
      final km = int.tryParse(_mileageController.text.trim());
      if (km != null) classAttrs['mileageKm'] = km;
    } else if (_assetClass == AssetClass.itAndOffice) {
      if (_processorController.text.trim().isNotEmpty) classAttrs['processor'] = _processorController.text.trim();
      if (_ramController.text.trim().isNotEmpty) classAttrs['ram'] = '${_ramController.text.trim()} GB';
      if (_storageSsdController.text.trim().isNotEmpty) classAttrs['storage'] = _storageSsdController.text.trim();
    } else if (_assetClass == AssetClass.hospitalityAndMachinery) {
      if (_voltageController.text.trim().isNotEmpty) classAttrs['voltage'] = _voltageController.text.trim();
      if (_refrigerantController.text.trim().isNotEmpty) classAttrs['refrigerant'] = _refrigerantController.text.trim();
    } else if (_assetClass == AssetClass.mediaAndProduction) {
      if (_lensMountController.text.trim().isNotEmpty) classAttrs['lensMount'] = _lensMountController.text.trim();
    }

    final lifespanYears = int.tryParse(_usefulLifeYearsController.text.trim()) ?? 4;
    final usefulLifeMonths = lifespanYears * 12;
    final salvageTzs = double.tryParse(_salvageValueController.text.replaceAll(',', '')) ?? 0.0;

    widget.state.quickRegisterAsset(
      name: name,
      serialNumber: _serialController.text.trim(),
      category: _category,
      valueTzs: valTzs,
      officeLocation: office,
      trackingType: _trackingType,
      assetClass: _assetClass,
      salvageValueTzs: salvageTzs,
      usefulLifeMonths: usefulLifeMonths,
      classAttributes: classAttrs,
      totalQuantity: qty,
      storageLocationNote: _storageController.text.trim(),
      customShortTag: _customTagController.text.trim(),
    );

    // Sync to PostgreSQL Backend API
    await ApiService.quickRegisterAsset(
      businessUnitId: buId,
      name: name,
      serialNumber: _serialController.text.trim(),
      category: _category,
      valueTzs: valTzs,
      officeLocation: office,
      trackingType: _trackingType.name,
      assetClass: _assetClass.index,
      salvageValueTzs: salvageTzs,
      usefulLifeMonths: usefulLifeMonths,
      classAttributes: classAttrs,
      totalQuantity: qty,
      storageLocationNote: _storageController.text.trim(),
      customShortTag: _customTagController.text.trim(),
    );

    if (mounted) {
      setState(() => _isRegistering = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(widget.state.isSwahili
              ? 'Kifaa "$name" kimesajiliwa salama kwa stika $suggestedTag!'
              : 'Equipment "$name" registered successfully with tag $suggestedTag!'),
          backgroundColor: AppColors.successGreen,
        ),
      );
      widget.onRegistrationSuccess();
    }
  }
}
