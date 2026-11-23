import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_business_os/core/state/app_state.dart';
import 'package:magique_business_os/features/assets/asset_management_screen.dart';
import 'package:magique_business_os/features/assets/presentation/components/mobile_request_bottom_sheet.dart';
import 'package:magique_business_os/shared/design_system/magique_ui_components.dart';

void main() {
  group('Adaptive Segmented Control & Mobile Item Request Tests', () {
    late AppState state;

    setUp(() {
      state = AppState();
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

    testWidgets('AssetManagementScreen renders interactive KPI strip instead of old tabs', (tester) async {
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

      // Interactive KPI strip is present
      expect(find.byType(MagiqueInteractiveKpiStrip), findsOneWidget);
      expect(find.text('All Registered Items'), findsOneWidget);

      // Action toolbar buttons are present
      expect(find.text('New Item'), findsOneWidget);
      expect(find.text('Transfer'), findsOneWidget);
      expect(find.text('Receive'), findsOneWidget);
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

      expect(find.text('Request Equipment for Work'), findsOneWidget);
      expect(find.byType(DropdownButtonFormField<String>), findsOneWidget);
      expect(find.text('Submit Item Request'), findsOneWidget);

      // Tap submit
      await tester.tap(find.text('Submit Item Request'));
      await tester.pumpAndSettle();

      // Request created in state
      expect(state.assetRequests.length, initialRequestsCount + 1);
    });
  });
}
