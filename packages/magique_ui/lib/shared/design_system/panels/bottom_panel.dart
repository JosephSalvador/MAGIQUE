// Magique Enterprise 5-Panel Architecture: Panel 5 (Bottom Panel)
// Responsibility: Hardware Telemetry Status Bar & Floating Sticky Bulk Action Dock

import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/responsive.dart';
import 'panel_contracts.dart';

class MagiqueBottomPanel extends StatelessWidget {
  final PanelHardwareTelemetry telemetry;
  final int selectedCount;
  final List<PanelBulkAction> bulkActions;
  final VoidCallback? onClearSelection;
  final List<String>? keyboardHints;
  final bool isSwahili;
  final bool hideOnMobileWhenNormal;

  const MagiqueBottomPanel({
    super.key,
    this.telemetry = const PanelHardwareTelemetry(),
    this.selectedCount = 0,
    this.bulkActions = const [],
    this.onClearSelection,
    this.keyboardHints,
    this.isSwahili = false,
    this.hideOnMobileWhenNormal = false,
  });

  @override
  Widget build(BuildContext context) {
    final isMobile = Responsive.isMobile(context);
    final hasBulkSelection = selectedCount > 0 && bulkActions.isNotEmpty;

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      transitionBuilder: (child, animation) {
        return SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 1),
            end: Offset.zero,
          ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
          child: child,
        );
      },
      child: hasBulkSelection
          ? _buildBulkActionDock(context, isMobile)
          : _buildTelemetryStatusBar(context, isMobile),
    );
  }

  /// 1. Floating Sticky Bulk Action Dock (When items are selected in Center Table)
  Widget _buildBulkActionDock(BuildContext context, bool isMobile) {
    return Container(
      key: const ValueKey('bulk_dock'),
      height: isMobile ? 64 : 54,
      padding: EdgeInsets.symmetric(horizontal: isMobile ? 12 : 20, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B), // Deep Slate Navy
        border: const Border(
          top: BorderSide(color: Color(0xFF334155), width: 1.5),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 16,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: Row(
        children: [
          // Selection Counter Badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.primaryBlue,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.check_circle_rounded, size: 14, color: Colors.white),
                const SizedBox(width: 6),
                Text(
                  isSwahili ? '$selectedCount zimechaguliwa' : '$selectedCount Selected',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),

          if (onClearSelection != null) ...[
            const SizedBox(width: 8),
            TextButton(
              onPressed: onClearSelection,
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF94A3B8),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                minimumSize: Size.zero,
              ),
              child: Text(
                isSwahili ? 'Ghairi' : 'Deselect',
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
              ),
            ),
          ],

          const Spacer(),

          // Dynamic Bulk Action Buttons
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: bulkActions.map((action) {
                final isDestructive = action.isDestructive;
                return Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: ElevatedButton.icon(
                    onPressed: action.onTap,
                    icon: Icon(action.icon, size: 14, color: Colors.white),
                    label: Text(
                      action.label,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: action.customColor ??
                          (isDestructive ? AppColors.dangerRed : const Color(0xFF334155)),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  /// 2. Telemetry Status Bar (Hardware, Offline Sync, SSE Network & Keyboard Hints)
  Widget _buildTelemetryStatusBar(BuildContext context, bool isMobile) {
    if (isMobile) {
      // Big-system mobile minimalism: when bottom navigation bar is present and
      // there are no offline queued syncs, stay 0px so phones don't show double bottom bars.
      if (hideOnMobileWhenNormal &&
          telemetry.pendingOfflineSyncCount == 0 &&
          telemetry.isOnline) {
        return const SizedBox.shrink(key: ValueKey('telemetry_mobile_hidden'));
      }

      // Streamlined mobile telemetry bar
      return Container(
        key: const ValueKey('telemetry_mobile'),
        height: 26,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        color: AppColors.subtleSurface,
        child: Row(
          children: [
            _buildStatusDot(
              isSuccess: telemetry.isOnline,
              label: telemetry.isOnline ? 'Online' : 'Offline',
            ),
            const Spacer(),
            if (telemetry.pendingOfflineSyncCount > 0)
              _buildOfflineSyncBadge(telemetry.pendingOfflineSyncCount),
          ],
        ),
      );
    }

    final isDesktop = Responsive.isDesktop(context);

    return Container(
      key: const ValueKey('telemetry_desktop'),
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(color: AppColors.borderLight, width: 1.0),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxW = constraints.maxWidth;
          final showHints = isDesktop && maxW >= 1150;
          final showPrinter = maxW >= 750;
          final showSse = maxW >= 560;

          return Row(
            children: [
              // A. Hardware Scanner Indicator
              _buildHardwareIndicator(
                icon: Icons.qr_code_scanner_rounded,
                label: telemetry.scannerName,
                isConnected: telemetry.isScannerConnected,
              ),

              if (showPrinter) ...[
                const SizedBox(width: 12),
                // B. Thermal Receipt / Label Printer Indicator
                _buildHardwareIndicator(
                  icon: Icons.print_rounded,
                  label: telemetry.printerName,
                  isConnected: telemetry.isPrinterConnected,
                ),
              ],

              if (showSse) ...[
                const SizedBox(width: 12),
                // C. Real-Time SSE Stream State
                _buildStatusDot(
                  isSuccess: telemetry.isSseConnected,
                  label: telemetry.isSseConnected ? 'Live SSE Stream' : 'SSE Reconnecting',
                ),
              ],

              const Spacer(),

              // D. Offline Queue Telemetry
              if (telemetry.pendingOfflineSyncCount > 0) ...[
                _buildOfflineSyncBadge(telemetry.pendingOfflineSyncCount),
                if (showHints) const SizedBox(width: 12),
              ],

              // E. Keyboard Shortcut Hints (Wide Desktop >= 1150px)
              if (showHints) _buildKeyboardHints(),
            ],
          );
        },
      ),
    );
  }

  Widget _buildHardwareIndicator({
    required IconData icon,
    required String label,
    required bool isConnected,
  }) {
    final color = isConnected ? AppColors.successGreen : AppColors.textMuted;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 5),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 160),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: isConnected ? AppColors.textSecondary : AppColors.textMuted,
            ),
          ),
        ),
        const SizedBox(width: 4),
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
      ],
    );
  }

  Widget _buildStatusDot({required bool isSuccess, required String label}) {
    final color = isSuccess ? AppColors.successGreen : AppColors.warningAmber;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildOfflineSyncBadge(int count) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1.5),
      decoration: BoxDecoration(
        color: AppColors.warningAmber.withOpacity(0.15),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.warningAmber.withOpacity(0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.sync_rounded, size: 12, color: AppColors.warningAmber),
          const SizedBox(width: 4),
          Text(
            '$count pending sync',
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: AppColors.warningAmber,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKeyboardHints() {
    final defaultHints = keyboardHints ??
        const [
          '[Ctrl+K] Search',
          '[F2] Quick Scan',
          '[Esc] Close Panel',
        ];

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: defaultHints
          .map((hint) => Padding(
                padding: const EdgeInsets.only(left: 10),
                child: Text(
                  hint,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w600,
                    color: AppColors.textMuted,
                  ),
                ),
              ))
          .toList(),
    );
  }
}
