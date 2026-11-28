import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_business_os/core/models/app_models.dart';
import 'package:magique_business_os/core/services/hardware_scanner_service.dart';
import 'package:magique_business_os/core/services/network_printer_service.dart';
import 'package:magique_business_os/core/state/app_state.dart';
import 'package:magique_business_os/features/settings/settings_models.dart';
import 'package:magique_business_os/features/settings/settings_screen.dart';
import 'package:magique_business_os/shared/widgets/step_up_pin_dialog.dart';

void main() {
  tearDown(() {
    NetworkPrinterService.testDiscoveryOverride = null;
  });

  group('Enterprise Settings Screen RBAC & Hardware Tests', () {
    testWidgets('WaiterFloorStaff sees only safe sections and read-only Organization', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(initialLoggedIn: true);
      state.switchRole(UserRole.waiterFloorStaff);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: SettingsScreen(state: state)),
        ),
      );
      await tester.pumpAndSettle();

      // Allowed sections
      expect(find.text('My Preferences'), findsOneWidget);
      expect(find.text('Organization'), findsOneWidget);
      expect(find.text('Offline & Sync'), findsOneWidget);

      // Privileged sections MUST be hidden
      expect(find.text('Hardware & Devices'), findsNothing);
      expect(find.text('Policies & Security'), findsNothing);
      expect(find.text('Finance & Tax'), findsNothing);
      expect(find.text('Notifications'), findsNothing);

      // Offline & Sync must NOT expose technical server/DB internals
      await tester.tap(find.text('Offline & Sync'));
      await tester.pumpAndSettle();
      expect(find.text('Offline Sync Queue'), findsOneWidget);
      expect(find.text('Backend API Endpoint'), findsNothing);
      expect(find.text('PostgreSQL Database'), findsNothing);

      // Organization tab must be read-only (no Save Profile or Add Company button)
      await tester.tap(find.text('Organization'));
      await tester.pumpAndSettle();
      expect(find.text('Save Profile'), findsNothing);
      expect(find.text('Add Company'), findsNothing);
    });

    testWidgets('AccountantBilling sees Finance & Hardware binding, but NOT Security Policies or Registry Add', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(initialLoggedIn: true);
      state.switchRole(UserRole.accountantBilling);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: SettingsScreen(state: state)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Finance & Tax'), findsOneWidget);
      expect(find.text('Hardware & Devices'), findsOneWidget);
      expect(find.text('Policies & Security'), findsNothing);
      expect(find.text('Notifications'), findsNothing);

      // Hardware section allows local workstation binding, NOT Add Device to registry
      await tester.tap(find.text('Hardware & Devices'));
      await tester.pumpAndSettle();
      expect(find.text('This Workstation'), findsOneWidget);
      expect(find.text('Add Device'), findsNothing);
    });

    testWidgets('ManagingDirector sees all 7 sections and Policies Save triggers Step-Up PIN Dialog', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(initialLoggedIn: true);
      state.switchRole(UserRole.managingDirector);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: SettingsScreen(state: state)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('My Preferences'), findsOneWidget);
      expect(find.text('Organization'), findsOneWidget);
      expect(find.text('Hardware & Devices'), findsOneWidget);
      expect(find.text('Policies & Security'), findsOneWidget);
      expect(find.text('Finance & Tax'), findsOneWidget);
      expect(find.text('Notifications'), findsOneWidget);
      expect(find.text('Offline & Sync'), findsOneWidget);

      await tester.tap(find.text('Policies & Security'));
      await tester.pumpAndSettle();

      final saveBtn = find.text('Save Security Policies');
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      // Auto-sign Step-Up PIN modal must open
      expect(find.byType(MagiqueStepUpPinDialog<PolicySettingsData>), findsOneWidget);
      expect(find.text('Confirm Security Policy Update'), findsOneWidget);
    });

    testWidgets('Hardware Live Barcode Scan Test Pad captures simulated gun bursts immediately', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(initialLoggedIn: true);
      state.switchRole(UserRole.assetStoreKeeper);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: SettingsScreen(state: state)),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Hardware & Devices'));
      await tester.pumpAndSettle();

      HardwareScannerService.instance.simulateScan('MQ-0042', latencyMs: 14);
      await tester.pumpAndSettle();

      expect(find.text('Captured: MQ-0042'), findsOneWidget);
    });

    testWidgets('Hardware dropdowns strictly list only devices detected on the computer filtered by kind', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      NetworkPrinterService.testDiscoveryOverride = () async => const [
            LocalPrinterInfo(
              name: 'Epson TM-T20III Receipt',
              connectionTarget: 'printer:Epson TM-T20III Receipt',
              connectionType: 'WindowsSpooler',
              deviceKind: 'ReceiptPrinter',
              portName: 'USB001',
            ),
            LocalPrinterInfo(
              name: 'MHT-P18L Label Printer',
              connectionTarget: 'printer:MHT-P18L Label Printer',
              connectionType: 'WindowsSpooler',
              deviceKind: 'LabelPrinter',
              portName: 'USB002',
            ),
            LocalPrinterInfo(
              name: 'Honeywell Voyager 2D Scanner',
              connectionTarget: 'hid:USB\\VID_0C2E',
              connectionType: 'UsbHid',
              deviceKind: 'BarcodeScanner',
              portName: 'USB HID',
            ),
          ];

      final state = AppState(initialLoggedIn: true);
      state.switchRole(UserRole.assetStoreKeeper);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: SettingsScreen(state: state)),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Hardware & Devices'));
      await tester.pumpAndSettle();

      // Open the Register Computer Device modal and verify strict dropdown filtering by device type
      final addBtn = find.text('Add Device');
      await tester.ensureVisible(addBtn);
      await tester.tap(addBtn);
      await tester.pumpAndSettle();

      expect(find.text('Register Computer Device'), findsOneWidget);
      expect(find.text('Device Available on This Computer'), findsOneWidget);
      // ReceiptPrinter is default -> shows Epson TM-T20III Receipt, NOT Honeywell scanner
      expect(find.textContaining('Epson TM-T20III Receipt'), findsWidgets);
      expect(find.textContaining('Honeywell Voyager 2D Scanner'), findsNothing);

      // Switch Device Type to Barcode Scanner -> dropdown updates strictly to detected scanner
      await tester.tap(find.text('Receipt Printer').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Barcode Scanner').last);
      await tester.pumpAndSettle();

      expect(find.textContaining('Honeywell Voyager 2D Scanner'), findsWidgets);
    });
  });
}
