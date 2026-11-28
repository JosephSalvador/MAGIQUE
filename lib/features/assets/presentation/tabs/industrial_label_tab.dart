import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:printing/printing.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/models/app_models.dart';
import '../../../../core/services/industrial_label_service.dart';
import '../../../../core/state/app_state.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tokens/design_tokens.dart';
import '../../../../core/utils/responsive.dart';
import '../components/asset_sticker_preview.dart';
import '../components/direct_network_print_dialog.dart';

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
  IndustrialLabelFormat _selectedFormat = IndustrialLabelFormat.square50;
  AssetStickerOptions _options = const AssetStickerOptions();
  final TextEditingController _contactController = TextEditingController();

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
  void dispose() {
    _contactController.dispose();
    super.dispose();
  }

  Future<void> _printVectorPdf(AssetItem asset) async {
    await Printing.layoutPdf(
      name: '${asset.displayTag}_${_selectedFormat.name}.pdf',
      onLayout: (_) => IndustrialLabelService.generateStickerPdfBytes(
        [asset],
        _selectedFormat,
        options: _options,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(widget.state.currentLanguage);
    final isSwahili = widget.state.isSwahili;
    final asset = _selectedAsset ?? widget.state.assets.first;
    final zplCode = IndustrialLabelService.generateZpl(asset, _selectedFormat, options: _options);
    final tsplCode = IndustrialLabelService.generateTspl(asset, _selectedFormat, options: _options);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 880),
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
                      child: const Icon(Icons.qr_code_2_rounded, color: AppColors.primaryBlue, size: 24),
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

                // Controls Panel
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
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textMuted,
                          letterSpacing: 0.8,
                        ),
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

                      // Format Chips
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        children: IndustrialLabelFormat.values.map((fmt) {
                          final isSelected = _selectedFormat == fmt;
                          return ChoiceChip(
                            selected: isSelected,
                            avatar: Icon(
                              fmt == IndustrialLabelFormat.square50
                                  ? Icons.crop_square_rounded
                                  : fmt == IndustrialLabelFormat.flightCaseMaster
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
                              '${fmt.label} (${fmt.widthMm.toInt()}×${fmt.heightMm.toInt()}mm)',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                              ),
                            ),
                            onSelected: (_) => setState(() => _selectedFormat = fmt),
                          );
                        }).toList(),
                      ),

                      // 50mm x 50mm Layout Mode Toggle (Hybrid vs QR Hero)
                      if (_selectedFormat == IndustrialLabelFormat.square50) ...[
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          isSwahili ? 'MUUNDO WA STIKA 50×50MM' : '50MM × 50MM LAYOUT STYLE',
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textMuted,
                            letterSpacing: 0.8,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.xs,
                          children: Square50LayoutMode.values.map((mode) {
                            final isSelected = _options.square50Mode == mode;
                            return ChoiceChip(
                              selected: isSelected,
                              avatar: Icon(
                                mode == Square50LayoutMode.hybrid
                                    ? Icons.view_agenda_outlined
                                    : Icons.qr_code_scanner_rounded,
                                size: 15,
                                color: isSelected ? Colors.white : AppColors.primaryBlue,
                              ),
                              label: Text(
                                '${mode.label} — ${mode.subtitle}',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                                ),
                              ),
                              onSelected: (_) => setState(() {
                                _options = _options.copyWith(square50Mode: mode);
                              }),
                            );
                          }).toList(),
                        ),
                      ],

                      const SizedBox(height: AppSpacing.md),
                      // Field Toggles & Optional Return Contact
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          FilterChip(
                            selected: _options.showItemName,
                            label: Text(isSwahili ? 'Jina la Kifaa' : 'Item Name', style: const TextStyle(fontSize: 11.5)),
                            onSelected: (v) => setState(() => _options = _options.copyWith(showItemName: v)),
                          ),
                          FilterChip(
                            selected: _options.showSerialNumber,
                            label: const Text('Serial No.', style: TextStyle(fontSize: 11.5)),
                            onSelected: (v) => setState(() => _options = _options.copyWith(showSerialNumber: v)),
                          ),
                          if (_selectedFormat != IndustrialLabelFormat.square50 ||
                              _options.square50Mode == Square50LayoutMode.hybrid)
                            FilterChip(
                              selected: _options.showCategory,
                              label: Text(isSwahili ? 'Kundi' : 'Category', style: const TextStyle(fontSize: 11.5)),
                              onSelected: (v) => setState(() => _options = _options.copyWith(showCategory: v)),
                            ),
                          SizedBox(
                            width: 240,
                            child: TextField(
                              controller: _contactController,
                              onChanged: (val) => setState(() {
                                _options = _options.copyWith(returnContact: val);
                              }),
                              style: const TextStyle(fontSize: 12),
                              decoration: InputDecoration(
                                isDense: true,
                                labelText: isSwahili ? 'Mawasiliano (Hiari)' : 'Return Hotline / Web (Optional)',
                                hintText: '+255 7XX XXX XXX',
                                prefixIcon: const Icon(Icons.phone_outlined, size: 16),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),

                // Physical Die-Cut Sticker Preview Mat (True Aspect Ratio & Real Scannable Codes)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 26),
                  decoration: BoxDecoration(
                    color: AppColors.subtleSurface,
                    borderRadius: AppRadius.radiusLg,
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: Center(
                    child: AssetStickerPreview.fromAsset(
                      asset: asset,
                      format: _selectedFormat,
                      options: _options,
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
                        DirectNetworkPrintDialog.show(
                          context,
                          assets: [asset],
                          format: _selectedFormat,
                          language: widget.state.currentLanguage,
                          options: _options,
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
                      onPressed: () => _printVectorPdf(asset),
                      icon: const Icon(Icons.picture_as_pdf_rounded, size: 17),
                      label: Text(isSwahili ? 'Chapa PDF (Vector)' : 'Print / Save PDF'),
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
            Expanded(child: Text('Zebra ZPL II: ${asset.displayTag}')),
          ],
        ),
        content: SizedBox(
          width: Responsive.dialogWidth(ctx, maxWidth: 500),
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
                height: 200,
                decoration: BoxDecoration(
                  color: AppColors.sidebarBg,
                  borderRadius: AppRadius.radiusMd,
                ),
                child: SingleChildScrollView(
                  child: SelectableText(
                    zplCode,
                    style: AppTheme.monospace.copyWith(color: Colors.lightGreenAccent, fontSize: 11),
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
            Expanded(child: Text('TSPL Stream: ${asset.displayTag}')),
          ],
        ),
        content: SizedBox(
          width: Responsive.dialogWidth(ctx, maxWidth: 500),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Raw TSPL printer commands for MHT-P18L, Xprinter, TSC, and KD582 desktop/portable thermal label printers:',
                style: TextStyle(fontSize: 12, color: AppColors.textMuted),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                height: 200,
                decoration: BoxDecoration(
                  color: AppColors.sidebarBg,
                  borderRadius: AppRadius.radiusMd,
                ),
                child: SingleChildScrollView(
                  child: SelectableText(
                    tsplCode,
                    style: AppTheme.monospace.copyWith(color: Colors.amberAccent, fontSize: 11),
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
