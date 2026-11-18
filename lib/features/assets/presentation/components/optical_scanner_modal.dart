import 'package:flutter/material.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/models/app_models.dart';
import '../../../../core/state/app_state.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tokens/design_tokens.dart';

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
  String _simulatedTag = '';

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(widget.state.currentLanguage);
    final matched = widget.state.lookupAssetByScan(_simulatedTag);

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
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Camera Reticle Viewfinder Simulation
            Container(
              height: 180,
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.black,
                borderRadius: AppRadius.radiusLg,
                border: Border.all(color: AppColors.primaryBlue, width: 2),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  const Icon(Icons.videocam_outlined, size: 70, color: Colors.white24),
                  Container(
                    width: 140,
                    height: 140,
                    decoration: BoxDecoration(
                      border: Border.all(color: AppColors.cyanAccent, width: 2),
                      borderRadius: AppRadius.radiusMd,
                    ),
                  ),
                  Container(
                    width: 140,
                    height: 2,
                    color: AppColors.dangerRed.withValues(alpha: 0.8),
                  ),
                  Positioned(
                    bottom: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xxs),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: AppRadius.radiusXs,
                      ),
                      child: Text(
                        s.scannerAlignHint,
                        style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w800, letterSpacing: 0.8),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.base),

            // Quick Hardware Gun Simulation Tags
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
                  onPressed: () => setState(() => _simulatedTag = a.displayTag),
                );
              }).toList(),
            ),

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
