import 'package:flutter/material.dart';
import '../../../../core/models/app_models.dart';
import '../../../../core/services/industrial_label_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tokens/design_tokens.dart';

class BatchPrintDialog extends StatefulWidget {
  final List<AssetItem> assets;
  final IndustrialLabelFormat defaultFormat;

  const BatchPrintDialog({
    super.key,
    required this.assets,
    required this.defaultFormat,
  });

  static void show(BuildContext context, List<AssetItem> assets, IndustrialLabelFormat defaultFormat) {
    if (assets.isEmpty) return;
    showDialog(
      context: context,
      builder: (ctx) => BatchPrintDialog(assets: assets, defaultFormat: defaultFormat),
    );
  }

  @override
  State<BatchPrintDialog> createState() => _BatchPrintDialogState();
}

class _BatchPrintDialogState extends State<BatchPrintDialog> {
  late IndustrialLabelFormat _format;

  @override
  void initState() {
    super.initState();
    _format = widget.defaultFormat;
  }

  @override
  Widget build(BuildContext context) {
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
          Text('Chapa Stika Nyingi Pamoja (Vifaa ${widget.assets.length})'),
        ],
      ),
      content: SizedBox(
        width: 520,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Chagua ukubwa wa stika unazotaka kuchapa kwa pamoja kwenye mashine ya printer ya Zebra au Xprinter:',
              style: TextStyle(color: AppColors.textMuted, fontSize: 12),
            ),
            const SizedBox(height: AppSpacing.base),
            const Text(
              'UKUBWA WA STIKA',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 10.5, color: AppColors.textSecondary, letterSpacing: 0.8),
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
                      'Zitachapishwa stika ${widget.assets.length} mfululizo. Kila moja ikiwa na Barcode na QR code yake inayoweza kusomeka kwa scanner au simu.',
                      style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Ghairi (Funga)')),
        OutlinedButton.icon(
          onPressed: () {
            final combinedZpl = widget.assets.map((a) => IndustrialLabelService.generateZpl(a, _format)).join('\n');
            IndustrialLabelService.downloadRawPrintJob(combinedZpl, 'magique_batch_${widget.assets.length}_labels.zpl');
            Navigator.pop(context);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Faili la ZPL la vifaa ${widget.assets.length} limepakuliwa.'),
                backgroundColor: AppColors.successGreen,
              ),
            );
          },
          icon: const Icon(Icons.download, size: 16),
          label: const Text('Pakua Faili la ZPL'),
        ),
        ElevatedButton.icon(
          onPressed: () {
            Navigator.pop(context);
            IndustrialLabelService.printBatchThermalLabelsWeb(widget.assets, _format);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Stika ${widget.assets.length} zimetumwa kwenye printer kuchapishwa.'),
                backgroundColor: AppColors.successGreen,
              ),
            );
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primaryBlue,
            foregroundColor: Colors.white,
          ),
          icon: const Icon(Icons.print_rounded, size: 16),
          label: const Text('Chapa Stika Zote'),
        ),
      ],
    );
  }
}
