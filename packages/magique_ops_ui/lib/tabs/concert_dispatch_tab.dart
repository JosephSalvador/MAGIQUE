import 'package:flutter/material.dart';
import 'package:magique_core/core/localization/app_strings.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_hardware/services/hardware_scanner_service.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/core/utils/responsive.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';
import 'package:magique_ui/shared/widgets/common_widgets.dart';
import '../components/minimal_gate_pass_dialog.dart';

class ConcertDispatchTab extends StatefulWidget {
  final AppState state;
  final String? initialAssetId;
  final Function(String assetShortTag, int quantity) onNavigateToReturn;

  const ConcertDispatchTab({
    super.key,
    required this.state,
    this.initialAssetId,
    required this.onNavigateToReturn,
  });

  @override
  State<ConcertDispatchTab> createState() => _ConcertDispatchTabState();
}

class _ConcertDispatchTabState extends State<ConcertDispatchTab> {
  String? _selectedAssetToAdd;
  int _qtyToAdd = 1;
  final TextEditingController _gigNameController = TextEditingController();
  late final TextEditingController _custodianController;
  String _dispatchPurpose = 'GigOrProject';
  String? _borrowingBusinessUnitId;
  String _durationPreset = 'today';
  DateTime? _customReturnAt;

  DateTime? get _computedExpectedReturnAt {
    if (_dispatchPurpose == 'PersonalWorkTool') return null;
    final now = DateTime.now();
    switch (_durationPreset) {
      case '2h':
        return now.add(const Duration(hours: 2));
      case '4h':
        return now.add(const Duration(hours: 4));
      case 'today':
        final eod = DateTime(now.year, now.month, now.day, 17, 0);
        return eod.isAfter(now) ? eod : now.add(const Duration(hours: 4));
      case '3d':
        return now.add(const Duration(days: 3));
      case 'custom':
        return _customReturnAt ?? now.add(const Duration(days: 1));
      default:
        return null;
    }
  }

  String? get _computedDurationLabel {
    if (_dispatchPurpose == 'PersonalWorkTool') return 'Long-Term';
    switch (_durationPreset) {
      case '2h':
        return '2 hrs';
      case '4h':
        return '4 hrs';
      case 'today':
        return 'Today 17:00';
      case '3d':
        return '3 days';
      case 'custom':
        return 'Custom';
      default:
        return null;
    }
  }

  final List<ManifestStagedItem> _stagedManifest = [];

  @override
  void initState() {
    super.initState();
    final staff = _staffNames();
    _custodianController = TextEditingController(
      text: staff.isNotEmpty ? staff.first : widget.state.currentPersona.name,
    );
    _borrowingBusinessUnitId =
        widget.state.businessUnits.length > 1 ? widget.state.businessUnits[1].id : null;

    if (widget.initialAssetId != null) {
      final initial = widget.state.assets.where((a) => a.id == widget.initialAssetId).firstOrNull;
      if (initial != null) {
        final initialQty = initial.isSerialized ? 1 : 1.clamp(1, initial.computedAvailableQuantity);
        _stagedManifest.add(ManifestStagedItem(asset: initial, quantity: initialQty));
      }
    }

    HardwareScannerService.instance.registerListener('concert_dispatch_tab', (scannedBarcode) {
      if (!mounted) return;
      final sw = widget.state.isSwahili;
      final matched = widget.state.lookupAssetByScan(scannedBarcode);
      if (matched != null) {
        if (!matched.isAvailableInStore) {
          _showToast(
            sw ? '${matched.name} haipo stoo' : '${matched.name} not in store',
            isError: true,
          );
          return;
        }
        _stageAsset(matched);
      } else {
        _showToast(
          sw ? 'Haikupatikana: $scannedBarcode' : 'Not found: $scannedBarcode',
          isError: true,
        );
      }
    });
  }

  List<String> _staffNames() {
    final names = <String>{};
    for (final emp in widget.state.employees) {
      if (emp.name.trim().isNotEmpty) names.add(emp.name.trim());
    }
    if (widget.state.currentPersona.name.trim().isNotEmpty) {
      names.add(widget.state.currentPersona.name.trim());
    }
    return names.take(6).toList();
  }

  @override
  void dispose() {
    HardwareScannerService.instance.unregisterListener('concert_dispatch_tab');
    _gigNameController.dispose();
    _custodianController.dispose();
    super.dispose();
  }

  void _stageAsset(AssetItem asset, {int quantity = 1}) {
    final sw = widget.state.isSwahili;
    final existingIdx = _stagedManifest.indexWhere((m) => m.asset.id == asset.id);
    setState(() {
      if (existingIdx != -1) {
        if (asset.isSerialized) {
          _showToast(sw ? 'Tayari ipo: ${asset.displayTag}' : 'Already staged: ${asset.displayTag}');
          return;
        } else {
          final newQty = (_stagedManifest[existingIdx].quantity + quantity)
              .clamp(1, asset.computedAvailableQuantity);
          _stagedManifest[existingIdx].quantity = newQty;
          _showToast('${asset.name} (${newQty}x)');
        }
      } else {
        final initialQty =
            asset.isSerialized ? 1 : quantity.clamp(1, asset.computedAvailableQuantity);
        _stagedManifest.add(ManifestStagedItem(asset: asset, quantity: initialQty));
        _showToast('${asset.name} (${asset.displayTag})', isSuccess: true);
      }
    });
  }

  void _removeFromManifest(int index) {
    setState(() {
      _stagedManifest.removeAt(index);
    });
  }

  void _updateManifestQty(int index, int newQty) {
    setState(() {
      final item = _stagedManifest[index];
      if (item.asset.isSerialized) return;
      item.quantity = newQty.clamp(1, item.asset.computedAvailableQuantity);
    });
  }

  void _showToast(String message, {bool isSuccess = false, bool isError = false}) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              isError ? Icons.error_outline : (isSuccess ? Icons.check_circle : Icons.qr_code_scanner),
              color: Colors.white,
              size: 16,
            ),
            const SizedBox(width: 8),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: isError
            ? AppColors.dangerRed
            : (isSuccess ? AppColors.successGreen : AppColors.primaryBlue),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(widget.state.currentLanguage);
    final sw = widget.state.isSwahili;
    final availableAssets = widget.state.assets.where((a) => a.isAvailableInStore).toList();
    final activeDispatches =
        widget.state.assetCheckoutHistory.where((h) => h.returnedAt == null).toList();
    final staffChips = _staffNames();

    final totalStagedItems = _stagedManifest.fold<int>(0, (sum, m) => sum + m.quantity);
    final totalStagedValue = _stagedManifest.fold<double>(0.0, (sum, m) => sum + m.totalValue);

    final selectedAssetId = _selectedAssetToAdd ??
        (availableAssets.isNotEmpty ? availableAssets.first.id : null);
    final selectedAsset = availableAssets.where((a) => a.id == selectedAssetId).firstOrNull;
    final maxQty = selectedAsset?.computedAvailableQuantity ?? 1;

    return ResponsiveGrid(
      desktopColumns: 2,
      tabletColumns: 1,
      mobileColumns: 1,
      spacing: AppSpacing.lg,
      runSpacing: AppSpacing.lg,
      children: [
        // Left: Fast Check-Out Card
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
                    Container(
                      padding: AppSpacing.paddingSm,
                      decoration: BoxDecoration(
                        color: AppColors.primaryBlueTint,
                        borderRadius: AppRadius.radiusMd,
                      ),
                      child: const Icon(Icons.outbox_rounded, color: AppColors.primaryBlue, size: 22),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Text(
                        s.dispatchTitle,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                    ),
                    if (_stagedManifest.isNotEmpty)
                      SizedBox(
                        height: 48,
                        child: TextButton.icon(
                          onPressed: () => setState(() => _stagedManifest.clear()),
                          icon: const Icon(Icons.clear_all_rounded, size: 16, color: AppColors.dangerRed),
                          label: Text(
                            sw ? 'Futa' : 'Clear',
                            style: const TextStyle(color: AppColors.dangerRed, fontSize: 12),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),

                // Staff Recipient (Quick-Pick from real AppState employees + editable)
                Text(s.fieldCustodian, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                const SizedBox(height: AppSpacing.xxs),
                TextField(
                  controller: _custodianController,
                  decoration: InputDecoration(
                    hintText: sw ? 'Jina la mpokeaji' : 'Staff name',
                    prefixIcon: const Icon(Icons.person_outline_rounded, size: 18),
                    isDense: true,
                  ),
                ),
                if (staffChips.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: staffChips.map((name) {
                      final isSelected = _custodianController.text.trim() == name;
                      return ChoiceChip(
                        label: Text(name, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
                        selected: isSelected,
                        onSelected: (_) => setState(() => _custodianController.text = name),
                      );
                    }).toList(),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),

                // Purpose Chips
                Text(
                  sw ? 'Sababu' : 'Purpose',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    ChoiceChip(
                      label: Text(sw ? 'Tukio' : 'Event'),
                      selected: _dispatchPurpose == 'GigOrProject',
                      onSelected: (_) => setState(() => _dispatchPurpose = 'GigOrProject'),
                    ),
                    ChoiceChip(
                      label: Text(sw ? 'Kampuni Nyingine' : 'Company Loan'),
                      selected: _dispatchPurpose == 'InterCompanyLending',
                      onSelected: (_) => setState(() => _dispatchPurpose = 'InterCompanyLending'),
                    ),
                    ChoiceChip(
                      label: Text(sw ? 'Muda Mrefu (Staff)' : 'Long-Term (Staff)'),
                      selected: _dispatchPurpose == 'PersonalWorkTool',
                      onSelected: (_) => setState(() => _dispatchPurpose = 'PersonalWorkTool'),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),

                if (_dispatchPurpose != 'PersonalWorkTool') ...[
                  Text(
                    sw ? 'Muda wa Kurudi' : 'Return Duration',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      ChoiceChip(
                        label: Text(s.duration2Hours),
                        selected: _durationPreset == '2h',
                        onSelected: (_) => setState(() => _durationPreset = '2h'),
                      ),
                      ChoiceChip(
                        label: Text(s.duration4Hours),
                        selected: _durationPreset == '4h',
                        onSelected: (_) => setState(() => _durationPreset = '4h'),
                      ),
                      ChoiceChip(
                        label: Text(s.durationToday),
                        selected: _durationPreset == 'today',
                        onSelected: (_) => setState(() => _durationPreset = 'today'),
                      ),
                      ChoiceChip(
                        label: Text(sw ? 'Siku 3' : '3 days'),
                        selected: _durationPreset == '3d',
                        onSelected: (_) => setState(() => _durationPreset = '3d'),
                      ),
                      ChoiceChip(
                        label: Text(s.durationCustom),
                        selected: _durationPreset == 'custom',
                        onSelected: (_) async {
                          final now = DateTime.now();
                          final pickedDate = await showDatePicker(
                            context: context,
                            initialDate: _customReturnAt ?? now,
                            firstDate: now,
                            lastDate: now.add(const Duration(days: 365)),
                          );
                          if (pickedDate == null || !context.mounted) return;
                          final pickedTime = await showTimePicker(
                            context: context,
                            initialTime: TimeOfDay.fromDateTime(_customReturnAt ?? now.add(const Duration(hours: 2))),
                          );
                          final dt = DateTime(
                            pickedDate.year,
                            pickedDate.month,
                            pickedDate.day,
                            pickedTime?.hour ?? 17,
                            pickedTime?.minute ?? 0,
                          );
                          setState(() {
                            _durationPreset = 'custom';
                            _customReturnAt = dt;
                          });
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],

                if (_dispatchPurpose == 'InterCompanyLending') ...[
                  Text(
                    sw ? 'Kampuni' : 'Company',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.warningAmber),
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  DropdownButtonFormField<String>(
                    value: _borrowingBusinessUnitId,
                    isExpanded: true,
                    items: widget.state.businessUnits.map((bu) {
                      return DropdownMenuItem(value: bu.id, child: Text(bu.name));
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _borrowingBusinessUnitId = val);
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],

                // Event / Job (hidden for long-term staff custody)
                if (_dispatchPurpose != 'PersonalWorkTool') ...[
                  Text(s.fieldJobName, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  const SizedBox(height: AppSpacing.xxs),
                  TextField(
                    controller: _gigNameController,
                    decoration: InputDecoration(hintText: s.hintJobName, isDense: true),
                  ),
                  const SizedBox(height: AppSpacing.base),
                ],

                // Select Asset + Quick Stepper + Add Button
                DropdownButtonFormField<String>(
                  value: selectedAssetId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: s.fieldSelectAsset,
                    isDense: true,
                  ),
                  items: availableAssets.map((a) {
                    return DropdownMenuItem(
                      value: a.id,
                      child: Text(
                        '${a.displayTag} · ${a.name} (${a.computedAvailableQuantity})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setState(() {
                        _selectedAssetToAdd = val;
                        _qtyToAdd = 1;
                      });
                    }
                  },
                ),
                const SizedBox(height: AppSpacing.sm),

                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    if (selectedAsset != null && selectedAsset.isBulk)
                      Expanded(
                        child: MagiqueQuickStepper(
                          value: _qtyToAdd.clamp(1, maxQty),
                          min: 1,
                          max: maxQty,
                          onChanged: (v) => setState(() => _qtyToAdd = v),
                        ),
                      )
                    else
                      Expanded(
                        child: Text(
                          selectedAsset != null
                              ? '${selectedAsset.displayTag} · 1x'
                              : (sw ? 'Hakuna kifaa' : 'No asset'),
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                        ),
                      ),
                    const SizedBox(width: AppSpacing.sm),
                    SizedBox(
                      height: 48,
                      child: ElevatedButton.icon(
                        onPressed: selectedAsset == null
                            ? null
                            : () => _stageAsset(selectedAsset, quantity: _qtyToAdd),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.tealAccent,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                        ),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: Text(sw ? 'Ongeza' : 'Add'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.base),

                // Staged List
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.subtleSurface,
                    borderRadius: AppRadius.radiusMd,
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: const BoxDecoration(
                          border: Border(bottom: BorderSide(color: AppColors.borderLight)),
                        ),
                        child: Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          children: [
                            Text(
                              sw ? 'ORODHA (${_stagedManifest.length})' : 'DISPATCH LIST (${_stagedManifest.length})',
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.textMuted),
                            ),
                            Text(
                              formatTzs(totalStagedValue),
                              style: AppTypography.tabularStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primaryBlue,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_stagedManifest.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 22),
                          child: Center(
                            child: Column(
                              children: [
                                const Icon(Icons.qr_code_scanner_rounded, size: 28, color: AppColors.textMuted),
                                const SizedBox(height: 6),
                                Text(
                                  sw ? 'Skani au chagua kifaa' : 'Scan or add asset',
                                  style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        Column(
                          children: [
                            for (int idx = 0; idx < _stagedManifest.length; idx++) ...[
                              if (idx > 0) const Divider(height: 1),
                              Builder(
                                builder: (context) {
                                  final staged = _stagedManifest[idx];
                                  return Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                    child: Row(
                                      children: [
                                        AssetTagBadge(tag: staged.asset.displayTag, fontSize: 10.5),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            staged.asset.name,
                                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        if (staged.asset.isBulk)
                                          SizedBox(
                                            width: 148,
                                            child: MagiqueQuickStepper(
                                              value: staged.quantity,
                                              min: 1,
                                              max: staged.asset.computedAvailableQuantity,
                                              onChanged: (v) => _updateManifestQty(idx, v),
                                            ),
                                          )
                                        else
                                          Padding(
                                            padding: const EdgeInsets.symmetric(horizontal: 8),
                                            child: Text('${staged.quantity}x', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                                          ),
                                        IconButton(
                                          icon: const Icon(Icons.delete_outline, size: 18, color: AppColors.dangerRed),
                                          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                                          onPressed: () => _removeFromManifest(idx),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ],
                          ],
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.base),

                // Submit Button
                SizedBox(
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: _stagedManifest.isEmpty
                        ? null
                        : () => _handleBatchDispatchSubmit(s, totalStagedItems, totalStagedValue),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryBlue,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.verified_user_rounded, size: 18),
                    label: Text(
                      sw
                          ? '${s.btnDispatchWithPin} ($totalStagedItems)'
                          : 'Authorize & Dispatch ($totalStagedItems)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        // Right: Active Dispatches Card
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
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        s.activeDispatchesTitle,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    MagiqueStatusBadge.trafficLight(
                      status: sw ? '${activeDispatches.length} Nje' : '${activeDispatches.length} Out',
                      tone: activeDispatches.isEmpty ? TrafficLightTone.green : TrafficLightTone.amber,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.base),

                if (activeDispatches.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: Text(s.emptyDispatches)),
                  )
                else
                  for (final item in activeDispatches) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: AppColors.subtleSurface,
                        borderRadius: AppRadius.radiusMd,
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: TrafficLightTone.amber.background,
                              borderRadius: AppRadius.radiusXs,
                            ),
                            child: Text(
                              item.shortTag,
                              style: TextStyle(
                                color: TrafficLightTone.amber.foreground,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.assetName,
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  [
                                    '${item.quantity}x',
                                    s.custodianPrefix(item.custodianName),
                                    if (item.isLongTermCustody || item.purpose == 'PersonalWorkTool')
                                      s.badgeAssigned
                                    else if (item.expectedReturnDate != null)
                                      '${sw ? 'Rudi' : 'Due'} ${item.expectedReturnDate!.hour.toString().padLeft(2, '0')}:${item.expectedReturnDate!.minute.toString().padLeft(2, '0')}'
                                    else if (item.projectName != null && item.projectName!.isNotEmpty)
                                      item.projectName!,
                                  ].join(' · '),
                                  style: const TextStyle(color: AppColors.textSecondary, fontSize: 11.5),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.qr_code_2_rounded, size: 18, color: AppColors.primaryBlue),
                            tooltip: sw ? 'Pasi' : 'Gate Pass',
                            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                            onPressed: () {
                              final passNum = item.waybillNumber ?? 'WB-${DateTime.now().year}-${item.shortTag}';
                              MinimalGatePassDialog.show(
                                context: context,
                                waybillNumber: passNum,
                                custodian: item.custodianName,
                                gigName: item.projectName ?? (sw ? 'Kazi' : 'Event'),
                                issuedAt: item.dispatchedAt,
                                expectedReturnDate: item.expectedReturnDate,
                                issuedBy: widget.state.currentPersona.name,
                                language: widget.state.currentLanguage,
                                items: [
                                  GatePassItemPreview(
                                    tag: item.shortTag,
                                    name: item.assetName,
                                    quantity: item.quantity,
                                  ),
                                ],
                              );
                            },
                          ),
                          SizedBox(
                            height: 48,
                            child: TextButton(
                              onPressed: () => widget.onNavigateToReturn(item.shortTag, item.quantity),
                              child: Text(
                                (item.isLongTermCustody || item.purpose == 'PersonalWorkTool')
                                    ? s.btnReclaimAsset
                                    : s.btnReturnShort,
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _handleBatchDispatchSubmit(AppStrings s, int totalItems, double totalValue) {
    final sw = widget.state.isSwahili;
    final custodian = _custodianController.text.trim().isNotEmpty
        ? _custodianController.text.trim()
        : widget.state.currentPersona.name;
    final gigName = _dispatchPurpose == 'PersonalWorkTool'
        ? (sw ? 'Matumizi ya Muda Mrefu' : 'Long-Term Staff Custody')
        : (_gigNameController.text.trim().isNotEmpty
            ? _gigNameController.text.trim()
            : (sw ? 'Kazi ya Nje' : 'Field Event'));
    final dueAt = _computedExpectedReturnAt;
    final durLabel = _computedDurationLabel;

    final borrowingBU = widget.state.businessUnits
        .where((b) => b.id == _borrowingBusinessUnitId)
        .firstOrNull;

    _showEnterpriseManifestPinDialog(
      manifest: _stagedManifest,
      gigName: gigName,
      custodian: custodian,
      purpose: _dispatchPurpose,
      borrowingBU: borrowingBU,
      s: s,
      onConfirmed: () {
        widget.state.dispatchManifestBatch(
          items: List.from(_stagedManifest),
          custodianName: custodian,
          purpose: _dispatchPurpose,
          projectName: gigName,
          borrowingBusinessUnitId: borrowingBU?.id,
          borrowingBusinessUnitName: borrowingBU?.name,
          expectedReturnDate: dueAt,
          durationLabel: durLabel,
        );

        final dispatchedList = List<ManifestStagedItem>.from(_stagedManifest);
        setState(() {
          _stagedManifest.clear();
        });

        _showGatePassDialog(dispatchedList, gigName, custodian);
      },
    );
  }

  void _showGatePassDialog(List<ManifestStagedItem> items, String gigName, String custodian) {
    final sw = widget.state.isSwahili;
    final waybillNumber =
        'WB-${DateTime.now().year}-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';

    MinimalGatePassDialog.show(
      context: context,
      waybillNumber: waybillNumber,
      custodian: custodian,
      gigName: gigName,
      issuedAt: DateTime.now(),
      issuedBy: widget.state.currentPersona.name,
      language: widget.state.currentLanguage,
      items: items
          .map((m) => GatePassItemPreview(
                tag: m.asset.displayTag,
                name: m.asset.name,
                quantity: m.quantity,
                serialNumber: m.asset.isSerialized ? m.asset.serialNumber : null,
              ))
          .toList(),
      onPrint: () {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(sw ? 'Pasi imechapishwa' : 'Gate Pass printed'),
            backgroundColor: AppColors.successGreen,
          ),
        );
      },
    );
  }

  void _showEnterpriseManifestPinDialog({
    required List<ManifestStagedItem> manifest,
    required String gigName,
    required String custodian,
    required String purpose,
    BusinessUnit? borrowingBU,
    required AppStrings s,
    required VoidCallback onConfirmed,
  }) {
    final sw = widget.state.isSwahili;
    final storeKeeperPinCtrl = TextEditingController();
    final custodianPinCtrl = TextEditingController();
    String? errorMessage;
    bool isVerifying = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: AppRadius.radiusXl),
          title: Row(
            children: [
              Container(
                padding: AppSpacing.paddingSm,
                decoration: BoxDecoration(
                  color: AppColors.primaryBlueTint,
                  borderRadius: AppRadius.radiusMd,
                ),
                child: const Icon(Icons.security_rounded, color: AppColors.primaryBlue, size: 22),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(s.pinDialogTitle, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              ),
            ],
          ),
          content: SizedBox(
            width: Responsive.dialogWidth(ctx, maxWidth: 440),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: AppSpacing.paddingMd,
                  decoration: BoxDecoration(
                    color: AppColors.subtleSurface,
                    borderRadius: AppRadius.radiusMd,
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(gigName, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                      Text(
                        '$custodian · ${manifest.length} ${sw ? 'vifaa' : 'items'}',
                        style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                      ),
                      if (borrowingBU != null)
                        Text(
                          borrowingBU.name,
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.warningAmber),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.base),

                Text(s.pinLabelStoreKeeper, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                const SizedBox(height: AppSpacing.xxs),
                TextField(
                  controller: storeKeeperPinCtrl,
                  obscureText: true,
                  maxLength: 4,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(hintText: s.enterPin, counterText: ''),
                ),
                const SizedBox(height: AppSpacing.md),

                Text(s.pinLabelRecipient(custodian), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                const SizedBox(height: AppSpacing.xxs),
                TextField(
                  controller: custodianPinCtrl,
                  obscureText: true,
                  maxLength: 4,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(hintText: s.enterPin, counterText: ''),
                ),

                if (errorMessage != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(errorMessage!, style: const TextStyle(color: AppColors.dangerRed, fontSize: 11.5, fontWeight: FontWeight.w700)),
                ],
              ],
            ),
          ),
          actions: [
            SizedBox(
              height: 48,
              child: TextButton(
                onPressed: isVerifying ? null : () => Navigator.pop(ctx),
                child: Text(s.btnCancel),
              ),
            ),
            SizedBox(
              height: 48,
              child: ElevatedButton.icon(
                onPressed: isVerifying
                    ? null
                    : () async {
                        final skPin = storeKeeperPinCtrl.text.trim();
                        final custPin = custodianPinCtrl.text.trim();
                        final pinRegex = RegExp(r'^[0-9]{4}$');

                        if (!pinRegex.hasMatch(skPin) || !pinRegex.hasMatch(custPin)) {
                          setDlgState(() => errorMessage = s.pinInvalidMsg);
                          return;
                        }

                        if (!ApiService.hasActiveSession && !AppState.enableDemoMode) {
                          setDlgState(() => errorMessage = sw ? 'Ingia kwanza' : 'Sign in required');
                          return;
                        }

                        setDlgState(() {
                          isVerifying = true;
                          errorMessage = null;
                        });

                        if (ApiService.hasActiveSession) {
                          final skRes = await ApiService.verifyPin(
                            userId: widget.state.currentUserId,
                            pin: skPin,
                          );
                          if (!ctx.mounted) return;
                          if (skRes['success'] != true) {
                            setDlgState(() {
                              isVerifying = false;
                              errorMessage = '${s.pinLabelStoreKeeper}: ${skRes['message']}';
                            });
                            return;
                          }

                          final custodianEmp = widget.state.employees
                              .where((e) => e.name.toLowerCase() == custodian.toLowerCase())
                              .firstOrNull;
                          final custRes = await ApiService.verifyPin(
                            userId: custodianEmp?.id,
                            pin: custPin,
                          );
                          if (!ctx.mounted) return;
                          if (custRes['success'] != true) {
                            setDlgState(() {
                              isVerifying = false;
                              errorMessage = '$custodian: ${custRes['message']}';
                            });
                            return;
                          }
                        }

                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
                        onConfirmed();
                      },
                icon: isVerifying
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.verified, size: 16),
                label: Text(s.btnConfirmDispatch),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
