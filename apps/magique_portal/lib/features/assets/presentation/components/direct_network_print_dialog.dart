import 'package:flutter/material.dart';
import 'package:magique_core/core/localization/app_strings.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_hardware/services/industrial_label_service.dart';
import 'package:magique_hardware/services/network_printer_service.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/core/utils/responsive.dart';

class DirectNetworkPrintDialog extends StatefulWidget {
  final List<AssetItem> assets;
  final IndustrialLabelFormat format;
  final AppLanguage language;
  final AssetStickerOptions options;

  const DirectNetworkPrintDialog({
    super.key,
    required this.assets,
    required this.format,
    this.language = AppLanguage.english,
    this.options = const AssetStickerOptions(),
  });

  static void show(
    BuildContext context, {
    required List<AssetItem> assets,
    IndustrialLabelFormat format = IndustrialLabelFormat.square50,
    AppLanguage language = AppLanguage.english,
    AssetStickerOptions options = const AssetStickerOptions(),
  }) {
    showDialog(
      context: context,
      builder: (ctx) => DirectNetworkPrintDialog(
        assets: assets,
        format: format,
        language: language,
        options: options,
      ),
    );
  }

  @override
  State<DirectNetworkPrintDialog> createState() => _DirectNetworkPrintDialogState();
}

class _DirectNetworkPrintDialogState extends State<DirectNetworkPrintDialog> {
  final TextEditingController _ipController = TextEditingController(text: 'MHT-P18L Label Printer');
  final TextEditingController _portController = TextEditingController(text: '9100');

  late IndustrialLabelFormat _format;
  String _printerProtocol = 'TSPL'; // 'ZPL' or 'TSPL'
  bool _showAdvanced = false;
  bool _isTesting = false;
  bool _isPrinting = false;
  String? _statusMessage;
  bool _isSuccessStatus = false;

  @override
  void initState() {
    super.initState();
    _format = widget.format;
  }

  @override
  void dispose() {
    _ipController.dispose();
    _portController.dispose();
    super.dispose();
  }

  Future<void> _testConnection() async {
    setState(() {
      _isTesting = true;
      _statusMessage = null;
    });

    final target = _ipController.text.trim();
    final port = int.tryParse(_portController.text.trim()) ?? 9100;

    final isOnline = await NetworkPrinterService.testConnection(ipAddress: target, port: port);

    if (!mounted) return;
    setState(() {
      _isTesting = false;
      _isSuccessStatus = isOnline;
      _statusMessage = isOnline
          ? (widget.language == AppLanguage.swahili ? 'Printa ipo tayari ($target)' : 'Printer online ($target)')
          : (widget.language == AppLanguage.swahili ? 'Imeshindwa kuunganisha ($target)' : 'Cannot reach $target');
    });
  }

  Future<void> _printDirect() async {
    setState(() {
      _isPrinting = true;
      _statusMessage = null;
    });

    final target = _ipController.text.trim();
    final port = int.tryParse(_portController.text.trim()) ?? 9100;

    final String rawPayload;
    if (_printerProtocol == 'ZPL') {
      rawPayload = widget.assets
          .map((a) => IndustrialLabelService.generateZpl(a, _format, options: widget.options))
          .join('\n');
    } else {
      rawPayload = widget.assets
          .map((a) => IndustrialLabelService.generateTspl(a, _format, options: widget.options))
          .join('\n');
    }

    final result = await NetworkPrinterService.printDirectToNetwork(
      ipAddress: target,
      port: port,
      rawData: rawPayload,
    );

    if (!mounted) return;
    setState(() {
      _isPrinting = false;
      _isSuccessStatus = result.isSuccess;
      _statusMessage = result.isSuccess
          ? (widget.language == AppLanguage.swahili
              ? 'Stika ${widget.assets.length} zimetumwa ($target)'
              : 'Printed ${widget.assets.length} tags ($target)')
          : result.message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(widget.language);
    final isSwahili = widget.language == AppLanguage.swahili;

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
            child: const Icon(Icons.print_rounded, color: AppColors.primaryBlue, size: 22),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              isSwahili ? 'Chapa Moja kwa Moja' : 'Direct Print',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: Responsive.dialogWidth(context, maxWidth: 480),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1-Tap Printer Target + Test
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _ipController,
                      decoration: InputDecoration(
                        labelText: isSwahili ? 'Printa' : 'Printer',
                        hintText: 'MHT-P18L / COM4',
                        prefixIcon: const Icon(Icons.print_outlined, size: 18),
                        border: const OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  OutlinedButton(
                    onPressed: _isTesting ? null : _testConnection,
                    child: _isTesting
                        ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                        : Text(isSwahili ? 'Pima' : 'Test'),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),

              // Collapsible Advanced Print (Port 9100, Size, TSPL/ZPL)
              InkWell(
                onTap: () => setState(() => _showAdvanced = !_showAdvanced),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Icon(
                        _showAdvanced ? Icons.expand_less_rounded : Icons.tune_rounded,
                        size: 16,
                        color: AppColors.primaryBlue,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        isSwahili ? 'Chaguo za Juu' : 'Advanced Print',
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
                TextField(
                  controller: _portController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: isSwahili ? 'Mlango (Port)' : 'Port',
                    hintText: '9100',
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: AppSpacing.base),
                Text(
                  s.stickerSizeLabel,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                ),
                const SizedBox(height: AppSpacing.xs),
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
                Text(
                  isSwahili ? 'Lugha ya Printa' : 'Protocol',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                ),
                const SizedBox(height: AppSpacing.xs),
                Row(
                  children: [
                    Expanded(
                      child: ChoiceChip(
                        selected: _printerProtocol == 'TSPL',
                        label: const Text('TSPL'),
                        onSelected: (val) {
                          if (val) setState(() => _printerProtocol = 'TSPL');
                        },
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: ChoiceChip(
                        selected: _printerProtocol == 'ZPL',
                        label: const Text('ZPL II'),
                        onSelected: (val) {
                          if (val) setState(() => _printerProtocol = 'ZPL');
                        },
                      ),
                    ),
                  ],
                ),
              ],

              if (_statusMessage != null) ...[
                const SizedBox(height: AppSpacing.base),
                Container(
                  padding: AppSpacing.paddingMd,
                  decoration: BoxDecoration(
                    color: _isSuccessStatus ? AppColors.successGreenBg : AppColors.dangerRedBg,
                    borderRadius: AppRadius.radiusMd,
                    border: Border.all(
                      color: _isSuccessStatus ? AppColors.successGreen : AppColors.dangerRed,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _isSuccessStatus ? Icons.check_circle_rounded : Icons.error_outline_rounded,
                        color: _isSuccessStatus ? AppColors.successGreen : AppColors.dangerRed,
                        size: 18,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          _statusMessage!,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _isSuccessStatus ? AppColors.successGreen : AppColors.dangerRed,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(s.btnCancel),
        ),
        ElevatedButton.icon(
          onPressed: _isPrinting ? null : _printDirect,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primaryBlue,
            foregroundColor: Colors.white,
          ),
          icon: _isPrinting
              ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Icon(Icons.print_rounded, size: 16),
          label: Text(isSwahili ? 'Chapa (${widget.assets.length})' : 'Print (${widget.assets.length})'),
        ),
      ],
    );
  }
}
