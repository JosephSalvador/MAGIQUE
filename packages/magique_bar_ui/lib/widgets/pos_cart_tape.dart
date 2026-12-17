import 'package:flutter/material.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';
import '../bar_ui_kit.dart';

class PosCartLineItem {
  final String key;
  final String? productId;
  final String? recipeId;
  final String saleMode;
  final String label;
  final String stationName;
  final double unitPriceTzs;
  int quantity;

  PosCartLineItem({
    required this.key,
    this.productId,
    this.recipeId,
    required this.saleMode,
    required this.label,
    required this.stationName,
    required this.unitPriceTzs,
    this.quantity = 1,
  });

  double get lineTotal => unitPriceTzs * quantity;
}

/// Minimalist Cart Tape & Fast Tender Actions.
class PosCartTape extends StatelessWidget {
  final String tableLabel;
  final String paymentMode;
  final String? activeTabOrderNumber;
  final String? attachedGuestName;
  final Map<String, PosCartLineItem> cart;
  final bool isSwahili;
  final bool submitting;
  final void Function(String key, int delta) onUpdateQty;
  final VoidCallback onClear;
  final void Function([double? cashGiven]) onPayAndPour;
  final VoidCallback onSendToTab;
  final VoidCallback? onAttachGuest;
  final VoidCallback? onRepeatLastRound;
  final bool canRepeatLastRound;
  final bool isTakeaway;
  final ValueChanged<bool>? onToggleTakeaway;
  final bool darkMode;

  const PosCartTape({
    super.key,
    required this.tableLabel,
    this.paymentMode = 'OpenTab',
    this.activeTabOrderNumber,
    this.attachedGuestName,
    required this.cart,
    required this.isSwahili,
    required this.submitting,
    required this.onUpdateQty,
    required this.onClear,
    required this.onPayAndPour,
    required this.onSendToTab,
    this.onAttachGuest,
    this.onRepeatLastRound,
    this.canRepeatLastRound = false,
    this.isTakeaway = false,
    this.onToggleTakeaway,
    this.darkMode = false,
  });

  @override
  Widget build(BuildContext context) {
    final sw = isSwahili;
    final palette = BarPosPalette.of(darkMode);
    final total = cart.values.fold(0.0, (acc, e) => acc + e.lineTotal);
    final isOpenTab = paymentMode == 'OpenTab' && !isTakeaway;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.receipt_long_rounded, size: 18, color: palette.ink),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$tableLabel · ${cart.length}',
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: palette.ink),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        MagiqueStatusBadge.trafficLight(
                          status: isOpenTab
                              ? (sw ? 'Bili ya Meza' : 'Open Tab')
                              : (sw ? 'Lipa Kwanza' : 'Pay First'),
                          tone: isOpenTab ? TrafficLightTone.green : TrafficLightTone.amber,
                        ),
                        if (onToggleTakeaway != null)
                          InkWell(
                            onTap: () => onToggleTakeaway!(!isTakeaway),
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: isTakeaway
                                    ? AppColors.warningAmber.withValues(alpha: 0.16)
                                    : palette.subtleSurface,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: isTakeaway ? AppColors.warningAmber : palette.border,
                                ),
                              ),
                              child: Text(
                                isTakeaway
                                    ? (sw ? '🛍️ Takeaway' : '🛍️ Takeaway')
                                    : (sw ? '🪑 Hapa' : '🪑 Dine-In'),
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: isTakeaway ? AppColors.warningAmber : palette.ink,
                                ),
                              ),
                            ),
                          ),
                        if (activeTabOrderNumber != null)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(color: palette.subtleSurface, borderRadius: BorderRadius.circular(5)),
                            child: Text(
                              activeTabOrderNumber!,
                              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: palette.muted),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              if (onAttachGuest != null)
                InkWell(
                  onTap: onAttachGuest,
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: attachedGuestName != null ? AppColors.successBg : palette.subtleSurface,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: attachedGuestName != null ? AppColors.successGreen : palette.border),
                    ),
                    child: Text(
                      attachedGuestName != null ? '👤 $attachedGuestName' : (sw ? '+ Mteja' : '+ Guest'),
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: attachedGuestName != null ? AppColors.successGreen : palette.ink,
                      ),
                    ),
                  ),
                ),
              if (cart.isNotEmpty) ...[
                const SizedBox(width: 8),
                InkWell(
                  onTap: onClear,
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                    alignment: Alignment.center,
                    child: Text(
                      sw ? 'Futa' : 'Clear',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.dangerRed,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          Divider(height: 18, color: palette.border),

          if (cart.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Column(
                  children: [
                    Icon(Icons.local_bar_outlined, size: 32, color: palette.muted),
                    const SizedBox(height: 8),
                    Text(
                      sw ? 'Gusa vinywaji' : 'Tap items',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: palette.muted),
                    ),
                    if (canRepeatLastRound && onRepeatLastRound != null) ...[
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 48,
                        child: OutlinedButton.icon(
                          onPressed: onRepeatLastRound,
                          icon: const Icon(Icons.replay_rounded, size: 17),
                          label: Text(sw ? 'Rudia Raundi' : 'Repeat Round'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            )
          else ...[
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 320),
              child: ListView(
                shrinkWrap: true,
                children: cart.values.map((item) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                item.label,
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: palette.ink),
                              ),
                            ),
                            Text(
                              BarClassic.tzs(item.lineTotal),
                              style: AppTypography.tabularStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: palette.ink),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        MagiqueQuickStepper(
                          value: item.quantity,
                          min: 0,
                          onChanged: (next) {
                            if (next == item.quantity) return;
                            onUpdateQty(item.key, next > item.quantity ? 1 : -1);
                          },
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),

            Divider(height: 20, color: palette.border),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(sw ? 'JUMLA' : 'TOTAL', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: palette.ink)),
                Text(
                  BarClassic.tzs(total),
                  style: AppTypography.tabularStyle(fontSize: 22, fontWeight: FontWeight.w900, color: palette.ink),
                ),
              ],
            ),
            const SizedBox(height: 12),

            SizedBox(
              height: 56,
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: submitting ? null : onSendToTab,
                icon: const Icon(Icons.send_rounded),
                label: Text(sw ? 'Tuma oda' : 'Send order'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
