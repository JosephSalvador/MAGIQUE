import 'package:flutter/material.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/models/app_models.dart';
import '../../../../core/services/api_service.dart';
import '../../../../core/services/hardware_scanner_service.dart';
import '../../../../core/state/app_state.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tokens/design_tokens.dart';
import '../../../../core/utils/responsive.dart';

class OpticalScannerModal extends StatefulWidget {
  final AppState state;
  final Function(AssetItem asset) onAssetSelected;

  const OpticalScannerModal({
    super.key,
    required this.state,
    required this.onAssetSelected,
  });

  static void show(BuildContext context, AppState state, Function(AssetItem asset) onAssetSelected) {
    showDialog(
      context: context,
      builder: (ctx) => OpticalScannerModal(state: state, onAssetSelected: onAssetSelected),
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

    // 1. Check local in-memory registry first for instant zero-latency match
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
      _statusMessage = 'No asset matched tag or barcode "$query".';
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(widget.state.currentLanguage);
    final matched = _matchedAsset;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: AppRadius.radiusXl),
      title: Row(
        children: [
          Container(
            padding: AppSpacing.paddingSm,
            decoration: BoxDecoration(
              color: AppColors.primaryBlueTint,
              borderRadius: AppRadius.radiusMd,
            ),
            child: const Icon(Icons.qr_code_scanner_rounded, color: AppColors.primaryBlue),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.scannerTitle, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                Text(s.scannerSubtitle, style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
              ],
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: Responsive.dialogWidth(context, maxWidth: 440),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Live USB/Bluetooth Hardware Scanner Listener Banner
            Container(
              height: 150,
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.black,
                borderRadius: AppRadius.radiusLg,
                border: Border.all(color: AppColors.primaryBlue, width: 2),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  const Icon(Icons.qr_code_scanner_rounded, size: 64, color: Colors.white24),
                  Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      border: Border.all(color: AppColors.cyanAccent, width: 2),
                      borderRadius: AppRadius.radiusMd,
                    ),
                  ),
                  Container(
                    width: 120,
                    height: 2,
                    color: AppColors.dangerRed.withValues(alpha: 0.8),
                  ),
                  Positioned(
                    bottom: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xxs),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: AppRadius.radiusXs,
                      ),
                      child: const Text(
                        'HARDWARE USB / BLUETOOTH SCANNER ACTIVE — PULL TRIGGER OR ENTER TAG',
                        style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 0.5),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.base),

            // Manual Tag / Barcode Lookup Field
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _manualInputCtrl,
                    autofocus: true,
                    textInputAction: TextInputAction.search,
                    onSubmitted: _handleIncomingBarcode,
                    decoration: const InputDecoration(
                      labelText: 'Barcode / Short Tag / Serial',
                      hintText: 'e.g. MQ-CAM-001',
                      prefixIcon: Icon(Icons.barcode_reader, size: 18),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                ElevatedButton(
                  onPressed: _isSearching ? null : () => _handleIncomingBarcode(_manualInputCtrl.text),
                  child: _isSearching
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('Lookup'),
                ),
              ],
            ),

            if (AppState.enableDemoMode) ...[
              const SizedBox(height: AppSpacing.base),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  s.scannerDemoPrompt,
                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: AppColors.textSecondary),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: widget.state.assets.take(4).map((a) {
                  return ActionChip(
                    avatar: const Icon(Icons.qr_code, size: 14),
                    label: Text(a.displayTag, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 11)),
                    onPressed: () => _handleIncomingBarcode(a.displayTag),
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
                  color: AppColors.dangerBg,
                  borderRadius: AppRadius.radiusMd,
                  border: Border.all(color: AppColors.dangerRed.withValues(alpha: 0.4)),
                ),
                child: Text(
                  _statusMessage!,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.dangerRed),
                ),
              ),
            ],

            if (matched != null) ...[
              const SizedBox(height: AppSpacing.base),
              Container(
                padding: AppSpacing.paddingMd,
                decoration: BoxDecoration(
                  color: AppColors.successBg,
                  borderRadius: AppRadius.radiusMd,
                  border: Border.all(color: AppColors.successGreen.withValues(alpha: 0.5)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.check_circle, color: AppColors.successGreen, size: 24),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(matched.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                          Text('${matched.displayTag} • ${matched.category} • ${matched.status}', style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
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
        TextButton(onPressed: () => Navigator.pop(context), child: Text(s.btnClose)),
        if (matched != null)
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              widget.onAssetSelected(matched);
            },
            icon: const Icon(Icons.done_all, size: 16),
            label: Text(s.btnSelectThisAsset),
          ),
      ],
    );
  }
}
