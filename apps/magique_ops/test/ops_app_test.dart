import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_core/magique_core.dart';
import 'package:magique_ops/main.dart';
import 'package:magique_ops/ops_login_screen.dart';
import 'package:magique_ops/ops_shell.dart';
import 'package:magique_ops_ui/magique_ops_ui.dart';

void main() {
  group('Magique Field & Asset Ops Companion App Tests', () {
    testWidgets('Default launch language is Swahili with standard MagiqueL10n locale', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(initialLoggedIn: false);
      expect(state.isSwahili, isTrue);
      expect(state.currentLocale, const Locale('sw'));

      await tester.pumpWidget(MagiqueOpsApp(initialState: state));
      await tester.pumpAndSettle();

      final ctx = tester.element(find.byType(OpsLoginScreen));
      expect(MagiqueL10n.of(ctx)?.localeName, 'sw');
      expect(find.text('Namba ya Siri (PIN)'), findsOneWidget);
    });

    testWidgets('Unauthenticated launch lands on PIN-first OpsLoginScreen', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(initialLoggedIn: false);
      state.setLanguage(AppLanguage.english);
      await tester.pumpWidget(MagiqueOpsApp(initialState: state));
      await tester.pumpAndSettle();

      expect(find.byType(OpsLoginScreen), findsOneWidget);
      expect(find.byType(OpsShell), findsNothing);
      expect(find.text('MAGIQUE FIELD OPS'), findsOneWidget);
      expect(find.text('4-Digit PIN'), findsOneWidget);
      expect(find.text('Use Password'), findsOneWidget);
      // Email/password fields are collapsed by default
      expect(find.byType(TextField), findsNothing);

      // Tapping Use Password reveals email/password inputs
      await tester.tap(find.text('Use Password'));
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    });

    testWidgets('Role allowlist blocks WaiterFloorStaff from OpsShell', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(initialLoggedIn: true);
      state.setLanguage(AppLanguage.english);
      state.switchRole(UserRole.waiterFloorStaff);

      await tester.pumpWidget(MagiqueOpsApp(initialState: state));
      await tester.pumpAndSettle();

      expect(find.byType(OpsShell), findsNothing);
      expect(find.text('Access Restricted'), findsOneWidget);
    });

    testWidgets('EmployeeRequester sees Scan, Gear, Outbox without Dispatch on Mobile', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(initialLoggedIn: true);
      state.setLanguage(AppLanguage.english);
      state.switchRole(UserRole.employeeRequester);

      await tester.pumpWidget(MagiqueOpsApp(initialState: state));
      await tester.pumpAndSettle();

      expect(find.byType(OpsShell), findsOneWidget);
      expect(find.text('Scan'), findsOneWidget);
      expect(find.text('Assets'), findsOneWidget);
      expect(find.text('Outbox'), findsOneWidget);
      expect(find.text('Dispatch'), findsNothing);
      expect(find.byIcon(Icons.camera_alt_outlined), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('AssetStoreKeeper sees all 4 Ops tabs and switches to Dispatch & Outbox on Tablet', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1024, 768));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(initialLoggedIn: true);
      state.setLanguage(AppLanguage.english);
      state.switchRole(UserRole.assetStoreKeeper);

      await tester.pumpWidget(MagiqueOpsApp(initialState: state));
      await tester.pumpAndSettle();

      expect(find.byType(OpsShell), findsOneWidget);
      expect(find.text('Dispatch'), findsOneWidget);

      await tester.tap(find.text('Dispatch'));
      await tester.pumpAndSettle();
      expect(find.byType(ConcertDispatchTab), findsOneWidget);

      await tester.tap(find.text('Outbox'));
      await tester.pumpAndSettle();
      expect(find.text('All synced'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('OpsShell displays offline banner, AssetDetailDrawer timeline, and zero camera UI in OpticalScannerModal', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(initialLoggedIn: true);
      state.setLanguage(AppLanguage.english);
      state.switchRole(UserRole.assetStoreKeeper);
      state.assets.add(
        const AssetItem(
          id: 'ops-test-1',
          code: 'AST-001',
          shortTag: 'MQ-0042',
          name: 'Sony FX6 Camera',
          serialNumber: 'SN-100',
          category: 'Media',
          status: 'Available',
          valueTzs: 1000000,
        ),
      );

      await tester.pumpWidget(MagiqueOpsApp(initialState: state));
      await tester.pumpAndSettle();

      expect(find.text('Offline Mode'), findsOneWidget);
      expect(find.byIcon(Icons.camera_alt_outlined), findsNothing);

      // Open tag scanner modal and verify zero simulated camera UI
      await tester.tap(find.widgetWithText(ElevatedButton, 'Scan Tag'));
      await tester.pumpAndSettle();

      expect(find.text('FRONT LENS'), findsNothing);
      expect(find.text('OPTICAL SENSOR'), findsNothing);
      expect(find.textContaining('ALIGN EQUIPMENT QR CODE'), findsNothing);
      expect(find.byIcon(Icons.videocam_rounded), findsNothing);
      expect(find.byIcon(Icons.flip_camera_ios_rounded), findsNothing);
      expect(find.byIcon(Icons.flash_on_rounded), findsNothing);
      expect(find.text('USB / BT SCANNER READY'), findsOneWidget);

      // Quick-pick chip works
      await tester.tap(find.text('MQ-0042').last);
      await tester.pumpAndSettle();
      expect(find.text('Sony FX6 Camera'), findsWidgets);

      // Close scanner modal
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      // Open AssetDetailDrawer and verify Timeline
      await tester.tap(find.byIcon(Icons.history_rounded).first);
      await tester.pumpAndSettle();
      expect(find.textContaining('MQ-0042'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });
}
