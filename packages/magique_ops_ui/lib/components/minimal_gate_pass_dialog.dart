import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/core/utils/responsive.dart';

class GatePassItemPreview {
  final String tag;
  final String name;
  final int quantity;
  final String? serialNumber;

  const GatePassItemPreview({
    required this.tag,
    required this.name,
    this.quantity = 1,
    this.serialNumber,
  });
}

class MinimalGatePassDialog extends StatelessWidget {
  final String waybillNumber;
  final String custodian;
  final String gigName;
  final DateTime issuedAt;
  final DateTime? expectedReturnDate;
  final List<GatePassItemPreview> items;
  final String issuedBy;
  final VoidCallback? onPrint;

  const MinimalGatePassDialog({
    super.key,
    required this.waybillNumber,
    required this.custodian,
    required this.gigName,
    required this.issuedAt,
    this.expectedReturnDate,
    required this.items,
    this.issuedBy = 'Store Operations',
    this.onPrint,
  });

  static Future<void> show({
    required BuildContext context,
    required String waybillNumber,
    required String custodian,
    required String gigName,
    required DateTime issuedAt,
    DateTime? expectedReturnDate,
    required List<GatePassItemPreview> items,
    String issuedBy = 'Store Operations',
    VoidCallback? onPrint,
  }) {
    return showDialog(
      context: context,
      builder: (ctx) => MinimalGatePassDialog(
        waybillNumber: waybillNumber,
        custodian: custodian,
        gigName: gigName,
        issuedAt: issuedAt,
        expectedReturnDate: expectedReturnDate,
        items: items,
        issuedBy: issuedBy,
        onPrint: onPrint,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dateStr = '${issuedAt.day.toString().padLeft(2, '0')}/${issuedAt.month.toString().padLeft(2, '0')}/${issuedAt.year} ${issuedAt.hour.toString().padLeft(2, '0')}:${issuedAt.minute.toString().padLeft(2, '0')}';
    final returnStr = expectedReturnDate != null
        ? '${expectedReturnDate!.day.toString().padLeft(2, '0')}/${expectedReturnDate!.month.toString().padLeft(2, '0')}/${expectedReturnDate!.year}'
        : 'Open Return';

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: AppRadius.radiusXl),
      contentPadding: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      content: SizedBox(
        width: Responsive.dialogWidth(context, maxWidth: 480),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Dark Header Card
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Color(0xFF071120),
                    Color(0xFF0E1F38),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.successGreen.withValues(alpha: 0.18),
                      borderRadius: AppRadius.radiusMd,
                      border: Border.all(color: AppColors.successGreen.withValues(alpha: 0.4)),
                    ),
                    child: const Icon(Icons.verified_rounded, color: AppColors.successGreen, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'MAGIQUE GROUP · GATE PASS',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.1,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          waybillNumber,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white70, size: 20),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),

            // Pass Content
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Metadata Box
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: AppColors.subtleSurface,
                      borderRadius: AppRadius.radiusMd,
                      border: Border.all(color: AppColors.borderLight),
                    ),
                    child: Column(
                      children: [
                        _buildMetaRow('Custodian', custodian, isBold: true),
                        const SizedBox(height: 6),
                        _buildMetaRow('Project / Purpose', gigName),
                        const SizedBox(height: 6),
                        _buildMetaRow('Issued At', dateStr),
                        const SizedBox(height: 6),
                        _buildMetaRow('Expected In', returnStr, highlight: true),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Equipment Items List
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'EQUIPMENT (${items.length} ${items.length == 1 ? 'ITEM' : 'ITEMS'})',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textSecondary,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const Text(
                        'QTY',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 180),
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          for (int i = 0; i < items.length; i++) ...[
                            if (i > 0) const Divider(height: 12),
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: AppColors.primaryBlueTint,
                                    borderRadius: AppRadius.radiusXs,
                                  ),
                                  child: Text(
                                    items[i].tag,
                                    style: const TextStyle(
                                      color: AppColors.primaryBlue,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 10,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        items[i].name,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 12.5,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      if (items[i].serialNumber != null && items[i].serialNumber!.isNotEmpty)
                                        Text(
                                          'SN: ${items[i].serialNumber}',
                                          style: const TextStyle(fontSize: 10, color: AppColors.textMuted),
                                        ),
                                    ],
                                  ),
                                ),
                                Text(
                                  '${items[i].quantity}x',
                                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Verification Seal & QR Box
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.successBg,
                      borderRadius: AppRadius.radiusMd,
                      border: Border.all(color: AppColors.successGreen.withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      children: [
                        // Compact QR Icon / Simulation
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: AppRadius.radiusSm,
                            border: Border.all(color: AppColors.borderLight),
                          ),
                          child: const Icon(Icons.qr_code_2_rounded, size: 36, color: AppColors.textPrimary),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: const [
                                  Icon(Icons.check_circle_rounded, size: 14, color: AppColors.successGreen),
                                  SizedBox(width: 4),
                                  Text(
                                    'SYSTEM AUTHORIZED',
                                    style: TextStyle(
                                      color: AppColors.successGreen,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Issued by $issuedBy · Show this screen to security gate guard.',
                                style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Actions Strip
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: const BoxDecoration(
                color: AppColors.subtleSurface,
                border: Border(top: BorderSide(color: AppColors.borderLight)),
              ),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: waybillNumber));
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Copied $waybillNumber to clipboard'),
                          duration: const Duration(seconds: 1),
                        ),
                      );
                    },
                    icon: const Icon(Icons.copy_rounded, size: 14),
                    label: const Text('Copy #', style: TextStyle(fontSize: 11.5)),
                  ),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (onPrint != null)
                        TextButton.icon(
                          onPressed: () {
                            Navigator.of(context).pop();
                            onPrint!();
                          },
                          icon: const Icon(Icons.print_rounded, size: 14),
                          label: const Text('Print', style: TextStyle(fontSize: 11.5)),
                        ),
                      ElevatedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryBlue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        ),
                        child: const Text('Done', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetaRow(String label, String value, {bool isBold = false, bool highlight = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: isBold ? FontWeight.w800 : (highlight ? FontWeight.w700 : FontWeight.w600),
              color: highlight ? AppColors.warningAmber : AppColors.textPrimary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.end,
          ),
        ),
      ],
    );
  }
}
