import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:magique_core/core/localization/app_strings.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';
import 'package:magique_ui/shared/widgets/unsaved_changes_guard.dart';
import '../components/asset_sticker_preview.dart';

class _CategoryOption {
  final String key;
  final String en;
  final String sw;
  final IconData icon;

  const _CategoryOption({
    required this.key,
    required this.en,
    required this.sw,
    required this.icon,
  });
}

/// 30-Second Progressive-Disclosure Asset Registration & Edit Form.
///
/// Default quick intake exposes only 4 fast inputs:
/// 1. Category Icon & Chips
/// 2. Item Name
/// 3. MagiqueQuickStepper Qty (with Single/Bulk toggle)
/// 4. Place / Store Chip
///
/// All specialist, IT, vehicle, accounting, and barcode preview fields
/// sit collapsed under an optional "More Specs" / "Maelezo Zaidi" section.
class QuickRegisterTab extends StatefulWidget {
  final AppState state;
  final VoidCallback onRegistrationSuccess;
  final VoidCallback? onCancel;

  /// If provided, the form operates in EDIT mode for this asset.
  final AssetItem? assetToEdit;

  /// Whether this is rendered inside a Slide-Over Drawer / Bottom Sheet.
  final bool isDrawer;

  const QuickRegisterTab({
    super.key,
    required this.state,
    required this.onRegistrationSuccess,
    this.onCancel,
    this.assetToEdit,
    this.isDrawer = false,
  });

  /// Opens the form adaptively: Slide-Over Drawer on Desktop/Tablet, Bottom Sheet on Mobile.
  static Future<void> showAdaptive(
    BuildContext context,
    AppState state, {
    AssetItem? assetToEdit,
    VoidCallback? onRegistered,
  }) {
    final isMobile = MediaQuery.sizeOf(context).width < 768;

    if (isMobile) {
      return showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (ctx) => FractionallySizedBox(
          heightFactor: 0.90,
          child: Container(
            decoration: const BoxDecoration(
              color: AppColors.cardSurface,
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: SafeArea(
              top: false,
              child: QuickRegisterTab(
                state: state,
                isDrawer: true,
                assetToEdit: assetToEdit,
                onCancel: () => Navigator.of(ctx).pop(),
                onRegistrationSuccess: () {
                  Navigator.of(ctx).pop();
                  onRegistered?.call();
                },
              ),
            ),
          ),
        ),
      );
    }

    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close',
      barrierColor: const Color(0xFF0A1628).withValues(alpha: 0.40),
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (ctx, _, __) {
        final width = (MediaQuery.sizeOf(ctx).width * 0.92).clamp(420.0, 520.0);
        return Align(
          alignment: Alignment.centerRight,
          child: Material(
            color: AppColors.cardSurface,
            child: Container(
              width: width,
              height: double.infinity,
              decoration: const BoxDecoration(
                border: Border(left: BorderSide(color: AppColors.borderLight)),
                boxShadow: [
                  BoxShadow(
                    color: Color(0x1A000000),
                    blurRadius: 24,
                    offset: Offset(-4, 0),
                  ),
                ],
              ),
              child: QuickRegisterTab(
                state: state,
                isDrawer: true,
                assetToEdit: assetToEdit,
                onCancel: () => Navigator.of(ctx).pop(),
                onRegistrationSuccess: () {
                  Navigator.of(ctx).pop();
                  onRegistered?.call();
                },
              ),
            ),
          ),
        );
      },
      transitionBuilder: (ctx, animation, _, child) {
        final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
        return SlideTransition(
          position: Tween<Offset>(begin: const Offset(1, 0), end: Offset.zero).animate(curved),
          child: child,
        );
      },
    );
  }

  @override
  State<QuickRegisterTab> createState() => _QuickRegisterTabState();
}

class _QuickRegisterTabState extends State<QuickRegisterTab> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final FocusNode _nameFocus = FocusNode();

  static const List<_CategoryOption> _categoryOptions = [
    _CategoryOption(key: 'IT & Computers', en: 'IT & Office', sw: 'Kompyuta', icon: Icons.laptop_mac_rounded),
    _CategoryOption(key: 'Furniture & Fixtures', en: 'Furniture', sw: 'Samani', icon: Icons.chair_rounded),
    _CategoryOption(key: 'Vehicles & Fleet', en: 'Vehicles', sw: 'Magari', icon: Icons.directions_car_rounded),
    _CategoryOption(key: 'Kitchen & Bar Equipment', en: 'Bar & Kitchen', sw: 'Baa & Jiko', icon: Icons.kitchen_rounded),
    _CategoryOption(key: 'Power & Machinery', en: 'Power', sw: 'Mitambo', icon: Icons.bolt_rounded),
    _CategoryOption(key: 'Sound & Stage', en: 'Sound', sw: 'Sauti', icon: Icons.speaker_rounded),
    _CategoryOption(key: 'Cameras & Media', en: 'Media', sw: 'Media', icon: Icons.movie_creation_rounded),
    _CategoryOption(key: 'Bulk Event Supplies', en: 'Supplies', sw: 'Vya Jumla', icon: Icons.inventory_2_rounded),
  ];

  static const List<({String en, String sw})> _placePresets = [
    (en: 'Main Store', sw: 'Stoo Kuu'),
    (en: 'Main Bar', sw: 'Baa Kuu'),
    (en: 'Studio', sw: 'Studio'),
    (en: 'Reception', sw: 'Mapokezi'),
    (en: 'Yard', sw: 'Uwanja'),
  ];

  late List<String> _categories;
  late String _category;
  late String _selectedBusinessUnitId;
  AssetClass _assetClass = AssetClass.itAndOffice;
  AssetTrackingType _trackingType = AssetTrackingType.serialized;
  DepreciationMethod _depreciationMethod = DepreciationMethod.straightLine;
  int _qty = 1;

  // Core fast-intake controllers
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _serialController = TextEditingController();
  final TextEditingController _qtyController = TextEditingController(text: '1');
  final TextEditingController _placeController = TextEditingController();

  // Single progressive-disclosure toggle for all specialist/accounting/tech specs
  bool _showMoreSpecs = false;
  bool _showStickerPreview = false;

  // Optional financial controllers
  final TextEditingController _valueController = TextEditingController();
  final TextEditingController _usefulLifeYearsController = TextEditingController(text: '3');
  final TextEditingController _salvageValueController = TextEditingController();

  // Optional kit & notes controllers
  final TextEditingController _kitController = TextEditingController();
  final TextEditingController _conditionNotesController = TextEditingController();

  // Optional class-specific technical controllers (kept empty unless user types or edits)
  final TextEditingController _plateController = TextEditingController();
  final TextEditingController _mileageController = TextEditingController();
  final TextEditingController _processorController = TextEditingController();
  final TextEditingController _ramController = TextEditingController();
  final TextEditingController _storageSsdController = TextEditingController();
  final TextEditingController _voltageController = TextEditingController();
  final TextEditingController _refrigerantController = TextEditingController();
  final TextEditingController _lensMountController = TextEditingController();
  final TextEditingController _unitOfMeasureController = TextEditingController();
  final TextEditingController _reorderPointController = TextEditingController();

  bool _isSaving = false;
  bool _isDirty = false;

  Future<void> _handleAttemptClose() async {
    if (widget.onCancel == null) return;
    final proceed = await MagiqueUnsavedChangesGuard.confirmDiscard(
      context,
      hasUnsavedChanges: _isDirty && !_isSaving,
      isSwahili: widget.state.isSwahili,
    );
    if (proceed && mounted) {
      widget.onCancel!();
    }
  }

  @override
  void initState() {
    super.initState();

    _categories = _categoryOptions.map((c) => c.key).toList();
    _selectedBusinessUnitId = widget.state.currentBusinessUnit.id;

    if (widget.assetToEdit != null) {
      final a = widget.assetToEdit!;
      if (a.category.trim().isNotEmpty && !_categories.contains(a.category)) {
        _categories.insert(0, a.category);
      }
      _category = a.category.trim().isNotEmpty ? a.category : _categories.first;
      _selectedBusinessUnitId = a.businessUnitId;
      _nameController.text = a.name;
      _serialController.text = (a.serialNumber == 'N/A' || a.serialNumber == 'SN-PENDING') ? '' : a.serialNumber;
      _placeController.text = a.storageLocationNote ?? '';
      _trackingType = a.trackingType;
      _assetClass = a.assetClass;
      _depreciationMethod = a.depreciationMethod;
      _qty = a.totalQuantity.clamp(1, 100000);
      _qtyController.text = '$_qty';

      if (_serialController.text.isNotEmpty) {
        _showMoreSpecs = true;
      }

      if (a.valueTzs > 0) {
        _valueController.text = a.valueTzs.toStringAsFixed(0);
        _showMoreSpecs = true;
      }
      _usefulLifeYearsController.text = (a.usefulLifeMonths ~/ 12).clamp(1, 30).toString();
      if (a.salvageValueTzs > 0) {
        _salvageValueController.text = a.salvageValueTzs.toStringAsFixed(0);
        _showMoreSpecs = true;
      }

      if (a.conditionNotes != null && a.conditionNotes!.trim().isNotEmpty) {
        _conditionNotesController.text = a.conditionNotes!.trim();
        _showMoreSpecs = true;
      }

      if (a.classAttributes['kit'] is List) {
        final list = a.classAttributes['kit'] as List;
        if (list.isNotEmpty) {
          _kitController.text = list.map((e) => e.toString()).join(', ');
          _showMoreSpecs = true;
        }
      }

      _hydrateSpecField(a.classAttributes['plateNumber'], _plateController);
      _hydrateSpecField(a.classAttributes['mileageKm'], _mileageController);
      _hydrateSpecField(a.classAttributes['processor'], _processorController);
      if (a.classAttributes['ram'] != null) {
        final digits = a.classAttributes['ram'].toString().replaceAll(RegExp(r'[^0-9]'), '');
        if (digits.isNotEmpty) {
          _ramController.text = digits;
          _showMoreSpecs = true;
        }
      }
      _hydrateSpecField(a.classAttributes['storage'], _storageSsdController);
      _hydrateSpecField(a.classAttributes['voltage'], _voltageController);
      _hydrateSpecField(a.classAttributes['refrigerant'], _refrigerantController);
      _hydrateSpecField(a.classAttributes['lensMount'], _lensMountController);
      _hydrateSpecField(a.classAttributes['unitOfMeasure'], _unitOfMeasureController);
      _hydrateSpecField(a.classAttributes['reorderPoint'], _reorderPointController);
    } else {
      _category = _categories.first;
      _applyCategoryDefaults(_category, resetLife: true);
    }

    _nameController.addListener(_refreshPreview);
    _serialController.addListener(_refreshPreview);
  }

  void _hydrateSpecField(dynamic value, TextEditingController controller) {
    if (value != null && value.toString().trim().isNotEmpty) {
      controller.text = value.toString().trim();
      _showMoreSpecs = true;
    }
  }

  void _refreshPreview() {
    if (mounted && _showStickerPreview) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _nameController.removeListener(_refreshPreview);
    _serialController.removeListener(_refreshPreview);
    _nameFocus.dispose();
    for (final c in [
      _nameController,
      _serialController,
      _qtyController,
      _placeController,
      _valueController,
      _usefulLifeYearsController,
      _salvageValueController,
      _kitController,
      _conditionNotesController,
      _plateController,
      _mileageController,
      _processorController,
      _ramController,
      _storageSsdController,
      _voltageController,
      _refrigerantController,
      _lensMountController,
      _unitOfMeasureController,
      _reorderPointController,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String get _suggestedTag {
    if (widget.assetToEdit != null) {
      return widget.assetToEdit!.displayTag;
    }
    return widget.state.nextSuggestedTag(
      trackingType: _trackingType,
      category: _category,
    );
  }

  BusinessUnit get _selectedBusinessUnit {
    return widget.state.businessUnits.firstWhere(
      (b) => b.id == _selectedBusinessUnitId,
      orElse: () => widget.state.currentBusinessUnit,
    );
  }

  IconData _iconForCategory(String category) {
    for (final opt in _categoryOptions) {
      if (opt.key == category) return opt.icon;
    }
    switch (_classForCategory(category, _trackingType)) {
      case AssetClass.vehiclesAndFleet:
        return Icons.directions_car_rounded;
      case AssetClass.itAndOffice:
        return Icons.laptop_mac_rounded;
      case AssetClass.hospitalityAndMachinery:
        return Icons.precision_manufacturing_rounded;
      case AssetClass.bulkAndConsumables:
        return Icons.inventory_2_rounded;
      case AssetClass.mediaAndProduction:
      case AssetClass.all:
        return Icons.movie_creation_rounded;
    }
  }

  String _categoryChipLabel(String category, bool sw) {
    for (final opt in _categoryOptions) {
      if (opt.key == category) return sw ? opt.sw : opt.en;
    }
    return category;
  }

  void _applyCategoryDefaults(String category, {bool resetLife = false}) {
    _assetClass = _classForCategory(category, _trackingType);
    if (resetLife && widget.assetToEdit == null) {
      _usefulLifeYearsController.text = _defaultLifeYearsForClass(_assetClass).toString();
    }
  }

  int _defaultLifeYearsForClass(AssetClass ac) {
    switch (ac) {
      case AssetClass.itAndOffice:
        return 3;
      case AssetClass.vehiclesAndFleet:
      case AssetClass.hospitalityAndMachinery:
        return 5;
      case AssetClass.bulkAndConsumables:
        return 2;
      case AssetClass.mediaAndProduction:
      case AssetClass.all:
        return 4;
    }
  }

  AssetClass _classForCategory(String category, AssetTrackingType tracking) {
    final lower = category.trim().toLowerCase();
    if (lower.contains('vehicle') || lower.contains('fleet')) {
      return AssetClass.vehiclesAndFleet;
    }
    if (lower.contains('furniture') || lower.contains('fixture')) {
      return tracking == AssetTrackingType.bulkQuantity
          ? AssetClass.bulkAndConsumables
          : AssetClass.hospitalityAndMachinery;
    }
    if (RegExp(r'\bit\b').hasMatch(lower) ||
        lower.contains('computer') ||
        lower.contains('laptop') ||
        lower.contains('office')) {
      return AssetClass.itAndOffice;
    }
    if (lower.contains('kitchen') ||
        lower.contains('bar') ||
        lower.contains('hospitality') ||
        lower.contains('power') ||
        lower.contains('machinery') ||
        lower.contains('generator')) {
      return AssetClass.hospitalityAndMachinery;
    }
    if (lower.contains('bulk') || lower.contains('cable') || lower.contains('staging') || lower.contains('supplies')) {
      return AssetClass.bulkAndConsumables;
    }
    return AssetClass.mediaAndProduction;
  }

  String _serialHint(bool sw) {
    if (_trackingType == AssetTrackingType.bulkQuantity) {
      return sw ? 'mf. LOT-2026' : 'e.g. LOT-2026';
    }
    switch (_assetClass) {
      case AssetClass.vehiclesAndFleet:
        return 'T 482 DXP';
      case AssetClass.itAndOffice:
        return 'C02Z9183MD6R';
      default:
        return sw ? 'Hiari' : 'Optional';
    }
  }

  String? _validateName(String? v) {
    final t = (v ?? '').trim();
    if (t.isEmpty) {
      return widget.state.isSwahili ? 'Weka jina' : 'Name required';
    }
    if (t.length < 2) {
      return widget.state.isSwahili ? 'Jina fupi sana' : 'Too short';
    }
    return null;
  }

  String? _validateMoney(String? v) {
    final t = (v ?? '').replaceAll(',', '').trim();
    if (t.isEmpty) return null;
    final parsed = double.tryParse(t);
    if (parsed == null || parsed < 0) {
      return widget.state.isSwahili ? 'Namba si sahihi' : 'Invalid amount';
    }
    return null;
  }

  String? _validateSalvage(String? v) {
    final baseErr = _validateMoney(v);
    if (baseErr != null) return baseErr;
    final salvage = double.tryParse((v ?? '').replaceAll(',', '').trim()) ?? 0.0;
    final cost = double.tryParse(_valueController.text.replaceAll(',', '').trim()) ?? 0.0;
    if (cost > 0 && salvage > cost) {
      return widget.state.isSwahili ? 'Isizidi bei ya awali' : 'Exceeds cost';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(widget.state.currentLanguage);
    final sw = widget.state.isSwahili;
    final isEdit = widget.assetToEdit != null;
    final canPickBranch = !isEdit &&
        (widget.state.currentPersona.isGroupOwner || widget.state.currentPersona.scope == UserScope.global) &&
        widget.state.businessUnits.length > 1;

    final header = EnterpriseHeader(
      title: isEdit ? (sw ? 'Hariri Kifaa' : 'Edit Asset') : s.registerTitle,
      badge: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: AppColors.primaryBlueTint,
          borderRadius: BorderRadius.circular(5),
          border: Border.all(color: AppColors.primaryBlue.withValues(alpha: 0.3)),
        ),
        child: Text(
          _suggestedTag,
          style: AppTypography.tabularStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: AppColors.primaryBlue,
          ),
        ),
      ),
      onClose: widget.onCancel != null ? _handleAttemptClose : null,
    );

    final activeIcon = _iconForCategory(_category);

    final formBody = Form(
      key: _formKey,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      onChanged: () {
        if (!_isDirty && mounted) {
          setState(() => _isDirty = true);
        }
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Visual Icon + Category Chips (Photo/Icon-first fast tap)
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.primaryBlueTint,
                  borderRadius: AppRadius.radiusMd,
                  border: Border.all(color: AppColors.primaryBlue.withValues(alpha: 0.25)),
                ),
                child: Icon(activeIcon, size: 28, color: AppColors.primaryBlue),
              ),
              const SizedBox(width: 12),
              Expanded(child: _buildTrackingToggle(sw)),
            ],
          ),
          const SizedBox(height: 12),

          EnterpriseField(
            label: s.fieldCategory,
            required: true,
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final cat in _categories)
                  ChoiceChip(
                    avatar: Icon(
                      _iconForCategory(cat),
                      size: 15,
                      color: _category == cat ? Colors.white : AppColors.primaryBlue,
                    ),
                    label: Text(
                      _categoryChipLabel(cat, sw),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: _category == cat ? FontWeight.w700 : FontWeight.w600,
                        color: _category == cat ? Colors.white : AppColors.textPrimary,
                      ),
                    ),
                    selected: _category == cat,
                    selectedColor: AppColors.primaryBlue,
                    backgroundColor: Colors.white,
                    side: BorderSide(
                      color: _category == cat ? AppColors.primaryBlue : AppColors.borderLight,
                    ),
                    showCheckmark: false,
                    onSelected: (selected) {
                      if (!selected) return;
                      setState(() {
                        _category = cat;
                        _isDirty = true;
                        _applyCategoryDefaults(cat, resetLife: true);
                      });
                    },
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 2. Item Name (Required)
          EnterpriseField(
            label: s.fieldEquipmentName,
            required: true,
            child: TextFormField(
              controller: _nameController,
              focusNode: _nameFocus,
              autofocus: !isEdit,
              textCapitalization: TextCapitalization.words,
              validator: _validateName,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              decoration: enterpriseInputDecoration(
                hintText: s.hintEquipmentName,
                prefixIcon: activeIcon,
              ),
            ),
          ),
          const SizedBox(height: 14),

          // 3. Quick Stepper Qty
          MagiqueQuickStepper(
            label: s.fieldQuantity,
            value: _qty,
            min: 1,
            presets: const [5, 10, 25],
            additivePresets: true,
            onChanged: (next) {
              setState(() {
                _qty = next;
                _qtyController.text = '$next';
                _isDirty = true;
                if (next > 1 && _trackingType != AssetTrackingType.bulkQuantity) {
                  _trackingType = AssetTrackingType.bulkQuantity;
                  _applyCategoryDefaults(_category);
                }
              });
            },
          ),
          const SizedBox(height: 14),

          // 4. Place / Store Chip (Fast tap, optional)
          EnterpriseField(
            label: s.fieldStorageRack,
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final preset in _placePresets)
                  Builder(builder: (context) {
                    final placeText = sw ? preset.sw : preset.en;
                    final isSelected = _placeController.text.trim() == placeText;
                    return ChoiceChip(
                      avatar: Icon(
                        Icons.place_outlined,
                        size: 14,
                        color: isSelected ? Colors.white : AppColors.textSecondary,
                      ),
                      label: Text(
                        placeText,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                          color: isSelected ? Colors.white : AppColors.textPrimary,
                        ),
                      ),
                      selected: isSelected,
                      selectedColor: AppColors.primaryBlue,
                      backgroundColor: Colors.white,
                      side: BorderSide(
                        color: isSelected ? AppColors.primaryBlue : AppColors.borderLight,
                      ),
                      showCheckmark: false,
                      onSelected: (_) {
                        setState(() {
                          _placeController.text = isSelected ? '' : placeText;
                          _isDirty = true;
                        });
                      },
                    );
                  }),
              ],
            ),
          ),

          const SizedBox(height: 16),
          const Divider(height: 1, color: AppColors.borderLight),
          const SizedBox(height: 12),

          // ── Single Collapsible "More Specs" / "Maelezo Zaidi" Section ──
          _buildAccordion(
            isOpen: _showMoreSpecs,
            title: sw ? 'Maelezo Zaidi' : 'More Specs',
            icon: Icons.tune_rounded,
            onTap: () => setState(() => _showMoreSpecs = !_showMoreSpecs),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (canPickBranch) ...[
                  EnterpriseField(
                    label: sw ? 'Kampuni' : 'Company',
                    child: DropdownButtonFormField<String>(
                      value: _selectedBusinessUnitId,
                      isExpanded: true,
                      decoration: enterpriseInputDecoration(hintText: s.selectCompanyView),
                      items: [
                        for (final bu in widget.state.businessUnits)
                          DropdownMenuItem(
                            value: bu.id,
                            child: Text(
                              '${bu.name} (${bu.officeLocation})',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
                            ),
                          ),
                      ],
                      onChanged: (val) {
                        if (val != null) setState(() => _selectedBusinessUnitId = val);
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                Row(
                  children: [
                    Expanded(
                      child: EnterpriseField(
                        label: _trackingType == AssetTrackingType.bulkQuantity
                            ? s.fieldBatchCode
                            : (_assetClass == AssetClass.vehiclesAndFleet ? s.fieldPlateNumber : s.fieldSerialNumber),
                        child: TextFormField(
                          controller: _serialController,
                          style: const TextStyle(fontSize: 13, fontFamily: 'monospace', fontWeight: FontWeight.w600),
                          decoration: enterpriseInputDecoration(
                            hintText: _serialHint(sw),
                            prefixIcon: Icons.qr_code_rounded,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: EnterpriseField(
                        label: s.fieldStorageRack,
                        child: TextFormField(
                          controller: _placeController,
                          style: const TextStyle(fontSize: 13),
                          decoration: enterpriseInputDecoration(
                            hintText: s.hintStorageRack,
                            prefixIcon: Icons.place_outlined,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _buildClassSpecificForm(sw),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: EnterpriseField(
                        label: s.fieldValueTzs,
                        child: TextFormField(
                          controller: _valueController,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9,.]'))],
                          validator: _validateMoney,
                          style: AppTypography.tabularStyle(fontSize: 13, fontWeight: FontWeight.w700),
                          decoration: enterpriseInputDecoration(hintText: '0', prefixText: 'TZS '),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: EnterpriseField(
                        label: s.fieldDepreciationYears,
                        child: TextFormField(
                          controller: _usefulLifeYearsController,
                          keyboardType: TextInputType.number,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                          style: const TextStyle(fontSize: 13),
                          decoration: enterpriseInputDecoration(hintText: '4'),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: EnterpriseField(
                        label: s.fieldSalvageValue,
                        child: TextFormField(
                          controller: _salvageValueController,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9,.]'))],
                          validator: _validateSalvage,
                          style: AppTypography.tabularStyle(fontSize: 13),
                          decoration: enterpriseInputDecoration(hintText: '0', prefixText: 'TZS '),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: EnterpriseField(
                        label: sw ? 'Uchakavu' : 'Depreciation',
                        child: DropdownButtonFormField<DepreciationMethod>(
                          value: _depreciationMethod,
                          isExpanded: true,
                          decoration: enterpriseInputDecoration(),
                          items: [
                            for (final m in DepreciationMethod.values)
                              DropdownMenuItem(
                                value: m,
                                child: Text(_depreciationLabel(m, sw), style: const TextStyle(fontSize: 12)),
                              ),
                          ],
                          onChanged: (val) {
                            if (val != null) setState(() => _depreciationMethod = val);
                          },
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                EnterpriseField(
                  label: sw ? 'Vifaa Vya Pamoja' : 'Kit Items',
                  child: TextFormField(
                    controller: _kitController,
                    style: const TextStyle(fontSize: 13),
                    decoration: enterpriseInputDecoration(
                      hintText: sw ? 'mf. Chaja, Remote' : 'e.g. Charger, Remote',
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                EnterpriseField(
                  label: sw ? 'Maelezo ya Hali' : 'Condition Notes',
                  child: TextFormField(
                    controller: _conditionNotesController,
                    style: const TextStyle(fontSize: 13),
                    decoration: enterpriseInputDecoration(
                      hintText: sw ? 'mf. Mpya kabisa' : 'e.g. Brand new',
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                InkWell(
                  onTap: () => setState(() => _showStickerPreview = !_showStickerPreview),
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: AppColors.borderLight),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.qr_code_2_rounded, size: 16, color: AppColors.primaryBlue),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            s.previewStickerTitle,
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                        ),
                        Icon(
                          _showStickerPreview ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                          size: 18,
                          color: AppColors.textSecondary,
                        ),
                      ],
                    ),
                  ),
                ),
                if (_showStickerPreview) ...[
                  const SizedBox(height: 12),
                  Center(
                    child: AssetStickerPreview(
                      businessUnitName: _selectedBusinessUnit.name,
                      displayTag: _suggestedTag,
                      scanPayload: _suggestedTag,
                      itemName: _nameController.text.trim().isEmpty ? s.fieldEquipmentName : _nameController.text.trim(),
                      category: _category,
                      serialNumber: _serialController.text.trim().isEmpty ? 'N/A' : _serialController.text.trim(),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );

    final footer = Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: const BoxDecoration(
        color: AppColors.cardSurface,
        border: Border(top: BorderSide(color: AppColors.borderLight)),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        runSpacing: 8,
        spacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (widget.onCancel != null)
            TextButton(
              onPressed: _isSaving ? null : _handleAttemptClose,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.textSecondary,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              ),
              child: Text(s.cancelLabel, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
            )
          else
            const SizedBox.shrink(),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (!isEdit)
                OutlinedButton(
                  onPressed: _isSaving ? null : () => _submit(addAnother: true),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppColors.borderMedium),
                    foregroundColor: AppColors.textPrimary,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                  child: Text(
                    sw ? 'Hifadhi & Ongeza' : 'Save & Add',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
              ElevatedButton.icon(
                onPressed: _isSaving ? null : () => _submit(addAnother: false),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.successGreen,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                ),
                icon: _isSaving
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.check_circle_outline_rounded, size: 16),
                label: Text(
                  s.saveLabel,
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    final content = widget.isDrawer
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              header,
              const Divider(height: 1, color: AppColors.borderLight),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                  child: formBody,
                ),
              ),
              footer,
            ],
          )
        : Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 580),
              child: Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: AppRadius.radiusLg,
                  side: const BorderSide(color: AppColors.borderLight),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    header,
                    const Divider(height: 1, color: AppColors.borderLight),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                      child: formBody,
                    ),
                    footer,
                  ],
                ),
              ),
            ),
          );

    return MagiqueUnsavedChangesGuard(
      hasUnsavedChanges: _isDirty && !_isSaving,
      isSwahili: sw,
      onConfirmedDiscard: widget.onCancel,
      child: content,
    );
  }

  String _depreciationLabel(DepreciationMethod method, bool sw) {
    switch (method) {
      case DepreciationMethod.none:
        return sw ? 'Hakuna' : 'None';
      case DepreciationMethod.straightLine:
        return sw ? 'Sawa Kila Mwaka' : 'Straight-Line';
      case DepreciationMethod.decliningBalance:
        return sw ? 'Inayopungua' : 'Declining';
      case DepreciationMethod.unitsOfUsage:
        return sw ? 'Kwa Matumizi' : 'Usage';
    }
  }

  Widget _buildAccordion({
    required bool isOpen,
    required String title,
    required IconData icon,
    required VoidCallback onTap,
    required Widget child,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: isOpen ? AppColors.subtleSurface : Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Icon(icon, size: 16, color: isOpen ? AppColors.primaryBlue : AppColors.textSecondary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: isOpen ? AppColors.primaryBlue : AppColors.textPrimary,
                      ),
                    ),
                  ),
                  Icon(
                    isOpen ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                    size: 18,
                    color: AppColors.textSecondary,
                  ),
                ],
              ),
            ),
          ),
          if (isOpen)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 2, 12, 12),
              child: child,
            ),
        ],
      ),
    );
  }

  Widget _buildTrackingToggle(bool sw) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.subtleSurface,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Row(
        children: [
          Expanded(
            child: _SegmentPill(
              label: sw ? 'Kimoja' : 'Single',
              icon: Icons.qr_code_scanner_rounded,
              isSelected: _trackingType == AssetTrackingType.serialized,
              onTap: () => setState(() {
                _trackingType = AssetTrackingType.serialized;
                _qty = 1;
                _qtyController.text = '1';
                _applyCategoryDefaults(_category);
              }),
            ),
          ),
          const SizedBox(width: 3),
          Expanded(
            child: _SegmentPill(
              label: sw ? 'Vingi' : 'Bulk',
              icon: Icons.layers_outlined,
              isSelected: _trackingType == AssetTrackingType.bulkQuantity,
              onTap: () => setState(() {
                _trackingType = AssetTrackingType.bulkQuantity;
                _applyCategoryDefaults(_category);
              }),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClassSpecificForm(bool sw) {
    final s = AppStrings.of(widget.state.currentLanguage);
    switch (_assetClass) {
      case AssetClass.vehiclesAndFleet:
        return Row(
          children: [
            Expanded(
              child: EnterpriseField(
                label: s.fieldPlateNumber,
                child: TextFormField(
                  controller: _plateController,
                  decoration: enterpriseInputDecoration(hintText: s.hintPlateNumber),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: EnterpriseField(
                label: s.fieldMileageKm,
                child: TextFormField(
                  controller: _mileageController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: enterpriseInputDecoration(hintText: '64000'),
                ),
              ),
            ),
          ],
        );
      case AssetClass.itAndOffice:
        return Column(
          children: [
            EnterpriseField(
              label: s.fieldProcessor,
              child: TextFormField(
                controller: _processorController,
                decoration: enterpriseInputDecoration(hintText: s.hintProcessor),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: EnterpriseField(
                    label: s.fieldRamGb,
                    child: TextFormField(
                      controller: _ramController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: enterpriseInputDecoration(hintText: '16'),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: EnterpriseField(
                    label: s.fieldStorageSsd,
                    child: TextFormField(
                      controller: _storageSsdController,
                      decoration: enterpriseInputDecoration(hintText: s.hintStorageSsd),
                    ),
                  ),
                ),
              ],
            ),
          ],
        );
      case AssetClass.hospitalityAndMachinery:
        return Row(
          children: [
            Expanded(
              child: EnterpriseField(
                label: s.fieldVoltage,
                child: TextFormField(
                  controller: _voltageController,
                  decoration: enterpriseInputDecoration(hintText: s.hintVoltage),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: EnterpriseField(
                label: s.fieldRefrigerant,
                child: TextFormField(
                  controller: _refrigerantController,
                  decoration: enterpriseInputDecoration(hintText: s.hintRefrigerant),
                ),
              ),
            ),
          ],
        );
      case AssetClass.bulkAndConsumables:
        return Row(
          children: [
            Expanded(
              child: EnterpriseField(
                label: sw ? 'Kipimo' : 'Unit',
                child: TextFormField(
                  controller: _unitOfMeasureController,
                  decoration: enterpriseInputDecoration(hintText: sw ? 'Vipande' : 'Pieces'),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: EnterpriseField(
                label: sw ? 'Kiwango cha Chini' : 'Low Alert',
                child: TextFormField(
                  controller: _reorderPointController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: enterpriseInputDecoration(hintText: '5'),
                ),
              ),
            ),
          ],
        );
      case AssetClass.mediaAndProduction:
      default:
        return EnterpriseField(
          label: s.fieldLensMount,
          child: TextFormField(
            controller: _lensMountController,
            decoration: enterpriseInputDecoration(hintText: s.hintLensMount),
          ),
        );
    }
  }

  Map<String, dynamic> _buildClassAttributes() {
    final Map<String, dynamic> classAttrs = Map<String, dynamic>.from(widget.assetToEdit?.classAttributes ?? {});

    final kitText = _kitController.text.trim();
    if (kitText.isNotEmpty) {
      final items = kitText.split(RegExp(r'[,;\n]')).map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
      if (items.isNotEmpty) {
        classAttrs['kit'] = items;
      } else {
        classAttrs.remove('kit');
      }
    } else {
      classAttrs.remove('kit');
    }

    void putOrRemove(String key, String raw) {
      final t = raw.trim();
      if (t.isNotEmpty) {
        classAttrs[key] = t;
      } else {
        classAttrs.remove(key);
      }
    }

    switch (_assetClass) {
      case AssetClass.vehiclesAndFleet:
        putOrRemove('plateNumber', _plateController.text);
        final km = int.tryParse(_mileageController.text.trim());
        if (km != null) {
          classAttrs['mileageKm'] = km;
        } else {
          classAttrs.remove('mileageKm');
        }
        break;
      case AssetClass.itAndOffice:
        putOrRemove('processor', _processorController.text);
        final ram = _ramController.text.trim();
        if (ram.isNotEmpty) {
          classAttrs['ram'] = '$ram GB';
        } else {
          classAttrs.remove('ram');
        }
        putOrRemove('storage', _storageSsdController.text);
        break;
      case AssetClass.hospitalityAndMachinery:
        putOrRemove('voltage', _voltageController.text);
        putOrRemove('refrigerant', _refrigerantController.text);
        break;
      case AssetClass.bulkAndConsumables:
        putOrRemove('unitOfMeasure', _unitOfMeasureController.text);
        final reorder = int.tryParse(_reorderPointController.text.trim());
        if (reorder != null) {
          classAttrs['reorderPoint'] = reorder;
        } else {
          classAttrs.remove('reorderPoint');
        }
        break;
      case AssetClass.mediaAndProduction:
      default:
        putOrRemove('lensMount', _lensMountController.text);
        break;
    }

    return classAttrs;
  }

  void _resetForAnother() {
    _nameController.clear();
    _serialController.clear();
    _placeController.clear();
    _valueController.clear();
    _salvageValueController.clear();
    _kitController.clear();
    _conditionNotesController.clear();
    _plateController.clear();
    _mileageController.clear();
    _processorController.clear();
    _ramController.clear();
    _storageSsdController.clear();
    _voltageController.clear();
    _refrigerantController.clear();
    _lensMountController.clear();
    _unitOfMeasureController.clear();
    _reorderPointController.clear();
    _qty = 1;
    _qtyController.text = '1';
    setState(() => _showStickerPreview = false);
    _nameFocus.requestFocus();
  }

  Future<void> _submit({required bool addAnother}) async {
    if (_isSaving) return;
    final sw = widget.state.isSwahili;
    final isEdit = widget.assetToEdit != null;

    if (!(_formKey.currentState?.validate() ?? false)) {
      if (_validateName(_nameController.text) != null) {
        _nameFocus.requestFocus();
      } else if (_validateSalvage(_salvageValueController.text) != null) {
        setState(() => _showMoreSpecs = true);
      }
      return;
    }

    setState(() => _isSaving = true);

    final name = _nameController.text.trim();
    final valTzs = double.tryParse(_valueController.text.replaceAll(',', '').trim()) ?? 0.0;
    final qty = _trackingType == AssetTrackingType.bulkQuantity ? _qty : 1;
    final classAttrs = _buildClassAttributes();
    final lifespanYears = (int.tryParse(_usefulLifeYearsController.text.trim()) ?? _defaultLifeYearsForClass(_assetClass)).clamp(1, 50);
    final usefulLifeMonths = lifespanYears * 12;
    final salvageTzs = (double.tryParse(_salvageValueController.text.replaceAll(',', '').trim()) ?? 0.0)
        .clamp(0.0, valTzs > 0 ? valTzs : double.infinity);

    try {
      if (isEdit) {
        await widget.state.updateAsset(
          assetId: widget.assetToEdit!.id,
          name: name,
          serialNumber: _serialController.text.trim(),
          category: _category,
          valueTzs: valTzs,
          storageLocationNote: _placeController.text.trim(),
          trackingType: _trackingType,
          assetClass: _assetClass,
          classAttributes: classAttrs,
          totalQuantity: qty,
          salvageValueTzs: salvageTzs,
          usefulLifeMonths: usefulLifeMonths,
        );

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(sw ? '"$name" imesasishwa' : '"$name" updated'),
            backgroundColor: AppColors.successGreen,
            behavior: SnackBarBehavior.floating,
          ),
        );
        setState(() {
          _isSaving = false;
          _isDirty = false;
        });
        widget.onRegistrationSuccess();
        return;
      }

      final bu = _selectedBusinessUnit;
      final registered = await widget.state.quickRegisterAsset(
        businessUnitId: bu.id,
        businessUnitName: bu.name,
        officeLocation: bu.officeLocation,
        name: name,
        serialNumber: _serialController.text.trim(),
        category: _category,
        valueTzs: valTzs,
        trackingType: _trackingType,
        assetClass: _assetClass,
        depreciationMethod: _depreciationMethod,
        salvageValueTzs: salvageTzs,
        usefulLifeMonths: usefulLifeMonths,
        classAttributes: classAttrs,
        totalQuantity: qty,
        storageLocationNote: _placeController.text.trim(),
        conditionNotes: _conditionNotesController.text.trim(),
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            sw ? 'Imehifadhiwa (${registered.displayTag})' : 'Saved (${registered.displayTag})',
          ),
          backgroundColor: AppColors.successGreen,
          behavior: SnackBarBehavior.floating,
        ),
      );

      setState(() {
        _isSaving = false;
        _isDirty = false;
      });
      if (addAnother) {
        _resetForAnother();
      } else {
        widget.onRegistrationSuccess();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      final msg = e.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg.isNotEmpty ? msg : (sw ? 'Imeshindwa kuhifadhi' : 'Save failed')),
          backgroundColor: AppColors.dangerRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }
}

class _SegmentPill extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  const _SegmentPill({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
          decoration: BoxDecoration(
            color: isSelected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 3,
                      offset: const Offset(0, 1),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 15, color: isSelected ? AppColors.primaryBlue : AppColors.textMuted),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: isSelected ? AppColors.textPrimary : AppColors.textMuted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
