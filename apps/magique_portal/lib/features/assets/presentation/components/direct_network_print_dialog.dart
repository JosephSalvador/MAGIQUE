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
          ? (widget.language == AppLanguage.swahili
              ? 'Printa ipo hewani ($target)!'
              : 'Printer port is ONLINE and ready ($target)!')
          : (widget.language == AppLanguage.swahili
              ? 'Haikuweza kuunganishwa na $target. Hakiki Bluetooth au kebo ya USB.'
              : 'Could not connect to $target. Check Bluetooth or USB link.');
    });
  }

  Future<void> _printDirect() async {
    setState(() {
      _isPrinting = true;
      _statusMessage = null;
    });

    final target = _ipController.text.trim();
    final port = int.tryParse(_portController.text.trim()) ?? 9100;

    // Generate combined ZPL or TSPL payload for all items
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
              ? 'Stika ${widget.assets.length} zimetumwa kikamilifu kwenye printa ($target)!'
              : 'Successfully sent ${widget.assets.length} stickers to printer ($target)!')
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
            child: const Icon(Icons.lan_rounded, color: AppColors.primaryBlue, size: 22),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isSwahili ? 'Kuchapa Moja kwa Moja (Bluetooth / USB / LAN)' : 'Direct Label Print (Bluetooth / USB / LAN)',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                ),
                Text(
                  isSwahili
                      ? 'Inachapa bila kupitia Windows Spooler kwa kasi ya viwandani'
                      : 'Zero-latency direct stream without OS print dialog',
                  style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                ),
              ],
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: Responsive.dialogWidth(context, maxWidth: 520),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Target Port or IP Address
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: _ipController,
                      decoration: InputDecoration(
                        labelText: isSwahili ? 'Mlango wa Printa (COM4 au IP)' : 'Printer Port (COM4 or IP Address)',
                        hintText: 'COM4 au 192.168.1.200',
                        prefixIcon: const Icon(Icons.bluetooth_connected_rounded, size: 18),
                        border: const OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  if (!_ipController.text.toUpperCase().startsWith('COM') &&
                      !_ipController.text.toLowerCase().contains('printer')) ...[
                    Expanded(
                      flex: 1,
                      child: TextField(
                        controller: _portController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Port',
                          hintText: '9100',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                  ],
                  OutlinedButton(
                    onPressed: _isTesting ? null : _testConnection,
                    child: _isTesting
                        ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                        : Text(isSwahili ? 'Pima' : 'Test'),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                isSwahili
                    ? 'Vidokezo: Tumia jina la printer kama "MHT-P18L Label Printer", au "COM4" kwa Bluetooth, au IP (192.168.1.100).'
                    : 'Tip: Use printer name like "MHT-P18L Label Printer", or "COM4" for Bluetooth, or IP for LAN.',
                style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
              ),
              const SizedBox(height: AppSpacing.base),

              // Format Selection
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

              // Protocol Selection (TSPL for KD582/Xprinter vs ZPL for Zebra)
              Text(
                isSwahili ? 'Lugha ya Mashine (Printer Command Language):' : 'Printer Protocol:',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
              ),
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      selected: _printerProtocol == 'TSPL',
                      label: const Text('TSC / Xprinter / KD582 (TSPL)'),
                      onSelected: (val) {
                        if (val) setState(() => _printerProtocol = 'TSPL');
                      },
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: ChoiceChip(
                      selected: _printerProtocol == 'ZPL',
                      label: const Text('Zebra Industrial (ZPL II)'),
                      onSelected: (val) {
                        if (val) setState(() => _printerProtocol = 'ZPL');
                      },
                    ),
                  ),
                ],
              ),

              if (_statusMessage != null) ...[
                const SizedBox(height: AppSpacing.base),
                Container(
                  padding: AppSpacing.paddingMd,
                  decoration: BoxDecoration(
                    color: _isSuccessStatus
                        ? AppColors.successGreen.withValues(alpha: 0.1)
                        : AppColors.dangerRed.withValues(alpha: 0.1),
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
          label: Text(isSwahili ? 'Chapa Stika (${widget.assets.length})' : 'Send Print Job (${widget.assets.length})'),
        ),
      ],
    );
  }
}
