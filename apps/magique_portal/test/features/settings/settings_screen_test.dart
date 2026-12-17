import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/models/settings_models.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_hardware/services/hardware_scanner_service.dart';
import 'package:magique_hardware/services/network_printer_service.dart';
import 'package:magique_portal/features/settings/settings_screen.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';
import 'package:magique_ui/shared/widgets/step_up_pin_dialog.dart';

void main() {
  tearDown(() {
    NetworkPrinterService.testDiscoveryOverride = null;
  });

  group('SettingsScreen & SettingsHardwareTab Simplification Tests', () {
    testWidgets('WaiterFloorStaff sees only safe sections and read-only Company', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(initialLoggedIn: true);
      state.setLanguage(AppLanguage.english);
      state.switchRole(UserRole.waiterFloorStaff);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: SettingsScreen(state: state)),
        ),
      );
      await tester.pumpAndSettle();

      // Allowed concise sections
      expect(find.text('Account'), findsOneWidget);
      expect(find.text('Company'), findsOneWidget);
      expect(find.text('Sync'), findsOneWidget);

      // Privileged sections MUST be hidden
      expect(find.text('Hardware'), findsNothing);
      expect(find.text('Security'), findsNothing);
      expect(find.text('Finance'), findsNothing);
      expect(find.text('Alerts'), findsNothing);

      // Sync must NOT expose technical server/DB internals
      await tester.tap(find.text('Sync'));
      await tester.pumpAndSettle();
      expect(find.text('Offline Sync'), findsOneWidget);
      expect(find.text('Technical Setup'), findsNothing);
      expect(find.text('PostgreSQL Database'), findsNothing);

      // Company tab must be read-only
      await tester.tap(find.text('Company'));
      await tester.pumpAndSettle();
      expect(find.text('Save'), findsNothing);
      expect(find.text('Add Company'), findsNothing);
    });

    testWidgets('AccountantBilling sees Finance & Hardware, with technical fields collapsed', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(initialLoggedIn: true);
      state.setLanguage(AppLanguage.english);
      state.switchRole(UserRole.accountantBilling);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: SettingsScreen(state: state)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Finance'), findsOneWidget);
      expect(find.text('Hardware'), findsOneWidget);
      expect(find.text('Security'), findsNothing);
      expect(find.text('Alerts'), findsNothing);

      // Finance keeps payment basics visible and collapses VAT / TRA EFD / SWIFT behind Technical Setup
      await tester.tap(find.text('Finance'));
      await tester.pumpAndSettle();
      expect(find.text('Payment Info'), findsOneWidget);
      expect(find.text('Technical Setup'), findsOneWidget);
      expect(find.text('TRA EFD'), findsNothing);
      expect(find.text('SWIFT/BIC'), findsNothing);

      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();
      expect(find.text('TRA EFD'), findsOneWidget);
      expect(find.text('SWIFT/BIC'), findsOneWidget);

      // Hardware section allows local workstation binding, NOT Add Device
      await tester.tap(find.text('Hardware'));
      await tester.pumpAndSettle();
      expect(find.text('This Workstation'), findsOneWidget);
      expect(find.text('Add Device'), findsNothing);
    });

    testWidgets('ManagingDirector sees all 7 sections and Security Save triggers Step-Up PIN Dialog', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(initialLoggedIn: true);
      state.setLanguage(AppLanguage.english);
      state.switchRole(UserRole.managingDirector);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: SettingsScreen(state: state)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Account'), findsOneWidget);
      expect(find.text('Company'), findsOneWidget);
      expect(find.text('Hardware'), findsOneWidget);
      expect(find.text('Security'), findsOneWidget);
      expect(find.text('Finance'), findsOneWidget);
      expect(find.text('Alerts'), findsOneWidget);
      expect(find.text('Sync'), findsOneWidget);

      // Alerts collapses SMTP Host & Webhook URL under Technical Setup
      await tester.tap(find.text('Alerts'));
      await tester.pumpAndSettle();
      expect(find.text('SMTP Host'), findsNothing);
      expect(find.text('Webhook URL'), findsNothing);
      await tester.tap(find.text('Technical Setup'));
      await tester.pumpAndSettle();
      expect(find.text('SMTP Host'), findsOneWidget);
      expect(find.text('Webhook URL'), findsOneWidget);

      await tester.tap(find.text('Security'));
      await tester.pumpAndSettle();

      final saveBtn = find.text('Save Rules');
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(find.byType(MagiqueStepUpPinDialog<PolicySettingsData>), findsOneWidget);
      expect(find.text('Save Rules'), findsWidgets);
    });

    testWidgets('Hardware shows traffic-light statuses, 1-tap actions, collapsed Technical Setup, and captures scans', (tester) async {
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
          ];

      final state = AppState(initialLoggedIn: true);
      state.setLanguage(AppLanguage.english);
      state.switchRole(UserRole.assetStoreKeeper);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: SettingsScreen(state: state)),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Hardware'));
      await tester.pumpAndSettle();

      // Traffic-light status badges visible (Standby for detected printer & active scanner; Offline when scanner is toggled off)
      expect(find.byType(MagiqueStatusBadge), findsNWidgets(3));
      expect(find.text('Standby'), findsNWidgets(3));

      final scannerSwitch = find.byType(Switch).first;
      await tester.ensureVisible(scannerSwitch);
      await tester.tap(scannerSwitch);
      await tester.pumpAndSettle();
      expect(find.text('Offline'), findsOneWidget);

      await tester.tap(scannerSwitch);
      await tester.pumpAndSettle();
      expect(find.text('Offline'), findsNothing);

      // 1-tap Connect / Print buttons visible
      expect(find.text('Connect'), findsOneWidget);
      expect(find.text('Print'), findsNWidgets(2));

      // Technical Setup collapsed by default
      expect(find.text('Label Protocol'), findsNothing);
      expect(find.text('Auto-cut'), findsNothing);

      await tester.tap(find.text('Technical Setup'));
      await tester.pumpAndSettle();
      expect(find.text('Label Protocol'), findsOneWidget);
      expect(find.text('Auto-cut'), findsOneWidget);

      HardwareScannerService.instance.simulateScan('MQ-0042', latencyMs: 14);
      await tester.pumpAndSettle();

      expect(find.text('Captured: MQ-0042'), findsOneWidget);
    });

    testWidgets('Hardware dropdowns strictly list only detected devices filtered by kind', (tester) async {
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
      state.setLanguage(AppLanguage.english);
      state.switchRole(UserRole.assetStoreKeeper);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: SettingsScreen(state: state)),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Hardware'));
      await tester.pumpAndSettle();

      final addBtn = find.text('Add Device');
      await tester.ensureVisible(addBtn);
      await tester.tap(addBtn);
      await tester.pumpAndSettle();

      expect(find.text('Detected Device'), findsOneWidget);
      expect(find.textContaining('Epson TM-T20III Receipt'), findsWidgets);
      expect(find.textContaining('Honeywell Voyager 2D Scanner'), findsNothing);

      // Switch Device Type to Barcode Scanner
      await tester.tap(find.text('Receipt Printer').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Barcode Scanner').last);
      await tester.pumpAndSettle();

      expect(find.textContaining('Honeywell Voyager 2D Scanner'), findsWidgets);
    });

    testWidgets('Swahili bilingual labels render across SettingsScreen and SettingsHardwareTab', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(initialLoggedIn: true);
      state.switchRole(UserRole.managingDirector);
      state.setLanguage(AppLanguage.swahili);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: SettingsScreen(state: state)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Mipangilio'), findsOneWidget);
      expect(find.text('Akaunti'), findsOneWidget);
      expect(find.text('Kampuni'), findsOneWidget);
      expect(find.text('Vifaa'), findsOneWidget);
      expect(find.text('Usalama'), findsOneWidget);
      expect(find.text('Fedha'), findsOneWidget);
      expect(find.text('Arifa'), findsOneWidget);
      expect(find.text('Usawazishaji'), findsOneWidget);

      await tester.tap(find.text('Vifaa'));
      await tester.pumpAndSettle();
      expect(find.text('Kituo Hiki'), findsOneWidget);
      expect(find.text('Mipangilio ya Kiufundi'), findsOneWidget);
    });
  });
}
