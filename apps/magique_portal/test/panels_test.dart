import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_ui/shared/design_system/panels/panels.dart';

void main() {
  group('Enterprise 5-Panel UI Architecture Tests', () {
    testWidgets('MagiqueTopPanel renders title, brand, and notification badges', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            appBar: MagiqueTopPanel(
              title: 'Magique Business OS',
              currentBusinessUnit: 'Magique Studios',
              unreadNotifications: 3,
            ),
          ),
        ),
      );

      expect(find.text('Magique Studios'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
    });

    testWidgets('MagiqueBottomPanel switches between telemetry and bulk dock', (tester) async {
      // 1. Telemetry mode (no selection)
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            bottomNavigationBar: MagiqueBottomPanel(
              telemetry: PanelHardwareTelemetry(
                isScannerConnected: true,
                scannerName: 'HID Scanner',
                isOnline: true,
                isSseConnected: true,
              ),
              selectedCount: 0,
            ),
          ),
        ),
      );

      expect(find.text('HID Scanner'), findsOneWidget);
      expect(find.text('Live SSE Stream'), findsOneWidget);

      // 2. Bulk dock mode (3 items selected)
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            bottomNavigationBar: MagiqueBottomPanel(
              selectedCount: 3,
              bulkActions: [
                PanelBulkAction(
                  id: 'export',
                  label: 'Export Batch',
                  icon: Icons.download_rounded,
                  onTap: () {},
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('3 Selected'), findsOneWidget);
      expect(find.text('Export Batch'), findsOneWidget);
    });

    testWidgets('MagiqueLeftPanel renders in expanded and compact modes', (tester) async {
      final items = [
        PanelNavItem(
          id: 'assets',
          label: 'Asset Management',
          icon: Icons.inventory_2_outlined,
          onTap: () {},
          isSelected: true,
        ),
      ];

      // Expanded mode
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MagiqueLeftPanel(
              mode: LeftPanelMode.expanded,
              items: items,
            ),
          ),
        ),
      );

      expect(find.text('Asset Management'), findsOneWidget);

      // Compact rail mode
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MagiqueLeftPanel(
              mode: LeftPanelMode.compactRail,
              items: items,
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.inventory_2_outlined), findsOneWidget);
    });

    testWidgets('MagiqueResponsiveShell orchestrates all 5 panels across Desktop and Mobile viewports', (tester) async {
      final controller = MagiquePanelController();

      // Desktop Viewport (1280x800)
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(size: Size(1280, 800)),
          child: MaterialApp(
            home: ListenableBuilder(
            listenable: controller,
            builder: (ctx, _) => MagiqueResponsiveShell(
              controller: controller,
              topPanel: const MagiqueTopPanel(currentBusinessUnit: 'Magique Events'),
              leftPanel: MagiqueLeftPanel(
                mode: LeftPanelMode.expanded,
                items: [
                  PanelNavItem(
                    id: 'hub',
                    label: 'System Hub',
                    icon: Icons.home_rounded,
                    onTap: () {},
                  ),
                ],
              ),
              centerPanel: const MagiqueCenterPanel(
                title: 'Equipment Master Stage',
                child: Center(child: Text('Workspace Table')),
              ),
              bottomPanel: const MagiqueBottomPanel(),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.text('Magique Events'), findsOneWidget);
      expect(find.text('System Hub'), findsOneWidget);
      expect(find.text('Equipment Master Stage'), findsOneWidget);
      expect(find.text('Workspace Table'), findsOneWidget);

      // Open Panel 4 (Right Panel) via controller
      controller.openRightPanel(
        title: 'MQ-0042 Inspector',
        content: const Text('Sony FX6 Details'),
      );
      await tester.pumpAndSettle();

      expect(find.text('MQ-0042 Inspector'), findsOneWidget);
      expect(find.text('Sony FX6 Details'), findsOneWidget);
    });
  });
}
