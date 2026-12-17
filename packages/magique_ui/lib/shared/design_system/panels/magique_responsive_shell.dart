// Magique Enterprise 5-Panel Architecture: Master Orchestrator Shell
// Combines Panel 1 (Top), Panel 2 (Left), Panel 3 (Center), Panel 4 (Right), and Panel 5 (Bottom)

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/utils/responsive.dart';
import 'panel_contracts.dart';
import 'right_panel.dart';

class MagiqueResponsiveShell extends StatefulWidget {
  final Widget topPanel;
  final Widget leftPanel;
  final Widget centerPanel;
  final Widget? rightPanelContent;
  final String? rightPanelTitle;
  final String? rightPanelSubtitle;
  final Widget? rightPanelBadge;
  final List<Widget>? rightPanelActions;
  final VoidCallback? onCloseRightPanel;
  final Widget bottomPanel;
  final Widget? mobileBottomNavBar;
  final Widget? drawer;
  final GlobalKey<ScaffoldState>? scaffoldKey;
  final bool isLeftCollapsed;
  final VoidCallback? onToggleLeftCollapse;
  final double leftExpandedWidth;
  final double leftCompactWidth;
  final double rightWidth;
  final MagiquePanelController? controller;

  const MagiqueResponsiveShell({
    super.key,
    required this.topPanel,
    required this.leftPanel,
    required this.centerPanel,
    this.rightPanelContent,
    this.rightPanelTitle,
    this.rightPanelSubtitle,
    this.rightPanelBadge,
    this.rightPanelActions,
    this.onCloseRightPanel,
    required this.bottomPanel,
    this.mobileBottomNavBar,
    this.drawer,
    this.scaffoldKey,
    this.isLeftCollapsed = false,
    this.onToggleLeftCollapse,
    this.leftExpandedWidth = 256.0,
    this.leftCompactWidth = 72.0,
    this.rightWidth = 460.0,
    this.controller,
  });

  @override
  State<MagiqueResponsiveShell> createState() => _MagiqueResponsiveShellState();
}

class _MagiqueResponsiveShellState extends State<MagiqueResponsiveShell> {
  late final GlobalKey<ScaffoldState> _effectiveScaffoldKey;

  @override
  void initState() {
    super.initState();
    _effectiveScaffoldKey = widget.scaffoldKey ?? GlobalKey<ScaffoldState>();
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = Responsive.isMobile(context);
    final isDesktop = Responsive.isDesktop(context);

    final effectiveRightContent =
        widget.rightPanelContent ?? widget.controller?.rightPanelContent;
    final effectiveRightTitle =
        widget.rightPanelTitle ?? widget.controller?.rightPanelTitle ?? 'Inspection';
    final hasRightPanel = effectiveRightContent != null;

    final scaffold = CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (hasRightPanel) {
            if (widget.onCloseRightPanel != null) {
              widget.onCloseRightPanel!();
            } else {
              widget.controller?.closeRightPanel();
            }
          } else if (widget.controller?.hasActiveBulkSelection == true) {
            widget.controller?.clearBulkSelection();
          }
        },
      },
      child: Scaffold(
        key: _effectiveScaffoldKey,
        backgroundColor: Colors.white,

        // Off-Canvas Drawer (Left Panel representation on Mobile & Tablet)
        drawer: isDesktop
            ? null
            : (widget.drawer ??
                Drawer(
                  width: Responsive.dialogWidth(context, maxWidth: 276, horizontalInset: 48),
                  child: widget.leftPanel,
                )),

        // Mobile Bottom Navigation Bar (if provided on mobile phones)
        bottomNavigationBar: isMobile ? widget.mobileBottomNavBar : null,

        body: Row(
          children: [
            // PANEL 2: LEFT PANEL (Full-height collapsible sidebar on Desktop)
            if (isDesktop)
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                width: widget.isLeftCollapsed
                    ? widget.leftCompactWidth
                    : widget.leftExpandedWidth,
                child: widget.leftPanel,
              ),

            // MAIN WORKSPACE COLUMN (Panels 1, 3, 4, 5)
            Expanded(
              child: Column(
                children: [
                  // PANEL 1: TOP PANEL (Global Header, Branch Switcher, Search & Alerts)
                  widget.topPanel,

                  // MIDDLE WORKSPACE STAGE (Panel 3 Center + Panel 4 Right Inspector)
                  Expanded(
                    child: Row(
                      children: [
                        // PANEL 3: CENTER PANEL (Flexible Master Workspace)
                        Expanded(
                          child: widget.centerPanel,
                        ),

                        // PANEL 4: RIGHT PANEL (Inline Persistent Slide-Over Inspector on Desktop)
                        if (isDesktop && hasRightPanel)
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            curve: Curves.easeOutCubic,
                            width: Responsive.isWideDesktop(context)
                                ? widget.rightWidth
                                : 380.0,
                            child: MagiqueRightPanel(
                              title: effectiveRightTitle,
                              subtitle: widget.rightPanelSubtitle,
                              statusBadge: widget.rightPanelBadge,
                              footerActions: widget.rightPanelActions,
                              onClose: widget.onCloseRightPanel ??
                                  () => widget.controller?.closeRightPanel(),
                              child: effectiveRightContent,
                            ),
                          ),
                      ],
                    ),
                  ),

                  // PANEL 5: BOTTOM PANEL (Hardware Telemetry Status / Sticky Bulk Dock)
                  widget.bottomPanel,
                ],
              ),
            ),
          ],
        ),
      ),
    );

    if (widget.controller != null) {
      return MagiquePanelScope(
        controller: widget.controller!,
        child: scaffold,
      );
    }
    return scaffold;
  }
}
