// Magique Enterprise Multi-Panel Contracts & Models
// Architecture: 5-Panel Adaptive UI Layout (Top, Left, Center, Right, Bottom)

import 'package:flutter/material.dart';

/// The 5 cardinal UI panels in the system.
enum PanelPosition {
  top,
  left,
  center,
  right,
  bottom,
}

/// Responsive display modes for the Left Navigation Panel.
enum LeftPanelMode {
  /// Expanded sidebar with text labels and category hierarchies (Desktop: ~240-256px).
  expanded,

  /// Compact icon rail with hover tooltips (Tablet / Compact Desktop: ~64-72px).
  compactRail,

  /// Hidden off-canvas; accessible via hamburger menu drawer (Mobile: < 640px).
  hiddenDrawer,
}

/// Responsive display modes for the Right Contextual Inspector Panel.
enum RightPanelMode {
  /// Inline persistent side pane side-by-side with the center workspace (Desktop: ~420-480px).
  persistentSidePane,

  /// Overlay drawer with backdrop scrim (Tablet / Laptops).
  overlayDrawer,

  /// Draggable modal bottom sheet sliding up from bottom (Mobile phones).
  modalBottomSheet,

  /// Closed / Inactive.
  hidden,
}

/// Display mode for the KPI metric card strip in the Center Panel.
enum KpiStripLayout {
  /// 4 cards side-by-side in a single row (Desktop >= 1024px).
  singleRow4,

  /// 2x2 grid with 2 rows of 2 cards (Tablet 640px - 1023px).
  grid2x2,

  /// Horizontal swipeable carousel with page snap (Mobile < 640px).
  carousel,
}

/// Hardware and real-time network connectivity telemetry model for the Bottom Panel.
@immutable
class PanelHardwareTelemetry {
  final bool isScannerConnected;
  final String scannerName;
  final bool isPrinterConnected;
  final String printerName;
  final bool isOnline;
  final int pendingOfflineSyncCount;
  final bool isSseConnected;

  const PanelHardwareTelemetry({
    this.isScannerConnected = true,
    this.scannerName = 'USB HID Barcode Scanner',
    this.isPrinterConnected = true,
    this.printerName = 'ESC/POS Thermal (80mm)',
    this.isOnline = true,
    this.pendingOfflineSyncCount = 0,
    this.isSseConnected = true,
  });

  PanelHardwareTelemetry copyWith({
    bool? isScannerConnected,
    String? scannerName,
    bool? isPrinterConnected,
    String? printerName,
    bool? isOnline,
    int? pendingOfflineSyncCount,
    bool? isSseConnected,
  }) {
    return PanelHardwareTelemetry(
      isScannerConnected: isScannerConnected ?? this.isScannerConnected,
      scannerName: scannerName ?? this.scannerName,
      isPrinterConnected: isPrinterConnected ?? this.isPrinterConnected,
      printerName: printerName ?? this.printerName,
      isOnline: isOnline ?? this.isOnline,
      pendingOfflineSyncCount: pendingOfflineSyncCount ?? this.pendingOfflineSyncCount,
      isSseConnected: isSseConnected ?? this.isSseConnected,
    );
  }
}

/// Action item displayed in the Bottom Panel's Sticky Bulk Action Dock.
@immutable
class PanelBulkAction {
  final String id;
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool isDestructive;
  final Color? customColor;

  const PanelBulkAction({
    required this.id,
    required this.label,
    required this.icon,
    required this.onTap,
    this.isDestructive = false,
    this.customColor,
  });
}

/// Navigation item model for the Left Panel.
@immutable
class PanelNavItem {
  final String id;
  final String label;
  final IconData icon;
  final IconData? activeIcon;
  final int? badgeCount;
  final Color? badgeColor;
  final VoidCallback onTap;
  final bool isSelected;
  final List<PanelNavSubItem>? subItems;

  const PanelNavItem({
    required this.id,
    required this.label,
    required this.icon,
    this.activeIcon,
    this.badgeCount,
    this.badgeColor,
    required this.onTap,
    this.isSelected = false,
    this.subItems,
  });
}

/// Sub-item navigation node for hierarchical categories.
@immutable
class PanelNavSubItem {
  final String id;
  final String label;
  final VoidCallback onTap;
  final bool isSelected;

  const PanelNavSubItem({
    required this.id,
    required this.label,
    required this.onTap,
    this.isSelected = false,
  });
}

/// Controller to coordinate cross-panel interactions programmatically.
class MagiquePanelController extends ChangeNotifier {
  bool _isLeftPanelCollapsed = false;
  bool _isRightPanelOpen = false;
  Widget? _rightPanelContent;
  String _rightPanelTitle = '';
  List<PanelBulkAction> _activeBulkActions = const [];
  int _selectedItemCount = 0;

  bool get isLeftPanelCollapsed => _isLeftPanelCollapsed;
  bool get isRightPanelOpen => _isRightPanelOpen;
  Widget? get rightPanelContent => _rightPanelContent;
  String get rightPanelTitle => _rightPanelTitle;
  List<PanelBulkAction> get activeBulkActions => _activeBulkActions;
  int get selectedItemCount => _selectedItemCount;
  bool get hasActiveBulkSelection => _selectedItemCount > 0;

  void toggleLeftPanel() {
    _isLeftPanelCollapsed = !_isLeftPanelCollapsed;
    notifyListeners();
  }

  void setLeftPanelCollapsed(bool collapsed) {
    if (_isLeftPanelCollapsed != collapsed) {
      _isLeftPanelCollapsed = collapsed;
      notifyListeners();
    }
  }

  void openRightPanel({required String title, required Widget content}) {
    _rightPanelTitle = title;
    _rightPanelContent = content;
    _isRightPanelOpen = true;
    notifyListeners();
  }

  void closeRightPanel() {
    if (_isRightPanelOpen) {
      _isRightPanelOpen = false;
      _rightPanelContent = null;
      _rightPanelTitle = '';
      notifyListeners();
    }
  }

  void setBulkSelection({
    required int count,
    required List<PanelBulkAction> actions,
  }) {
    _selectedItemCount = count;
    _activeBulkActions = actions;
    notifyListeners();
  }

  void clearBulkSelection() {
    if (_selectedItemCount != 0 || _activeBulkActions.isNotEmpty) {
      _selectedItemCount = 0;
      _activeBulkActions = const [];
      notifyListeners();
    }
  }
}

/// Inherited scope enabling any screen, table, or widget in the tree to
/// control the 5-Panel Shell (open Right Panel, trigger Bottom Bulk Dock, toggle Left Rail).
class MagiquePanelScope extends InheritedNotifier<MagiquePanelController> {
  const MagiquePanelScope({
    super.key,
    required MagiquePanelController controller,
    required super.child,
  }) : super(notifier: controller);

  static MagiquePanelController? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<MagiquePanelScope>()
        ?.notifier;
  }

  static MagiquePanelController of(BuildContext context) {
    final controller = maybeOf(context);
    assert(controller != null, 'No MagiquePanelScope found in context.');
    return controller!;
  }
}
