import 'package:flutter/material.dart';
import 'package:magique_core/core/localization/app_strings.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_hardware/services/hardware_scanner_service.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/core/utils/responsive.dart';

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
  bool _isTorchOn = false;
  bool _isFrontCamera = false;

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
    final isMobile = Responsive.isMobile(context);
    final isTablet = Responsive.isTablet(context);
    final isHandheld = isMobile || isTablet;
    final isSwahili = widget.state.isSwahili;

    final String deviceBadge;
    final IconData deviceIcon;
    final Color deviceColor;

    if (isTablet) {
      deviceBadge = isSwahili ? 'Tablet ya Stoo (Kamera ya Nyuma)' : 'Warehouse Tablet (Camera Sensor)';
      deviceIcon = Icons.tablet_android_rounded;
      deviceColor = AppColors.tealAccent;
    } else if (isMobile) {
      deviceBadge = isSwahili ? 'Simu ya Mkononi (Kamera)' : 'Handheld Mobile (Camera Lens)';
      deviceIcon = Icons.phone_android_rounded;
      deviceColor = AppColors.successGreen;
    } else {
      deviceBadge = isSwahili ? 'Kompyuta (USB / Bluetooth Barcode Gun)' : 'Desktop Workstation (Barcode Gun)';
      deviceIcon = Icons.desktop_windows_rounded;
      deviceColor = AppColors.primaryBlue;
    }

    // Sample tags for instant 1-tap testing
    final quickTestTags = widget.state.visibleAssets.isNotEmpty
        ? widget.state.visibleAssets.take(4).map((a) => a.displayTag).toList()
        : ['MQ-CAM-01', 'MQ-LNS-01', 'MQ-MIC-01', 'MQ-MAC-01'];

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: AppRadius.radiusXl),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: deviceColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(deviceIcon, color: deviceColor, size: 22),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        isSwahili ? 'Kigunduzi cha Vifaa' : 'Asset Barcode Scanner',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: deviceColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: deviceColor.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(
                          color: deviceColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        deviceBadge,
                        style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: deviceColor),
                      ),
                    ],
                  ),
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
          children: [
            // Live Handheld Camera Viewfinder OR Workstation Barcode Gun View
            if (isHandheld)
              Container(
                height: 150,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: deviceColor, width: 1.5),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    const Icon(Icons.videocam_rounded, size: 48, color: Colors.white12),
                    Container(
                      width: 120,
                      height: 120,
                      decoration: BoxDecoration(
                        border: Border.all(color: AppColors.cyanAccent, width: 2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    Container(
                      width: 120,
                      height: 2,
                      decoration: BoxDecoration(
                        color: AppColors.dangerRed,
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.dangerRed.withValues(alpha: 0.8),
                            blurRadius: 4,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      top: 8,
                      left: 8,
                      right: 8,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.black54,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 5,
                                  height: 5,
                                  decoration: const BoxDecoration(
                                    color: AppColors.successGreen,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  _isFrontCamera ? 'FRONT LENS' : 'OPTICAL SENSOR',
                                  style: const TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              InkWell(
                                onTap: () => setState(() => _isTorchOn = !_isTorchOn),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: _isTorchOn ? AppColors.warningAmber : Colors.black54,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Icon(
                                    _isTorchOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
                                    size: 13,
                                    color: _isTorchOn ? Colors.black : Colors.white,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              InkWell(
                                onTap: () => setState(() => _isFrontCamera = !_isFrontCamera),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: Colors.black54,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: const Icon(Icons.flip_camera_ios_rounded, size: 13, color: Colors.white),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      bottom: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.black87,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          isSwahili
                              ? 'ELEKEZA KAMERA KWENYE STIKA YA QR'
                              : 'ALIGN EQUIPMENT QR CODE IN FRAME',
                          style: const TextStyle(color: Colors.white, fontSize: 8.5, fontWeight: FontWeight.w800, letterSpacing: 0.4),
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else
              Container(
                height: 140,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: const Color(0xFF0F172A),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.primaryBlue.withValues(alpha: 0.6), width: 1.5),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    const Icon(Icons.barcode_reader, size: 50, color: Colors.white12),
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.primaryBlue.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: AppColors.primaryBlue.withValues(alpha: 0.4)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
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
                              const Text(
                                'USB / BLUETOOTH SCANNER GUN READY',
                                style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 0.5),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          isSwahili
                              ? 'Bonyeza mtutu wa scanner ya USB kusoma stika'
                              : 'Pull trigger on physical scanner gun to capture tag',
                          style: const TextStyle(color: Colors.white70, fontSize: 11),
                        ),
                      ],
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
                    decoration: InputDecoration(
                      labelText: isSwahili ? 'Stika / Barcode / Serial' : 'Barcode / Short Tag / Serial',
                      hintText: 'e.g. MQ-CAM-01',
                      prefixIcon: const Icon(Icons.barcode_reader, size: 18),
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
                      : Text(isSwahili ? 'Tafuta' : 'Lookup'),
                ),
              ],
            ),

            if (AppState.enableDemoMode) ...[
              const SizedBox(height: AppSpacing.md),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  isSwahili ? 'Jaribu Barcode za Haraka (Bonyeza kupima):' : 'Quick Test Barcodes (Click to test):',
                  style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: quickTestTags.map((tag) {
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
