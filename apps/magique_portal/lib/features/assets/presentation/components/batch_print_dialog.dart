import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:magique_core/core/localization/app_strings.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_hardware/services/industrial_label_service.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/core/utils/responsive.dart';
import 'direct_network_print_dialog.dart';

class BatchPrintDialog extends StatefulWidget {
  final List<AssetItem> assets;
  final IndustrialLabelFormat defaultFormat;
  final AppLanguage language;
  final AssetStickerOptions options;

  const BatchPrintDialog({
    super.key,
    required this.assets,
    required this.defaultFormat,
    this.language = AppLanguage.english,
    this.options = const AssetStickerOptions(),
  });

  static void show(
    BuildContext context,
    List<AssetItem> assets,
    IndustrialLabelFormat defaultFormat, {
    AppLanguage language = AppLanguage.english,
    AssetStickerOptions options = const AssetStickerOptions(),
  }) {
    if (assets.isEmpty) return;
    showDialog(
      context: context,
      builder: (ctx) => BatchPrintDialog(
        assets: assets,
        defaultFormat: defaultFormat,
        language: language,
        options: options,
      ),
    );
  }

  @override
  State<BatchPrintDialog> createState() => _BatchPrintDialogState();
}

class _BatchPrintDialogState extends State<BatchPrintDialog> {
  late IndustrialLabelFormat _format;
  bool _showAdvanced = false;

  @override
  void initState() {
    super.initState();
    _format = widget.defaultFormat;
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(widget.language);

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
            child: const Icon(Icons.print_rounded, color: AppColors.primaryBlue, size: 20),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(child: Text(s.batchPrintTitle(widget.assets.length))),
        ],
      ),
      content: SizedBox(
        width: Responsive.dialogWidth(context, maxWidth: 520),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (s.batchPrintSubtitle.trim().isNotEmpty) ...[
                Text(
                  s.batchPrintSubtitle,
                  style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                ),
                const SizedBox(height: AppSpacing.base),
              ],
              Container(
                padding: AppSpacing.paddingMd,
                decoration: BoxDecoration(
                  color: AppColors.subtleSurface,
                  borderRadius: AppRadius.radiusMd,
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline, size: 16, color: AppColors.primaryBlue),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        s.batchPrintNotice(widget.assets.length),
                        style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              InkWell(
                onTap: () => setState(() => _showAdvanced = !_showAdvanced),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _showAdvanced ? Icons.expand_less_rounded : Icons.tune_rounded,
                        size: 16,
                        color: AppColors.primaryBlue,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        s.isSwahili ? 'Chapisho la Juu' : 'Advanced Print',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primaryBlue,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (_showAdvanced) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  s.stickerSizeLabel,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 10.5, color: AppColors.textSecondary, letterSpacing: 0.8),
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: IndustrialLabelFormat.values.map((fmt) {
                    final isSelected = _format == fmt;
                    return ChoiceChip(
                      selected: isSelected,
                      label: Text('${fmt.label} (${fmt.dimensions})', style: const TextStyle(fontSize: 11)),
                      onSelected: (_) => setState(() => _format = fmt),
                    );
                  }).toList(),
                ),
                const SizedBox(height: AppSpacing.base),
                OutlinedButton.icon(
                  onPressed: () {
                    final combinedZpl = widget.assets
                        .map((a) => IndustrialLabelService.generateZpl(a, _format, options: widget.options))
                        .join('\n');
                    IndustrialLabelService.downloadRawPrintJob(combinedZpl, 'magique_batch_${widget.assets.length}_labels.zpl');
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(s.isSwahili
                            ? 'ZPL imepakuliwa (${widget.assets.length})'
                            : 'ZPL saved (${widget.assets.length})'),
                        backgroundColor: AppColors.successGreen,
                      ),
                    );
                  },
                  icon: const Icon(Icons.download, size: 16),
                  label: Text(s.btnDownloadZpl),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(s.btnCancel)),
        OutlinedButton.icon(
          onPressed: () {
            Navigator.pop(context);
            DirectNetworkPrintDialog.show(
              context,
              assets: widget.assets,
              format: _format,
              language: widget.language,
              options: widget.options,
            );
          },
          icon: const Icon(Icons.lan_rounded, size: 16, color: AppColors.primaryBlue),
          label: Text(s.isSwahili ? 'Printa ya Joto' : 'Thermal Print'),
        ),
        ElevatedButton.icon(
          onPressed: () async {
            Navigator.pop(context);
            await Printing.layoutPdf(
              name: 'magique_stickers_${widget.assets.length}_${_format.name}.pdf',
              onLayout: (_) => IndustrialLabelService.generateStickerPdfBytes(
                widget.assets,
                _format,
                options: widget.options,
              ),
            );
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primaryBlue,
            foregroundColor: Colors.white,
          ),
          icon: const Icon(Icons.picture_as_pdf_rounded, size: 16),
          label: Text(s.btnPrintAll),
        ),
      ],
    );
  }
}
