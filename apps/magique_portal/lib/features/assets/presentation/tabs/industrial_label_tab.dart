import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:printing/printing.dart';
import 'package:magique_core/core/localization/app_strings.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_hardware/services/industrial_label_service.dart';
import 'package:magique_hardware/services/smart_printer_service.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/core/utils/responsive.dart';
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
  static const IndustrialLabelFormat _selectedFormat = IndustrialLabelFormat.square50;
  AssetStickerOptions _options = const AssetStickerOptions(square50Mode: Square50LayoutMode.hybrid);
  final TextEditingController _contactController = TextEditingController();

  bool _isPrinting = false;
  String _printStatusMessage = '';
  SmartPrintResult? _lastPrintResult;

  bool _didRequestAssetsRefresh = false;

  @override
  void initState() {
    super.initState();
    widget.state.addListener(_onStateChanged);
    _selectedAsset = widget.inspectedAsset ?? widget.state.assets.firstOrNull;
    _maybeTriggerAssetHydration();
  }

  @override
  void didUpdateWidget(covariant IndustrialLabelTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state) {
      oldWidget.state.removeListener(_onStateChanged);
      widget.state.addListener(_onStateChanged);
      _didRequestAssetsRefresh = false;
    }
    if (widget.inspectedAsset != null && widget.inspectedAsset != _selectedAsset) {
      _selectedAsset = widget.inspectedAsset;
    }
    _maybeTriggerAssetHydration();
  }

  void _onStateChanged() {
    if (!mounted) return;
    setState(() {
      if (_selectedAsset == null && widget.state.assets.isNotEmpty) {
        _selectedAsset = widget.inspectedAsset ?? widget.state.assets.firstOrNull;
      }
    });
  }

  void _maybeTriggerAssetHydration() {
    if (_didRequestAssetsRefresh || widget.state.assets.isNotEmpty) return;
    _didRequestAssetsRefresh = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.state.refreshAssetsFromApi();
    });
  }

  List<AssetItem> _dedupedAssets() {
    final seenIds = <String>{};
    final result = <AssetItem>[];
    if (_selectedAsset != null && seenIds.add(_selectedAsset!.id)) {
      result.add(_selectedAsset!);
    }
    for (final a in widget.state.assets) {
      if (seenIds.add(a.id)) {
        result.add(a);
      }
    }
    return result;
  }

  Widget _buildEmptyOrLoadingState(bool isSwahili) {
    final isLoading = widget.state.isSyncingLiveData || widget.state.isRefreshingAssets;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isLoading)
            const SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            )
          else
            Icon(Icons.qr_code_2_rounded, size: 42, color: Colors.grey.shade400),
          const SizedBox(height: 12),
          Text(
            isLoading
                ? (isSwahili ? 'Inapakia vifaa kwa ajili ya stika...' : 'Loading assets for Sticker Studio...')
                : (isSwahili ? 'Hakuna kifaa kilichopatikana kwa stika' : 'No assets available for Sticker Studio'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(
            isLoading
                ? (isSwahili
                    ? 'Tafadhali subiri sekunde chache wakati mfumo unavuta majedwali ya vifaa.'
                    : 'Please wait a moment while live inventory tags sync.')
                : (isSwahili
                    ? 'Sajili kifaa kwanza au bonyeza Refresh kupakia vifaa kutoka server.'
                    : 'Register an asset first or click Refresh to load your inventory tags.'),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
          ),
          if (!isLoading) ...[
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () {
                _didRequestAssetsRefresh = false;
                widget.state.refreshAssetsFromApi();
              },
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(isSwahili ? 'Pakia Tena' : 'Refresh Assets'),
            ),
          ],
        ],
      ),
    );
  }

  @override
  void dispose() {
    widget.state.removeListener(_onStateChanged);
    _contactController.dispose();
    super.dispose();
  }

  Future<void> _handleSmartPrint(AssetItem asset) async {
    setState(() {
      _isPrinting = true;
      _printStatusMessage = widget.state.isSwahili
          ? 'Inatambua printa zilizounganishwa...'
          : 'Detecting connected printers...';
      _lastPrintResult = null;
    });

    try {
      final result = await SmartPrinterService.printSticker(
        context: context,
        asset: asset,
        options: _options.copyWith(square50Mode: Square50LayoutMode.hybrid),
        onProgress: (message, stage) {
          if (mounted) {
            setState(() {
              _printStatusMessage = message;
            });
          }
        },
      );

      if (mounted) {
        setState(() {
          _lastPrintResult = result;
          _isPrinting = false;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: result.isSuccess ? AppColors.successGreen : AppColors.dangerRed,
            content: Row(
              children: [
                Icon(
                  result.isSuccess ? Icons.check_circle_outline : Icons.error_outline,
                  color: Colors.white,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    result.message,
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
                  ),
                ),
              ],
            ),
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isPrinting = false;
          _printStatusMessage = e.toString();
        });
      }
    }
  }

  Future<void> _printVectorPdf(AssetItem asset) async {
    await Printing.layoutPdf(
      name: '${asset.displayTag}_50x50.pdf',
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
    final availableAssets = _dedupedAssets();
    if (availableAssets.isEmpty) {
      return _buildEmptyOrLoadingState(isSwahili);
    }
    final selectedId = _selectedAsset?.id;
    final asset = (selectedId != null && availableAssets.any((a) => a.id == selectedId))
        ? availableAssets.firstWhere((a) => a.id == selectedId)
        : availableAssets.first;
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
                      child: Text(
                        s.stickerStudioTitle,
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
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
                        items: availableAssets.map((a) {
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
                            final nextAsset = availableAssets.where((a) => a.id == val).firstOrNull;
                            if (nextAsset != null) {
                              setState(() {
                                _selectedAsset = nextAsset;
                              });
                            }
                          }
                        },
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // Standard 50mm x 50mm Badge (Strict Single Format with Dual QR + Barcode)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: AppRadius.radiusMd,
                          border: Border.all(color: AppColors.borderLight),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.crop_square_rounded, size: 20, color: AppColors.primaryBlue),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isSwahili ? 'Kipimo: 50mm × 50mm' : 'Label Size: 50mm × 50mm',
                                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    isSwahili
                                        ? 'QR Code (Juu) + Barcode Code-128 (Chini)'
                                        : 'Dual Code: QR Code (Upper) + Code-128 Barcode (Lower)',
                                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.primaryBlue),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: AppColors.primaryBlueTint,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                '50×50 MM',
                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: AppColors.primaryBlue),
                              ),
                            ),
                          ],
                        ),
                      ),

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

                // Live Printer Auto-Detection & Print Status Feedback
                if (_isPrinting || _lastPrintResult != null) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: _isPrinting
                          ? AppColors.primaryBlueTint
                          : (_lastPrintResult?.isSuccess == true
                              ? const Color(0xFFECFDF5)
                              : const Color(0xFFFEF2F2)),
                      borderRadius: AppRadius.radiusMd,
                      border: Border.all(
                        color: _isPrinting
                            ? AppColors.primaryBlue.withOpacity(0.3)
                            : (_lastPrintResult?.isSuccess == true
                                ? AppColors.successGreen.withOpacity(0.4)
                                : AppColors.dangerRed.withOpacity(0.4)),
                      ),
                    ),
                    child: Row(
                      children: [
                        if (_isPrinting)
                          const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primaryBlue),
                          )
                        else
                          Icon(
                            _lastPrintResult?.isSuccess == true
                                ? Icons.check_circle_rounded
                                : Icons.error_outline_rounded,
                            size: 20,
                            color: _lastPrintResult?.isSuccess == true ? AppColors.successGreen : AppColors.dangerRed,
                          ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _isPrinting
                                    ? (isSwahili ? 'Inatambua & Inachapa...' : 'Auto-Detecting & Printing...')
                                    : (_lastPrintResult?.isSuccess == true
                                        ? (isSwahili ? 'Stika Imechapwa Kikamilifu' : 'Print Job Successful')
                                        : (isSwahili ? 'Hitilafu ya Kuchapa' : 'Print Failed')),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: _isPrinting
                                      ? AppColors.primaryBlue
                                      : (_lastPrintResult?.isSuccess == true
                                          ? AppColors.successGreen
                                          : AppColors.dangerRed),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _printStatusMessage,
                                style: const TextStyle(fontSize: 11.5, color: AppColors.textPrimary),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],

                // Action Buttons
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: AppSpacing.md,
                  runSpacing: AppSpacing.sm,
                  children: [
                    ElevatedButton.icon(
                      onPressed: _isPrinting ? null : () => _handleSmartPrint(asset),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryBlue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
                      ),
                      icon: _isPrinting
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(Icons.print_rounded, size: 18),
                      label: Text(
                        _isPrinting
                            ? (isSwahili ? 'Inachapa...' : 'Printing...')
                            : (isSwahili ? 'Chapa Stika (50×50mm)' : 'Print Sticker (50×50mm)'),
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _printVectorPdf(asset),
                      icon: const Icon(Icons.picture_as_pdf_rounded, size: 17),
                      label: Text(isSwahili ? 'Chapa PDF' : 'Print PDF'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () {
                        DirectNetworkPrintDialog.show(
                          context,
                          assets: [asset],
                          format: _selectedFormat,
                          language: widget.state.currentLanguage,
                          options: _options,
                        );
                      },
                      icon: const Icon(Icons.settings_ethernet_rounded, size: 17),
                      label: Text(isSwahili ? 'Weka IP ya Printa' : 'Printer IP Settings'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _showTsplModal(context, asset, tsplCode),
                      icon: const Icon(Icons.terminal_rounded, size: 17),
                      label: const Text('TSPL'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _showZplModal(context, asset, zplCode),
                      icon: const Icon(Icons.code_rounded, size: 17),
                      label: const Text('ZPL II'),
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
          child: Container(
            padding: const EdgeInsets.all(12),
            height: 220,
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
          child: Container(
            padding: const EdgeInsets.all(12),
            height: 220,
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
