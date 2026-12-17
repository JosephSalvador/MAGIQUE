import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_core/core/localization/app_strings.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ops_ui/magique_ops_ui.dart';

void main() {
  group('AssetDetailDrawer Role-Based Access Control (RBAC) Tests', () {
    const testAsset = AssetItem(
      id: 'test-fx3-1',
      name: 'Sony FX3 Full-Frame Cinema Camera',
      code: 'MAG-CAM-001',
      shortTag: 'MQ-CAM-01',
      serialNumber: 'SN-FX3-88912',
      category: 'Video / Cinema',
      assetClass: AssetClass.mediaAndProduction,
      status: 'Available',
      valueTzs: 11500000.0,
      availableQuantity: 1,
      totalQuantity: 1,
      officeLocation: 'Masaki HQ, Dar es Salaam',
      storageLocationNote: 'Shelf A1 · Flightcase',
      classAttributes: {
        'kit': [
          'Camera Body (Sony FX3 / Cinema)',
          '24-70mm GM II Lens',
          'NP-FZ100 Batteries (x2)',
        ],
      },
    );

    testWidgets('Employee Requester role hides financial valuation and displays request action', (tester) async {
      final state = AppState(initialLoggedIn: true);
      state.switchRole(UserRole.employeeRequester);
      final s = AppStrings.of(AppLanguage.english);

      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      bool requestTriggered = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () {
                  AssetDetailDrawer.show(
                    context,
                    asset: testAsset,
                    state: state,
                    language: AppLanguage.english,
                    onPrintLabel: () {},
                    onQuickDispatch: () {},
                    onRequest: () {
                      requestTriggered = true;
                    },
                  );
                },
                child: const Text('Open Drawer'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Open Drawer
      await tester.tap(find.text('Open Drawer'));
      await tester.pumpAndSettle();

      // Verify Requester Persona banner is shown
      expect(find.textContaining('Staff Requester View'), findsOneWidget);

      // Verify Financial Valuation metrics are HIDDEN from unprivileged staff
      expect(find.text('PURCHASE VALUE'), findsNothing);
      expect(find.text('BOOK VALUE'), findsNothing);
      expect(find.textContaining('Financial valuation & purchase costs are restricted'), findsOneWidget);

      // Verify Kit Checklist is visible
      expect(find.textContaining('Camera Body (Sony FX3 / Cinema)'), findsOneWidget);

      // Verify Request Equipment button is available
      expect(find.text('Request Equipment'), findsOneWidget);

      // Dispatch button should NOT be accessible to Requester
      expect(find.text(s.tooltipQuickDispatch), findsNothing);

      // Tap Request
      await tester.tap(find.text('Request Equipment'));
      await tester.pumpAndSettle();
      expect(requestTriggered, isTrue);
    });

    testWidgets('Managing Director role displays purchase costs, book value, and dispatch actions', (tester) async {
      final state = AppState(initialLoggedIn: true);
      state.switchRole(UserRole.managingDirector);
      final s = AppStrings.of(AppLanguage.english);

      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      bool dispatchTriggered = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () {
                  AssetDetailDrawer.show(
                    context,
                    asset: testAsset,
                    state: state,
                    language: AppLanguage.english,
                    onPrintLabel: () {},
                    onQuickDispatch: () {
                      dispatchTriggered = true;
                    },
                    onRequest: () {},
                  );
                },
                child: const Text('Open Drawer'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Open Drawer
      await tester.tap(find.text('Open Drawer'));
      await tester.pumpAndSettle();

      // Verify Executive Banner
      expect(find.textContaining('Group Holding Executive Authority'), findsOneWidget);

      // Verify Financial Valuation metrics are VISIBLE to MD
      expect(find.text('PURCHASE VALUE'), findsOneWidget);
      expect(find.text('BOOK VALUE'), findsOneWidget);
      expect(find.textContaining('TZS 11,500,000'), findsWidgets);

      // Verify Dispatch and Print buttons are present
      expect(find.text(s.tooltipQuickDispatch), findsOneWidget);
      expect(find.text(s.tooltipPrint), findsOneWidget);

      // Tap Dispatch
      await tester.tap(find.text(s.tooltipQuickDispatch));
      await tester.pumpAndSettle();
      expect(dispatchTriggered, isTrue);
    });

    testWidgets('Standalone equipment (Lens) automatically hides the kit accessories section', (tester) async {
      final state = AppState(initialLoggedIn: true);
      const testLens = AssetItem(
        id: 'test-lens-1',
        name: 'Sony FE 24-70mm f/2.8 GM II Lens',
        code: 'MAG-LNS-001',
        shortTag: 'MQ-LNS-01',
        serialNumber: 'SN-LNS-5512',
        category: 'Camera Gear',
        assetClass: AssetClass.mediaAndProduction,
        status: 'Available',
        valueTzs: 5400000.0,
        availableQuantity: 1,
        totalQuantity: 1,
        officeLocation: 'Masaki HQ, Dar es Salaam',
        storageLocationNote: 'Rack A-02 (Optics Cabinet)',
      );

      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () {
                  AssetDetailDrawer.show(
                    context,
                    asset: testLens,
                    state: state,
                    language: AppLanguage.english,
                    onPrintLabel: () {},
                  );
                },
                child: const Text('Open Lens'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open Lens'));
      await tester.pumpAndSettle();

      // Kit & Included Accessories section MUST be auto-hidden for standalone lens
      expect(find.textContaining('Kit & Included Accessories'), findsNothing);
      expect(find.text('Sony FE 24-70mm f/2.8 GM II Lens'), findsOneWidget);
    });
  });
}
