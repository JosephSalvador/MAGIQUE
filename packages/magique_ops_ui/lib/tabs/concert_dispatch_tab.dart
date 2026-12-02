import 'package:flutter/material.dart';
import 'package:magique_core/core/localization/app_strings.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_hardware/services/hardware_scanner_service.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/core/utils/responsive.dart';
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
  final TextEditingController _qtyToAddController = TextEditingController(text: '1');
  final TextEditingController _gigNameController = TextEditingController(text: 'Mlimani City Concert');
  String _custodian = 'Peter John';
  String _dispatchPurpose = 'GigOrProject'; // 'GigOrProject', 'InterCompanyLending', 'PersonalWorkTool'
  String? _borrowingBusinessUnitId;

  // Active Multi-Item Manifest Staging Cart
  final List<ManifestStagedItem> _stagedManifest = [];

  @override
  void initState() {
    super.initState();
    _borrowingBusinessUnitId = widget.state.businessUnits.length > 1 ? widget.state.businessUnits[1].id : null;

    if (widget.initialAssetId != null) {
      final initial = widget.state.assets.where((a) => a.id == widget.initialAssetId).firstOrNull;
      if (initial != null) {
        // Stage directly without triggering ScaffoldMessenger in initState
        final initialQty = initial.isSerialized ? 1 : 1.clamp(1, initial.computedAvailableQuantity);
        _stagedManifest.add(ManifestStagedItem(asset: initial, quantity: initialQty));
      }
    }

    // Zero-Click Hardware Barcode Gun Listener
    HardwareScannerService.instance.registerListener('concert_dispatch_tab', (scannedBarcode) {
      if (!mounted) return;
      final matched = widget.state.lookupAssetByScan(scannedBarcode);
      if (matched != null) {
        if (!matched.isAvailableInStore) {
          _showToast('Item "${matched.name}" is not available in store (Checked out or under repair)!', isError: true);
          return;
        }
        _stageAsset(matched);
      } else {
        _showToast('Laser Gun: Scanned barcode "$scannedBarcode" not found in registry.', isError: true);
      }
    });
  }

  @override
  void dispose() {
    HardwareScannerService.instance.unregisterListener('concert_dispatch_tab');
    _qtyToAddController.dispose();
    _gigNameController.dispose();
    super.dispose();
  }

  void _stageAsset(AssetItem asset, {int quantity = 1}) {
    final existingIdx = _stagedManifest.indexWhere((m) => m.asset.id == asset.id);
    setState(() {
      if (existingIdx != -1) {
        if (asset.isSerialized) {
          _showToast('Serialized asset "${asset.displayTag}" is already staged in manifest.');
          return;
        } else {
          final newQty = (_stagedManifest[existingIdx].quantity + quantity).clamp(1, asset.computedAvailableQuantity);
          _stagedManifest[existingIdx].quantity = newQty;
          _showToast('Updated quantity for ${asset.name} (${newQty}x staged)');
        }
      } else {
        final initialQty = asset.isSerialized ? 1 : quantity.clamp(1, asset.computedAvailableQuantity);
        _stagedManifest.add(ManifestStagedItem(asset: asset, quantity: initialQty));
        _showToast('Staged "${asset.name} (${asset.displayTag})" into Manifest (${_stagedManifest.length} items staged)', isSuccess: true);
      }
    });
  }

  void _removeFromManifest(int index) {
    setState(() {
      _stagedManifest.removeAt(index);
    });
  }

  void _updateManifestQty(int index, int delta) {
    setState(() {
      final item = _stagedManifest[index];
      if (item.asset.isSerialized) return;
      final newQty = (item.quantity + delta).clamp(1, item.asset.computedAvailableQuantity);
      item.quantity = newQty;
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
        backgroundColor: isError ? AppColors.dangerRed : (isSuccess ? AppColors.successGreen : AppColors.primaryBlue),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(widget.state.currentLanguage);
    final availableAssets = widget.state.assets.where((a) => a.isAvailableInStore).toList();
    final activeDispatches = widget.state.assetCheckoutHistory.where((h) => h.returnedAt == null).toList();

    final totalStagedItems = _stagedManifest.fold<int>(0, (sum, m) => sum + m.quantity);
    final totalStagedValue = _stagedManifest.fold<double>(0.0, (sum, m) => sum + m.totalValue);

    return ResponsiveGrid(
      desktopColumns: 2,
      tabletColumns: 1,
      mobileColumns: 1,
      spacing: AppSpacing.lg,
      runSpacing: AppSpacing.lg,
      children: [
        // Manifest Dispatch Staging Station Card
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
                      child: const Icon(Icons.inventory_rounded, color: AppColors.primaryBlue, size: 22),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Check Out & Handover List',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Scan or pick items to check out and generate a handover slip',
                            style: TextStyle(color: AppColors.textMuted, fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                    if (_stagedManifest.isNotEmpty)
                      TextButton.icon(
                        onPressed: () => setState(() => _stagedManifest.clear()),
                        icon: const Icon(Icons.clear_all_rounded, size: 16, color: AppColors.dangerRed),
                        label: const Text('Clear', style: TextStyle(color: AppColors.dangerRed, fontSize: 12)),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),

                // Custodian & Purpose Row
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s.fieldCustodian, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                          const SizedBox(height: AppSpacing.xxs),
                          DropdownButtonFormField<String>(
                            value: _custodian,
                            isExpanded: true,
                            items: [
                              'Peter John (Driver / Transport)',
                              'Asha Daniel (Live Sound Engineer)',
                              'Joel Mrema (Lead Cameraman)',
                              'Baraka Peter (Editor / DIT)',
                              'Juma Rashid (Floor Supervisor)',
                            ].map((name) {
                              final short = name.split(' (')[0];
                              return DropdownMenuItem(value: short, child: Text(name, overflow: TextOverflow.ellipsis));
                            }).toList(),
                            onChanged: (val) {
                              if (val != null) setState(() => _custodian = val);
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      flex: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Dispatch Purpose', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                          const SizedBox(height: AppSpacing.xxs),
                          DropdownButtonFormField<String>(
                            value: _dispatchPurpose,
                            isExpanded: true,
                            items: const [
                              DropdownMenuItem(value: 'GigOrProject', child: Text('Gig / Event Production')),
                              DropdownMenuItem(value: 'InterCompanyLending', child: Text('Inter-Company Loan')),
                              DropdownMenuItem(value: 'PersonalWorkTool', child: Text('Personal Work Custody')),
                            ],
                            onChanged: (val) {
                              if (val != null) setState(() => _dispatchPurpose = val);
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),

                // If Inter-Company Loan: show borrowing subsidiary selector
                if (_dispatchPurpose == 'InterCompanyLending') ...[
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Borrowing Subsidiary Company', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.warningAmber)),
                      const SizedBox(height: AppSpacing.xxs),
                      DropdownButtonFormField<String>(
                        value: _borrowingBusinessUnitId,
                        isExpanded: true,
                        items: widget.state.businessUnits.map((bu) {
                          return DropdownMenuItem(
                            value: bu.id,
                            child: Text('${bu.name} (${bu.businessType})'),
                          );
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) setState(() => _borrowingBusinessUnitId = val);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],

                // Gig Name
                Text(s.fieldJobName, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                const SizedBox(height: AppSpacing.xxs),
                TextField(
                  controller: _gigNameController,
                  decoration: InputDecoration(hintText: s.hintJobName),
                ),
                const SizedBox(height: AppSpacing.lg),

                // Manual Add Asset Row
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: DropdownButtonFormField<String>(
                        value: _selectedAssetToAdd ?? (availableAssets.isNotEmpty ? availableAssets.first.id : null),
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Select Asset to Stage',
                          isDense: true,
                        ),
                        items: availableAssets.map((a) {
                          return DropdownMenuItem(
                            value: a.id,
                            child: Text(
                              '${a.displayTag} · ${a.name} (Avail: ${a.computedAvailableQuantity})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) setState(() => _selectedAssetToAdd = val);
                        },
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    SizedBox(
                      width: 65,
                      child: TextField(
                        controller: _qtyToAddController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Qty', isDense: true),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    ElevatedButton.icon(
                      onPressed: () {
                        final id = _selectedAssetToAdd ?? (availableAssets.isNotEmpty ? availableAssets.first.id : null);
                        if (id != null) {
                          final a = availableAssets.firstWhere((x) => x.id == id);
                          final qty = int.tryParse(_qtyToAddController.text) ?? 1;
                          _stageAsset(a, quantity: qty);
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.tealAccent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                      ),
                      icon: const Icon(Icons.add_shopping_cart_rounded, size: 16),
                      label: const Text('Stage'),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.base),

                // Staged Items Manifest Cart View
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
                          runSpacing: 4,
                          children: [
                            Text(
                              'STAGED ROAD MANIFEST (${_stagedManifest.length} items)',
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.textMuted, letterSpacing: 0.5),
                            ),
                            Text(
                              'Total Value: ${formatTzs(totalStagedValue)}',
                              style: AppTypography.tabularStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: AppColors.primaryBlue),
                            ),
                          ],
                        ),
                      ),
                      if (_stagedManifest.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 28),
                          child: Center(
                            child: Column(
                              children: [
                                Icon(Icons.qr_code_scanner_rounded, size: 32, color: AppColors.textMuted),
                                SizedBox(height: 6),
                                Text(
                                  'Manifest is empty. Pull laser gun trigger to scan equipment tags.',
                                  style: TextStyle(color: AppColors.textMuted, fontSize: 12),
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
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                    child: Row(
                                      children: [
                                        AssetTagBadge(tag: staged.asset.displayTag, fontSize: 10.5),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(staged.asset.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5), maxLines: 1, overflow: TextOverflow.ellipsis),
                                              Text(staged.asset.isBulk ? 'Bulk Stock' : 'SN: ${staged.asset.serialNumber}', style: const TextStyle(fontSize: 10.5, color: AppColors.textMuted)),
                                            ],
                                          ),
                                        ),
                                        if (staged.asset.isBulk) ...[
                                          IconButton(
                                            icon: const Icon(Icons.remove_circle_outline, size: 16),
                                            visualDensity: VisualDensity.compact,
                                            onPressed: () => _updateManifestQty(idx, -1),
                                          ),
                                          Text('${staged.quantity}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                                          IconButton(
                                            icon: const Icon(Icons.add_circle_outline, size: 16),
                                            visualDensity: VisualDensity.compact,
                                            onPressed: () => _updateManifestQty(idx, 1),
                                          ),
                                        ] else
                                          Padding(
                                            padding: const EdgeInsets.symmetric(horizontal: 8),
                                            child: Text('${staged.quantity}x', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                                          ),
                                        Text(formatTzs(staged.totalValue), style: AppTypography.tabularStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                                        IconButton(
                                          icon: const Icon(Icons.delete_outline, size: 16, color: AppColors.dangerRed),
                                          visualDensity: VisualDensity.compact,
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
                const SizedBox(height: AppSpacing.lg),

                // Submit Batch Dispatch Button
                ElevatedButton(
                  onPressed: _stagedManifest.isEmpty ? null : () => _handleBatchDispatchSubmit(s, totalStagedItems, totalStagedValue),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryBlue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.verified_user_rounded, size: 18),
                      const SizedBox(width: AppSpacing.sm),
                      Flexible(
                        child: Text(
                          'Authorize & Dispatch Manifest ($totalStagedItems Items · ${formatTzs(totalStagedValue)})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        // Active Dispatches Manifest (Grouped by Project / Gig)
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
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: AppColors.warningBg, borderRadius: AppRadius.radiusPill),
                      child: Text(
                        '${activeDispatches.length} Units in Field',
                        style: const TextStyle(color: AppColors.warningAmber, fontSize: 11, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  s.activeDispatchesSubtitle,
                  style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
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
                              color: item.purpose == 'InterCompanyLending' ? AppColors.purpleTint : AppColors.warningBg,
                              borderRadius: AppRadius.radiusXs,
                            ),
                            child: Text(
                              item.shortTag,
                              style: TextStyle(
                                color: item.purpose == 'InterCompanyLending' ? AppColors.purpleAccent : AppColors.warningAmber,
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
                                    if (item.projectName != null && item.projectName!.isNotEmpty) item.projectName!,
                                    if (item.borrowingBusinessUnitName != null) '[Loan to: ${item.borrowingBusinessUnitName}]',
                                  ].join(' · '),
                                  style: const TextStyle(color: AppColors.textSecondary, fontSize: 11.5),
                                ),
                              ],
                            ),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.qr_code_2_rounded, size: 18, color: AppColors.primaryBlue),
                                tooltip: 'View Gate Pass',
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                                onPressed: () {
                                  final passNum = item.waybillNumber ?? 'WB-${DateTime.now().year}-${item.shortTag}';
                                  MinimalGatePassDialog.show(
                                    context: context,
                                    waybillNumber: passNum,
                                    custodian: item.custodianName,
                                    gigName: item.projectName ?? 'Field Job',
                                    issuedAt: item.dispatchedAt,
                                    expectedReturnDate: item.expectedReturnDate,
                                    issuedBy: '${widget.state.currentPersona.name} (Store)',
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
                              const SizedBox(width: 4),
                              TextButton(
                                onPressed: () => widget.onNavigateToReturn(item.shortTag, item.quantity),
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                                  visualDensity: VisualDensity.compact,
                                ),
                                child: Text(s.btnReturnShort, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                              ),
                            ],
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
    final gigName = _gigNameController.text.trim().isNotEmpty
        ? _gigNameController.text.trim()
        : (widget.state.isSwahili ? 'Kazi ya Nje' : 'Field Job');

    final borrowingBU = widget.state.businessUnits.where((b) => b.id == _borrowingBusinessUnitId).firstOrNull;

    _showEnterpriseManifestPinDialog(
      manifest: _stagedManifest,
      gigName: gigName,
      custodian: _custodian,
      purpose: _dispatchPurpose,
      borrowingBU: borrowingBU,
      s: s,
      onConfirmed: () {
        widget.state.dispatchManifestBatch(
          items: List.from(_stagedManifest),
          custodianName: _custodian,
          purpose: _dispatchPurpose,
          projectName: gigName,
          borrowingBusinessUnitId: borrowingBU?.id,
          borrowingBusinessUnitName: borrowingBU?.name,
        );

        final dispatchedList = List<ManifestStagedItem>.from(_stagedManifest);
        setState(() {
          _stagedManifest.clear();
        });

        _showGatePassDialog(dispatchedList, gigName, _custodian, borrowingBU?.name);
      },
    );
  }

  void _showGatePassDialog(List<ManifestStagedItem> items, String gigName, String custodian, String? borrowingBU) {
    final waybillNumber = 'WB-${DateTime.now().year}-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';

    MinimalGatePassDialog.show(
      context: context,
      waybillNumber: waybillNumber,
      custodian: custodian,
      gigName: gigName,
      issuedAt: DateTime.now(),
      issuedBy: '${widget.state.currentPersona.name} (Store)',
      items: items.map((m) => GatePassItemPreview(
        tag: m.asset.displayTag,
        name: m.asset.name,
        quantity: m.quantity,
        serialNumber: m.asset.isSerialized ? m.asset.serialNumber : null,
      )).toList(),
      onPrint: () {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Gate Pass printed via ESC/POS receipt thermal printer!'),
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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.pinDialogTitle, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                    Text('Multi-Item Manifest Authorization (${manifest.length} item lines)', style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                  ],
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: Responsive.dialogWidth(ctx, maxWidth: 480),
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
                      Text('Job: $gigName', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                      Text('Recipient: $custodian · Total Item Lines: ${manifest.length}', style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
                      if (borrowingBU != null)
                        Text('Lending Target: ${borrowingBU.name}', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.warningAmber)),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.base),

                // Store Keeper PIN
                Text(s.pinLabelStoreKeeper, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                const SizedBox(height: AppSpacing.xxs),
                TextField(
                  controller: storeKeeperPinCtrl,
                  obscureText: true,
                  maxLength: 4,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(hintText: 'Enter 4-digit PIN', counterText: ''),
                ),
                const SizedBox(height: AppSpacing.md),

                // Custodian PIN
                Text(s.pinLabelRecipient(custodian), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                const SizedBox(height: AppSpacing.xxs),
                TextField(
                  controller: custodianPinCtrl,
                  obscureText: true,
                  maxLength: 4,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(hintText: 'Enter 4-digit PIN', counterText: ''),
                ),

                if (errorMessage != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(errorMessage!, style: const TextStyle(color: AppColors.dangerRed, fontSize: 11.5, fontWeight: FontWeight.w700)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: isVerifying ? null : () => Navigator.pop(ctx),
              child: Text(s.btnCancel),
            ),
            ElevatedButton.icon(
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
                        setDlgState(() => errorMessage = 'Active authenticated session is required for Dual-PIN handshake verification.');
                        return;
                      }

                      setDlgState(() {
                        isVerifying = true;
                        errorMessage = null;
                      });

                      if (ApiService.hasActiveSession) {
                        // 1. Verify Store Keeper PIN server-side via Argon2id vault
                        final skRes = await ApiService.verifyPin(
                          userId: widget.state.currentUserId,
                          pin: skPin,
                        );
                        if (!ctx.mounted) return;
                        if (skRes['success'] != true) {
                          setDlgState(() {
                            isVerifying = false;
                            errorMessage = 'Store Keeper PIN: ${skRes['message']}';
                          });
                          return;
                        }

                        // 2. Verify Custodian PIN server-side via Argon2id vault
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
                            errorMessage = 'Custodian ($custodian) PIN: ${custRes['message']}';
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
          ],
        ),
      ),
    );
  }
}
