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
    setState(() {
      _isTesting = false;
      _isSuccessStatus = isOnline;
      _statusMessage = isOnline
          ? (widget.language == AppLanguage.swahili
              ? 'Printa ipo hewani ($target)!'
              : 'Printer port is ONLINE and ready ($target)!')
          : (widget.language == AppLanguage.swahili
              ? 'Haikuweza kuunganishwa na printa kwenye $target. Hakiki Bluetooth au USB.'
              : 'Could not connect to printer at $target. Check Bluetooth or USB.');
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
    setState(() {
      _isPrinting = false;
      _isSuccessStatus = result.isSuccess;
      _statusMessage = result.isSuccess
          ? (widget.language == AppLanguage.swahili
              ? 'Risiti imechapishwa kikamilifu kwenye printa ya joto!'
              : 'Receipt successfully printed to thermal POS printer!')
          : result.message;
    });
  }

  @override
  Widget build(BuildContext context) {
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
            child: const Icon(Icons.receipt_long_rounded, color: AppColors.primaryBlue, size: 22),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isSwahili ? 'Chapisha Risiti ya Joto (ESC/POS)' : 'Thermal POS Receipt Print',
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
        width: Responsive.dialogWidth(context, maxWidth: 480),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                isSwahili
                    ? 'Inatuma amri za ESC/POS moja kwa moja kupitia Bluetooth/USB (COM4) au LAN TCP (Port 9100).'
                    : 'Sends raw ESC/POS commands over Bluetooth/USB (COM4) or LAN TCP (Port 9100).',
                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              const SizedBox(height: AppSpacing.base),

              // Network / Serial configuration
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: _ipController,
                      decoration: InputDecoration(
                        labelText: isSwahili ? 'Mlango au IP ya Printa' : 'Printer Port or IP',
                        hintText: 'COM4 au 192.168.1.200',
                        prefixIcon: const Icon(Icons.bluetooth_connected_rounded, size: 18),
                        border: const OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  if (!_ipController.text.toUpperCase().startsWith('COM')) ...[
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
              const SizedBox(height: AppSpacing.base),

              // Paper Size Selection
              Text(
                isSwahili ? 'Upana wa Karatasi ya Joto:' : 'Thermal Paper Width:',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
              ),
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      selected: _paperWidth == ReceiptPaperWidth.width58mm,
                      label: const Text('58mm (KD582 / Mobile)'),
                      onSelected: (val) {
                        if (val) setState(() => _paperWidth = ReceiptPaperWidth.width58mm);
                      },
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: ChoiceChip(
                      selected: _paperWidth == ReceiptPaperWidth.width80mm,
                      label: const Text('80mm (Standard POS)'),
                      onSelected: (val) {
                        if (val) setState(() => _paperWidth = ReceiptPaperWidth.width80mm);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.base),

              // Cash Drawer Toggle
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  isSwahili ? 'Fungua Droo ya Pesa (Kick Pulse)' : 'Open Cash Drawer (Kick Pulse)',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
                subtitle: Text(
                  isSwahili ? 'Hutuma amri ya ESC/POS kufungua droo ya fedha' : 'Sends RJ11 pulse to open physical cash till',
                  style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                ),
                value: _kickCashDrawer,
                onChanged: (val) => setState(() => _kickCashDrawer = val),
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
          child: Text(isSwahili ? 'Funga' : 'Close'),
        ),
        ElevatedButton.icon(
          onPressed: _isPrinting ? null : _printReceipt,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primaryBlue,
            foregroundColor: Colors.white,
          ),
          icon: _isPrinting
              ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Icon(Icons.print_rounded, size: 16),
          label: Text(isSwahili ? 'Chapisha Risiti' : 'Print Receipt'),
        ),
      ],
    );
  }
}
