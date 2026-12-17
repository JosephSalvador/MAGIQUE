import 'package:flutter/material.dart';
import 'package:magique_core/core/models/app_models.dart' hide InvoiceLineItem;
import 'package:magique_core/core/models/invoice_models.dart';
import 'package:magique_hardware/services/esc_pos_receipt_service.dart';
import 'package:magique_hardware/services/network_printer_service.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ui/core/utils/responsive.dart';

class DirectReceiptPrintDialog extends StatefulWidget {
  final Invoice invoice;
  final BusinessUnit? businessUnit;
  final AppLanguage language;

  const DirectReceiptPrintDialog({
    super.key,
    required this.invoice,
    this.businessUnit,
    this.language = AppLanguage.english,
  });

  static void show(
    BuildContext context, {
    required Invoice invoice,
    BusinessUnit? businessUnit,
    AppLanguage language = AppLanguage.english,
  }) {
    showDialog(
      context: context,
      builder: (ctx) => DirectReceiptPrintDialog(
        invoice: invoice,
        businessUnit: businessUnit,
        language: language,
      ),
    );
  }

  @override
  State<DirectReceiptPrintDialog> createState() => _DirectReceiptPrintDialogState();
}

class _DirectReceiptPrintDialogState extends State<DirectReceiptPrintDialog> {
  final TextEditingController _ipController = TextEditingController(text: 'COM4');
  final TextEditingController _portController = TextEditingController(text: '9100');

  ReceiptPaperWidth _paperWidth = ReceiptPaperWidth.width58mm;
  bool _kickCashDrawer = false;
  bool _showTechnicalSetup = false;
  bool _isTesting = false;
  bool _isPrinting = false;
  String? _statusMessage;
  bool _isSuccessStatus = false;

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
    final sw = widget.language == AppLanguage.swahili;
    setState(() {
      _isTesting = false;
      _isSuccessStatus = isOnline;
      _statusMessage = isOnline
          ? (sw ? 'Printa Tayari ($target)' : 'Printer Ready ($target)')
          : (sw ? 'Printa Haipatikani ($target)' : 'Printer Offline ($target)');
    });
  }

  Future<void> _printReceipt() async {
    setState(() {
      _isPrinting = true;
      _statusMessage = null;
    });

    final target = _ipController.text.trim();
    final port = int.tryParse(_portController.text.trim()) ?? 9100;

    final receiptBytes = EscPosReceiptService.buildInvoiceReceiptBytes(
      widget.invoice,
      businessUnit: widget.businessUnit,
      width: _paperWidth,
      kickCashDrawer: _kickCashDrawer,
      language: widget.language,
    );

    final result = await NetworkPrinterService.printDirectToNetwork(
      ipAddress: target,
      port: port,
      rawBytes: receiptBytes,
    );

    if (!mounted) return;
    final sw = widget.language == AppLanguage.swahili;
    setState(() {
      _isPrinting = false;
      _isSuccessStatus = result.isSuccess;
      _statusMessage = result.isSuccess
          ? (sw ? 'Risiti Imechapishwa' : 'Receipt Printed')
          : result.message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.language == AppLanguage.swahili;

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
            child: const Icon(Icons.receipt_long_rounded, color: AppColors.primaryBlue, size: 22),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  sw ? 'Risiti ya Joto' : 'Thermal Receipt',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                ),
                Text(
                  widget.invoice.invoiceNumber,
                  style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                ),
              ],
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: Responsive.dialogWidth(context, maxWidth: 440),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Paper Width Selection
              Text(
                sw ? 'Ukubwa wa Karatasi' : 'Paper Size',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
              ),
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      selected: _paperWidth == ReceiptPaperWidth.width58mm,
                      label: Text(sw ? 'Karatasi 58mm' : '58mm Paper'),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                      onSelected: (val) {
                        if (val) setState(() => _paperWidth = ReceiptPaperWidth.width58mm);
                      },
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: ChoiceChip(
                      selected: _paperWidth == ReceiptPaperWidth.width80mm,
                      label: Text(sw ? 'Karatasi 80mm' : '80mm Paper'),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                      onSelected: (val) {
                        if (val) setState(() => _paperWidth = ReceiptPaperWidth.width80mm);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),

              // 1-Tap Connection Test + Technical Setup Toggle
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => setState(() => _showTechnicalSetup = !_showTechnicalSetup),
                      icon: Icon(
                        _showTechnicalSetup ? Icons.expand_less_rounded : Icons.tune_rounded,
                        size: 16,
                      ),
                      label: Text(
                        sw ? 'Mipangilio ya Kiufundi' : 'Technical Setup',
                        overflow: TextOverflow.ellipsis,
                      ),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        alignment: Alignment.centerLeft,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  OutlinedButton.icon(
                    onPressed: _isTesting ? null : _testConnection,
                    icon: _isTesting
                        ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.wifi_tethering_rounded, size: 16),
                    label: Text(sw ? 'Pima' : 'Test'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                    ),
                  ),
                ],
              ),

              if (_showTechnicalSetup) ...[
                const SizedBox(height: AppSpacing.md),
                Material(
                  color: AppColors.subtleSurface,
                  shape: RoundedRectangleBorder(
                    borderRadius: AppRadius.radiusMd,
                    side: const BorderSide(color: AppColors.borderLight),
                  ),
                  child: Padding(
                    padding: AppSpacing.paddingMd,
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: TextField(
                                controller: _ipController,
                                onChanged: (_) => setState(() {}),
                                decoration: InputDecoration(
                                  labelText: sw ? 'Anwani ya Printa' : 'Printer Address',
                                  hintText: 'USB / IP',
                                  prefixIcon: const Icon(Icons.print_outlined, size: 18),
                                  border: const OutlineInputBorder(),
                                  isDense: true,
                                  filled: true,
                                  fillColor: Colors.white,
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            if (!_ipController.text.toUpperCase().startsWith('COM'))
                              Expanded(
                                flex: 1,
                                child: TextField(
                                  controller: _portController,
                                  keyboardType: TextInputType.number,
                                  decoration: InputDecoration(
                                    labelText: sw ? 'Mlango' : 'Port',
                                    border: const OutlineInputBorder(),
                                    isDense: true,
                                    filled: true,
                                    fillColor: Colors.white,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            sw ? 'Fungua Droo ya Pesa' : 'Open Cash Drawer',
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                          ),
                          value: _kickCashDrawer,
                          onChanged: (val) => setState(() => _kickCashDrawer = val),
                        ),
                      ],
                    ),
                  ),
                ),
              ],

              if (_statusMessage != null) ...[
                const SizedBox(height: AppSpacing.base),
                Container(
                  padding: AppSpacing.paddingMd,
                  decoration: BoxDecoration(
                    color: _isSuccessStatus
                        ? AppColors.successGreenBg
                        : AppColors.dangerRedBg,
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
          style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
          child: Text(sw ? 'Funga' : 'Close'),
        ),
        ElevatedButton.icon(
          onPressed: _isPrinting ? null : _printReceipt,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primaryBlue,
            foregroundColor: Colors.white,
            minimumSize: const Size(0, 48),
          ),
          icon: _isPrinting
              ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Icon(Icons.print_rounded, size: 16),
          label: Text(sw ? 'Chapisha Risiti' : 'Print Receipt'),
        ),
      ],
    );
  }
}
