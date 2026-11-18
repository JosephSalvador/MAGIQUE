import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/models/app_models.dart';
import '../../../../core/services/industrial_label_service.dart';
import '../../../../core/state/app_state.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tokens/design_tokens.dart';

class IndustrialLabelTab extends StatefulWidget {
  final AppState state;
  final AssetItem? inspectedAsset;

  const IndustrialLabelTab({
    super.key,
    required this.state,
    this.inspectedAsset,
  });

  @override
  State<IndustrialLabelTab> createState() => _IndustrialLabelTabState();
}

class _IndustrialLabelTabState extends State<IndustrialLabelTab> {
  AssetItem? _selectedAsset;
  IndustrialLabelFormat _selectedFormat = IndustrialLabelFormat.standardEquipment;

  @override
  void initState() {
    super.initState();
    _selectedAsset = widget.inspectedAsset ?? widget.state.assets.firstOrNull;
  }

  @override
  void didUpdateWidget(covariant IndustrialLabelTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.inspectedAsset != null && widget.inspectedAsset != _selectedAsset) {
      _selectedAsset = widget.inspectedAsset;
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(widget.state.currentLanguage);
    final asset = _selectedAsset ?? widget.state.assets.first;
    final zplCode = IndustrialLabelService.generateZpl(asset, _selectedFormat);
    final tsplCode = IndustrialLabelService.generateTspl(asset, _selectedFormat);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 820),
        child: Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadius.radiusXl,
            side: const BorderSide(color: AppColors.borderLight),
          ),
          child: Padding(
            padding: AppSpacing.paddingXl,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Studio Header
                Row(
                  children: [
                    Container(
                      padding: AppSpacing.paddingSm,
                      decoration: BoxDecoration(
                        color: AppColors.primaryBlueTint,
                        borderRadius: AppRadius.radiusMd,
                      ),
                      child: const Icon(Icons.print_rounded, color: AppColors.primaryBlue, size: 24),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.stickerStudioTitle,
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            s.stickerStudioSubtitle,
                            style: const TextStyle(color: AppColors.textMuted, fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),

                // Controls
                Container(
                  padding: AppSpacing.paddingBase,
                  decoration: BoxDecoration(
                    color: AppColors.subtleSurface,
                    borderRadius: AppRadius.radiusMd,
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.selectAssetForSticker,
                        style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: AppColors.textMuted, letterSpacing: 0.8),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      DropdownButtonFormField<String>(
                        isExpanded: true,
                        value: asset.id,
                        decoration: InputDecoration(
                          labelText: s.fieldTargetAsset,
                          prefixIcon: const Icon(Icons.inventory_2_outlined, size: 18),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        ),
                        items: widget.state.assets.map((a) {
                          return DropdownMenuItem(
                            value: a.id,
                            child: Text(
                              '[${a.displayTag}] ${a.name}',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                            ),
                          );
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setState(() {
                              _selectedAsset = widget.state.assets.firstWhere((a) => a.id == val);
                            });
                          }
                        },
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        children: IndustrialLabelFormat.values.map((fmt) {
                          final isSelected = _selectedFormat == fmt;
                          return ChoiceChip(
                            selected: isSelected,
                            avatar: Icon(
                              fmt == IndustrialLabelFormat.flightCaseMaster
                                  ? Icons.luggage_rounded
                                  : fmt == IndustrialLabelFormat.cableWrap
                                      ? Icons.cable_rounded
                                      : fmt == IndustrialLabelFormat.gatePassReceipt
                                          ? Icons.receipt_long_rounded
                                          : Icons.label_important_outline,
                              size: 16,
                              color: isSelected ? Colors.white : AppColors.primaryBlue,
                            ),
                            label: Text(
                              '${fmt.label} (${fmt.dimensions})',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                              ),
                            ),
                            onSelected: (_) => setState(() => _selectedFormat = fmt),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),

                // Physical Sticker Box Canvas
                Center(
                  child: Container(
                    width: _selectedFormat == IndustrialLabelFormat.flightCaseMaster ? 460 : 380,
                    padding: AppSpacing.paddingBase,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: AppRadius.radiusMd,
                      border: Border.all(color: Colors.black87, width: 2),
                      boxShadow: AppShadows.modal,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Zone 1: Branding
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              asset.businessUnitName.toUpperCase(),
                              style: const TextStyle(
                                color: Colors.black87,
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.2,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                              decoration: BoxDecoration(
                                color: Colors.black12,
                                borderRadius: AppRadius.radiusXs,
                              ),
                              child: Text(
                                _selectedFormat.dimensions,
                                style: const TextStyle(fontSize: 8, fontWeight: FontWeight.w800, color: Colors.black87),
                              ),
                            ),
                          ],
                        ),
                        const Divider(color: Colors.black87, height: 14, thickness: 1.5),

                        // Zone 2 & 3: Short Tag + QR Matrix
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    asset.displayTag,
                                    style: TextStyle(
                                      color: Colors.black,
                                      fontSize: _selectedFormat == IndustrialLabelFormat.flightCaseMaster ? 36 : 28,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 2,
                                      height: 1,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    asset.name,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.black,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'S/N: ${asset.serialNumber} • ${asset.category.toUpperCase()}',
                                    style: const TextStyle(color: Colors.black87, fontSize: 9.5, fontWeight: FontWeight.w600),
                                  ),
                                  Text(
                                    'STOO: ${asset.officeLocation.toUpperCase()} • ${asset.storageLocationNote ?? "Shelf A-1"}',
                                    style: const TextStyle(color: Colors.black54, fontSize: 8.5, fontWeight: FontWeight.w600),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                border: Border.all(color: Colors.black, width: 1.5),
                              ),
                              child: QrMatrixWidget(
                                data: asset.code,
                                size: _selectedFormat == IndustrialLabelFormat.flightCaseMaster ? 96 : 74,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Zone 4: Code-128
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            border: Border.all(color: Colors.black26),
                          ),
                          child: Column(
                            children: [
                              SizedBox(
                                height: _selectedFormat == IndustrialLabelFormat.flightCaseMaster ? 44 : 32,
                                width: double.infinity,
                                child: CustomPaint(
                                  painter: Code128Painter(text: asset.code),
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                asset.code,
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.5,
                                  color: Colors.black87,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),

                        // Anti-Theft Footer
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          color: Colors.black,
                          child: const Text(
                            'MALI YA MAGIQUE GROUP • HAIRUHUSIWI KUIBA AU KUBADILISHA • +255 700 000 000',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 7.5,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),

                // Action Buttons
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: AppSpacing.md,
                  runSpacing: AppSpacing.sm,
                  children: [
                    ElevatedButton.icon(
                      onPressed: () {
                        IndustrialLabelService.printThermalLabelWeb(asset, _selectedFormat);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(s.isSwahili
                                ? 'Stika ya ${asset.displayTag} inachapishwa kwa mashine ya printer.'
                                : 'Printing sticker for ${asset.displayTag}...'),
                            backgroundColor: AppColors.successGreen,
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryBlue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      ),
                      icon: const Icon(Icons.print_rounded, size: 18),
                      label: Text(s.btnPrintStickerDirect, style: const TextStyle(fontWeight: FontWeight.w800)),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _showZplModal(context, asset, zplCode),
                      icon: const Icon(Icons.code_rounded, size: 17),
                      label: Text(s.btnZplCode),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _showTsplModal(context, asset, tsplCode),
                      icon: const Icon(Icons.terminal_rounded, size: 17),
                      label: Text(s.btnTsplCode),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showZplModal(BuildContext context, AssetItem asset, String zplCode) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.precision_manufacturing_rounded, color: AppColors.primaryBlue),
            const SizedBox(width: 8),
            Text('Zebra ZPL II: ${asset.displayTag}'),
          ],
        ),
        content: SizedBox(
          width: 500,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Raw Zebra Programming Language (ZPL II) command stream for Zebra ZD420/ZT410 network/USB print server:',
                style: TextStyle(fontSize: 12, color: AppColors.textMuted),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                height: 180,
                decoration: BoxDecoration(
                  color: AppColors.sidebarBg,
                  borderRadius: AppRadius.radiusMd,
                ),
                child: SingleChildScrollView(
                  child: SelectableText(
                    zplCode,
                    style: const TextStyle(color: Colors.lightGreenAccent, fontFamily: 'monospace', fontSize: 11),
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(AppStrings.of(widget.state.currentLanguage).btnClose)),
          OutlinedButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: zplCode));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('ZPL commands copied to clipboard.')),
              );
            },
            icon: const Icon(Icons.copy, size: 16),
            label: const Text('Copy ZPL'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              IndustrialLabelService.downloadRawPrintJob(zplCode, '${asset.displayTag}.zpl');
              Navigator.pop(ctx);
            },
            icon: const Icon(Icons.download, size: 16),
            label: const Text('Download .zpl'),
          ),
        ],
      ),
    );
  }

  void _showTsplModal(BuildContext context, AssetItem asset, String tsplCode) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.receipt_long_rounded, color: AppColors.primaryBlue),
            const SizedBox(width: 8),
            Text('TSPL Stream: ${asset.displayTag}'),
          ],
        ),
        content: SizedBox(
          width: 500,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Raw TSPL printer commands for Xprinter, TSC, and Gprinter desktop label printers:',
                style: TextStyle(fontSize: 12, color: AppColors.textMuted),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                height: 180,
                decoration: BoxDecoration(
                  color: AppColors.sidebarBg,
                  borderRadius: AppRadius.radiusMd,
                ),
                child: SingleChildScrollView(
                  child: SelectableText(
                    tsplCode,
                    style: const TextStyle(color: Colors.amberAccent, fontFamily: 'monospace', fontSize: 11),
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(AppStrings.of(widget.state.currentLanguage).btnClose)),
          OutlinedButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: tsplCode));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('TSPL commands copied to clipboard.')),
              );
            },
            icon: const Icon(Icons.copy, size: 16),
            label: const Text('Copy TSPL'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              IndustrialLabelService.downloadRawPrintJob(tsplCode, '${asset.displayTag}.tspl');
              Navigator.pop(ctx);
            },
            icon: const Icon(Icons.download, size: 16),
            label: const Text('Download .tspl'),
          ),
        ],
      ),
    );
  }
}
