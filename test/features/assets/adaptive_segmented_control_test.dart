import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_business_os/core/models/app_models.dart';
import 'package:magique_business_os/core/state/app_state.dart';
import 'package:magique_business_os/features/assets/asset_management_screen.dart';
import 'package:magique_business_os/features/assets/presentation/components/mobile_request_bottom_sheet.dart';
import 'package:magique_business_os/shared/design_system/magique_ui_components.dart';

void main() {
  group('Adaptive Segmented Control & Mobile Item Request Tests', () {
    late AppState state;

    setUp(() {
      state = AppState();
      state.assets.add(
        const AssetItem(
          id: '1',
          code: 'AST-001',
          shortTag: 'MQ-0042',
          name: 'Sony Alpha A7 IV Camera',
          serialNumber: 'SN-100200',
          category: 'Camera Gear',
          status: 'Available',
          valueTzs: 9800000,
        ),
      );
    });

    testWidgets('MagiqueSegmentedControl renders items and triggers onSelected', (tester) async {
      int selectedIdx = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                return MagiqueSegmentedControl(
                  selectedIndex: selectedIdx,
                  onSelected: (idx) => setState(() => selectedIdx = idx),
                  items: const [
                    MagiqueSegmentedItem(label: 'All Items', count: 48),
                    MagiqueSegmentedItem(label: 'In Custody', count: 12),
                    MagiqueSegmentedItem(label: 'Maintenance', count: 3),
                  ],
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('All Items'), findsOneWidget);
      expect(find.text('48'), findsOneWidget);
      expect(find.text('In Custody'), findsOneWidget);
      expect(find.text('12'), findsOneWidget);

      // Tap In Custody
      await tester.tap(find.text('In Custody'));
      await tester.pumpAndSettle();

      expect(selectedIdx, 1);
    });

    testWidgets('AssetManagementScreen renders streamlined master workspace with action buttons', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AssetManagementScreen(state: state),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Action toolbar: Primary action and Workflows popover are present
      expect(find.text('New Item'), findsOneWidget);
      expect(find.text('Workflows'), findsOneWidget);

      // Opening Workflows shows Transfer, Receive, and Sticker Studio
      await tester.tap(find.text('Workflows'));
      await tester.pumpAndSettle();
      expect(find.text('Transfer / Dispatch'), findsOneWidget);
      expect(find.text('Receive Return'), findsOneWidget);
    });

    testWidgets('MobileRequestBottomSheet allows staff to submit item request', (tester) async {
      await tester.binding.setSurfaceSize(const Size(400, 850));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final initialRequestsCount = state.assetRequests.length;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => MobileRequestBottomSheet.show(context, state),
                child: const Text('Open Request'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Tap to open bottom sheet
      await tester.tap(find.text('Open Request'));
      await tester.pumpAndSettle();

      expect(find.text('Request Equipment'), findsOneWidget);
      expect(find.text('Submit Item Request'), findsOneWidget);

      await tester.tap(find.text('Submit Item Request'));
      await tester.pumpAndSettle();

      // Request created in state
      expect(state.assetRequests.length, initialRequestsCount + 1);
    });
  });
}
