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

class OpticalScannerModal extends StatefulWidget {
  final AppState state;
  final Function(AssetItem asset) onAssetSelected;

  const OpticalScannerModal({
    super.key,
    required this.state,
    required this.onAssetSelected,
  });

  static void show(
    BuildContext context,
    AppState state,
    Function(AssetItem asset) onAssetSelected,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => OpticalScannerModal(
        state: state,
        onAssetSelected: onAssetSelected,
      ),
    );
  }

  @override
  State<OpticalScannerModal> createState() => _OpticalScannerModalState();
}

class _OpticalScannerModalState extends State<OpticalScannerModal> {
  static const String _listenerId = 'optical_scanner_modal';

  final TextEditingController _manualInputCtrl = TextEditingController();
  AssetItem? _matchedAsset;
  bool _isSearching = false;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    HardwareScannerService.instance.initialize();
    HardwareScannerService.instance.registerListener(_listenerId, _handleIncomingBarcode);
  }

  @override
  void dispose() {
    HardwareScannerService.instance.unregisterListener(_listenerId);
    _manualInputCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleIncomingBarcode(String rawCode) async {
    final query = rawCode.trim();
    if (query.isEmpty) return;

    if (mounted) {
      _manualInputCtrl.text = query;
      setState(() {
        _isSearching = true;
        _statusMessage = null;
      });
    }

    // 1. Check local registry first for instant match
    final localMatch = widget.state.lookupAssetByScan(query);
    if (localMatch != null) {
      if (!mounted) return;
      setState(() {
        _matchedAsset = localMatch;
        _isSearching = false;
        _statusMessage = null;
      });
      return;
    }

    // 2. Fall back to live backend lookup API when authenticated
    if (ApiService.hasActiveSession) {
      final apiData = await ApiService.lookupAsset(query);
      if (!mounted) return;
      if (apiData != null) {
        final hydrated = AssetItem(
          id: (apiData['id'] ?? query).toString(),
          businessUnitId: (apiData['businessUnitId'] ?? '').toString(),
          businessUnitName: (apiData['businessUnitName'] ?? 'Magique Group').toString(),
          code: (apiData['code'] ?? query).toString(),
          shortTag: (apiData['shortTag'] ?? apiData['code'] ?? query).toString(),
          name: (apiData['name'] ?? 'Unknown Asset').toString(),
          serialNumber: (apiData['serialNumber'] ?? '').toString(),
          category: (apiData['category'] ?? 'General').toString(),
          trackingType: apiData['trackingType'] == 1
              ? AssetTrackingType.bulkQuantity
              : AssetTrackingType.serialized,
          totalQuantity: (apiData['totalQuantity'] as num?)?.toInt() ?? 1,
          availableQuantity: (apiData['availableQuantity'] as num?)?.toInt() ?? 1,
          valueTzs: (apiData['valueTzs'] as num?)?.toDouble() ?? 0,
          officeLocation: (apiData['officeLocation'] ?? '').toString(),
          storageLocationNote: apiData['storageLocationNote']?.toString(),
          status: (apiData['status'] ?? 'Available').toString(),
        );
        setState(() {
          _matchedAsset = hydrated;
          _isSearching = false;
          _statusMessage = null;
        });
        return;
      }
    }

    if (!mounted) return;
    setState(() {
      _matchedAsset = null;
      _isSearching = false;
      _statusMessage = widget.state.isSwahili
          ? 'Hakuna kifaa: "$query"'
          : 'Not found: "$query"';
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(widget.state.currentLanguage);
    final isSwahili = widget.state.isSwahili;
    final matched = _matchedAsset;

    final visibleQuickPick = widget.state.visibleAssets.take(4).toList();
    final demoTags = visibleQuickPick.isNotEmpty
        ? visibleQuickPick.map((a) => a.displayTag).toList()
        : ['MQ-CAM-01', 'MQ-LNS-01', 'MQ-MIC-01', 'MQ-MAC-01'];

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: AppRadius.radiusXl),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.primaryBlueTint,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.qr_code_scanner_rounded,
              color: AppColors.primaryBlue,
              size: 22,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  s.scannerTitle,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                MagiqueStatusBadge.trafficLight(
                  status: isSwahili ? 'Kiskani Tayari' : 'USB / BT Ready',
                  tone: TrafficLightTone.green,
                ),
              ],
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: Responsive.dialogWidth(context, maxWidth: 440),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Hardware Barcode Gun Status Banner
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.primaryBlue.withValues(alpha: 0.5), width: 1.5),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.successGreen.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.qr_code_scanner_rounded,
                      color: AppColors.successGreen,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: const BoxDecoration(
                                color: AppColors.successGreen,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                isSwahili ? 'KISKANI CHA USB / BT TAYARI' : 'USB / BT SCANNER READY',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.4,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          isSwahili
                              ? 'Skani stika au andika namba hapa chini'
                              : 'Scan barcode or type tag below',
                          style: const TextStyle(color: Colors.white70, fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.base),

            // Tap-to-Type Short Tag Input
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _manualInputCtrl,
                    autofocus: true,
                    textInputAction: TextInputAction.search,
                    onSubmitted: _handleIncomingBarcode,
                    decoration: InputDecoration(
                      labelText: isSwahili ? 'Stika / Serial' : 'Short Tag / Serial',
                      hintText: 'MQ-CAM-01',
                      prefixIcon: const Icon(Icons.qr_code_2_rounded, size: 18),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    onPressed: _isSearching
                        ? null
                        : () => _handleIncomingBarcode(_manualInputCtrl.text),
                    child: _isSearching
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : Text(isSwahili ? 'Tafuta' : 'Find'),
                  ),
                ),
              ],
            ),

            // Quick-Pick Asset Chips (Production-safe custom pills; ActionChips only in demo mode)
            if (visibleQuickPick.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                s.scannerDemoPrompt,
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: visibleQuickPick.map((asset) {
                  return InkWell(
                    onTap: () => _handleIncomingBarcode(asset.displayTag),
                    borderRadius: AppRadius.radiusPill,
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 48),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.subtleSurface,
                        borderRadius: AppRadius.radiusPill,
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.qr_code_2_rounded, size: 14, color: AppColors.primaryBlue),
                          const SizedBox(width: 6),
                          Text(
                            asset.displayTag,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 11.5,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ] else if (AppState.enableDemoMode) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                s.scannerDemoPrompt,
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: demoTags.map((tag) {
                  return ActionChip(
                    avatar: const Icon(Icons.qr_code_2_rounded, size: 14),
                    label: Text(tag, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 11)),
                    onPressed: () => _handleIncomingBarcode(tag),
                  );
                }).toList(),
              ),
            ],

            if (_statusMessage != null) ...[
              const SizedBox(height: AppSpacing.base),
              Container(
                width: double.infinity,
                padding: AppSpacing.paddingMd,
                decoration: BoxDecoration(
                  color: AppColors.dangerRedBg,
                  borderRadius: AppRadius.radiusMd,
                  border: Border.all(color: AppColors.dangerRed.withValues(alpha: 0.4)),
                ),
                child: Text(
                  _statusMessage!,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.dangerRed,
                  ),
                ),
              ),
            ],

            if (matched != null) ...[
              const SizedBox(height: AppSpacing.base),
              Container(
                padding: AppSpacing.paddingMd,
                decoration: BoxDecoration(
                  color: AppColors.successGreenBg,
                  borderRadius: AppRadius.radiusMd,
                  border: Border.all(color: AppColors.successGreen.withValues(alpha: 0.5)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.check_circle_rounded, color: AppColors.successGreen, size: 24),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(matched.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                          Text(
                            '${matched.displayTag} • ${matched.category}',
                            style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        SizedBox(
          height: 48,
          child: TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(s.btnClose),
          ),
        ),
        if (matched != null)
          SizedBox(
            height: 48,
            child: ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(context);
                widget.onAssetSelected(matched);
              },
              icon: const Icon(Icons.done_all, size: 16),
              label: Text(s.btnSelectThisAsset),
            ),
          ),
      ],
    );
  }
}
