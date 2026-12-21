import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:magique_core/core/models/app_models.dart' hide InvoiceLineItem;
import 'package:magique_core/core/models/invoice_models.dart';
import 'package:magique_hardware/services/esc_pos_receipt_service.dart';
import 'package:magique_hardware/services/hardware_scanner_service.dart';
import 'package:magique_hardware/services/network_printer_native.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ops_ui/magique_ops_ui.dart';
import 'package:magique_portal/features/auth/login_screen.dart';
import 'package:magique_portal/features/auth/pending_activation_screen.dart';
import 'package:magique_ui/shared/widgets/step_up_pin_dialog.dart';
import 'package:magique_ui/shared/widgets/top_header_bar.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  group('Frontend Security Hardening & Production Readiness Tests', () {
    test('AppState defaults to unauthenticated and disables demo mode by default', () {
      final state = AppState();
      expect(state.isLoggedIn, isFalse);
      expect(AppState.enableDemoMode, isFalse);
    });

    test('Printer name and COM port validators block PowerShell command injection payloads', () {
      // Valid printer targets
      expect(isValidPrinterName('MHT-P18L Label Printer'), isTrue);
      expect(isValidPrinterName('KD582 (58mm Thermal)'), isTrue);
      expect(isValidPrinterName(r'\\PRINT-SRV\Epson_TM_T20'), isTrue);

      // Command injection attempts must be rejected
      expect(isValidPrinterName('MHT"; calc.exe; #'), isFalse);
      expect(isValidPrinterName('Printer \$(whoami)'), isFalse);
      expect(isValidPrinterName('Printer`nStart-Process notepad'), isFalse);
      expect(isValidPrinterName('Printer | Out-File C:\\pwn.txt'), isFalse);
      expect(isValidPrinterName(''), isFalse);

      // Valid COM ports
      expect(isValidComPort('COM1'), isTrue);
      expect(isValidComPort('COM4'), isTrue);
      expect(isValidComPort('com256'), isTrue);

      // Invalid / injected COM ports
      expect(isValidComPort('COM0'), isFalse);
      expect(isValidComPort('COM4; whoami'), isFalse);
      expect(isValidComPort('COM1000'), isFalse);
      expect(isValidComPort('LPT1'), isFalse);
    });

    test('EscPosReceiptService prints dynamic BusinessUnit name, TIN, and VRN when provided', () {
      const unit = BusinessUnit(
        id: 'bu-lounge',
        code: 'MQ-LOUNGE',
        name: 'Magique Lounge & Bar',
        businessType: 'Hospitality',
        officeLocation: 'Masaki',
        tinNumber: '155-888-999',
        vrnNumber: '40099887',
      );

      final invoice = Invoice(
        id: 'inv-bu-01',
        invoiceNumber: 'INV-LOUNGE-001',
        businessUnitId: unit.id,
        businessUnitName: unit.name,
        currencyCode: 'TZS',
        exchangeRate: 1.0,
        documentType: DocumentType.taxInvoice,
        status: InvoiceStatus.sent,
        issueDate: DateTime(2026, 11, 20, 21, 15),
        dueDate: DateTime(2026, 11, 20),
        items: const [
          InvoiceLineItem(
            id: 'line-1',
            description: 'Hennessy VSOP Bottle Service',
            quantity: 1,
            unitPrice: 350000,
            applyVat: true,
          ),
        ],
      );

      final bytes = EscPosReceiptService.buildInvoiceReceiptBytes(
        invoice,
        businessUnit: unit,
      );
      final text = String.fromCharCodes(bytes.where((b) => b >= 32 && b <= 126));

      expect(text.contains('MAGIQUE LOUNGE & BAR'), isTrue);
      expect(text.contains('TIN: 155-888-999 | VRN: 40099887'), isTrue);
      expect(text.contains('Masaki, Dar es Salaam, Tanzania'), isTrue);
      expect(text.contains('100-200-300'), isFalse);
    });

    testWidgets('TopHeaderBar account menu hides demo role switcher in production mode', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(initialLoggedIn: true);
      state.setLanguage(AppLanguage.english);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TopHeaderBar(state: state),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Open Account & Security menu via the user initials CircleAvatar
      await tester.tap(find.byType(CircleAvatar));
      await tester.pumpAndSettle();

      // Change Security PIN and Sign Out must be present
      expect(find.text('Change Security PIN'), findsOneWidget);
      expect(find.textContaining('Sign Out'), findsWidgets);

      // Demo role switching header must NOT appear when enableDemoMode == false
      expect(find.text('SWITCH DEMO ROLE'), findsNothing);
    });

    testWidgets('OpticalScannerModal hides demo chips in production and receives live hardware scans', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(initialLoggedIn: true);
      state.setLanguage(AppLanguage.english);
      const targetAsset = AssetItem(
        id: '1',
        code: 'AST-001',
        shortTag: 'MQ-0042',
        name: 'Sony Alpha A7 IV Camera',
        serialNumber: 'SN-100200',
        category: 'Camera Gear',
        status: 'Available',
        valueTzs: 9800000,
      );
      state.assets.add(targetAsset);
      AssetItem? selected;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OpticalScannerModal(
              state: state,
              onAssetSelected: (a) => selected = a,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Demo chips should be hidden when enableDemoMode == false
      expect(find.byType(ActionChip), findsNothing);

      // Simulate a USB/Bluetooth hardware barcode gun scan
      HardwareScannerService.instance.simulateScan(targetAsset.displayTag);
      await tester.pumpAndSettle();

      // Matched asset should render and be selectable
      expect(find.text(targetAsset.name), findsOneWidget);
      await tester.tap(find.byIcon(Icons.done_all));
      await tester.pumpAndSettle();
      expect(selected?.id, equals(targetAsset.id));
    });

    testWidgets('LoginScreen uses Code and 4-digit PIN only with no email or Google SSO', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState();
      state.setLanguage(AppLanguage.english);
      await tester.pumpWidget(
        MaterialApp(
          home: LoginScreen(state: state),
        ),
      );
      await tester.pumpAndSettle();

      // Strictly Employee Code + 4-Digit PIN (no email, no password, no Google SSO)
      expect(find.text('Employee Code'), findsOneWidget);
      expect(find.text('4-Digit PIN'), findsWidgets);
      expect(find.text('Sign In to Portal'), findsOneWidget);
      expect(find.text('Continue with Google'), findsNothing);
      expect(find.text('Email'), findsNothing);

      // Open Touch PIN Workstation keypad dialog
      await tester.tap(find.text('Open Touch PIN Keypad'));
      await tester.pumpAndSettle();

      expect(find.text('PIN Sign-In'), findsOneWidget);
      expect(find.text('Staff ID:'), findsOneWidget);

      // Numeric keypad 0-9, Clear, Backspace
      expect(find.text('1'), findsOneWidget);
      expect(find.text('5'), findsOneWidget);
      expect(find.text('9'), findsOneWidget);
      expect(find.text('C'), findsOneWidget);
    });

    test('AppNotification parses backend DTO payloads and deep-links to target module and tab', () async {
      final parsed = AppNotification.fromJson({
        'id': 'notif-1',
        'type': 'STAFF_REGISTERED',
        'severityName': 'Warning',
        'title': 'New staff registration: joseph',
        'message': 'REG-2026-013 is waiting in the Holding Queue.',
        'targetModuleName': 'UsersAccess',
        'targetTab': 'holding_queue',
        'entityId': 'user-123',
        'isRead': false,
        'createdAt': '2026-11-23T17:00:00Z',
      });

      expect(parsed.severity, equals(NotificationSeverity.warning));
      expect(parsed.targetModule, equals(AppModule.usersAccess));
      expect(parsed.targetTab, equals('holding_queue'));
      expect(parsed.isRead, isFalse);

      final state = AppState(initialLoggedIn: true);
      state.setLanguage(AppLanguage.english);
      await state.openNotification(parsed);
      expect(state.activeModule, equals(AppModule.usersAccess));
      expect(state.consumePendingNavigationTab(), equals('holding_queue'));
      expect(state.consumePendingNavigationTab(), isNull);
    });

    testWidgets('MagiqueStepUpPinDialog displays summary receipt, retries on wrong PIN, and auto-signs on 4th digit', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final submittedPins = <String>[];
      String? dialogResult;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  dialogResult = await MagiqueStepUpPinDialog.show<String>(
                    context: context,
                    title: 'Authorize Staff Activation',
                    subtitle: 'Digital Step-Up Signature Required',
                    summaryReceipt: const {
                      'Staff Member': 'joseph',
                      'Company': 'Magique Events & Production',
                      'Department': 'AV Production',
                      'Assigned Role': 'Technician',
                      'Official Code': 'Auto-Assigned (EMP-1001)',
                    },
                    authorizerLabel: 'Amara Mushi (Executive)',
                    onAuthorize: (pin) async {
                      submittedPins.add(pin);
                      if (pin != '1234') {
                        return const StepUpAuthOutcome<String>(
                          success: false,
                          error: 'Incorrect Admin PIN.',
                        );
                      }
                      return const StepUpAuthOutcome<String>(
                        success: true,
                        data: 'EMP-1001',
                      );
                    },
                  );
                },
                child: const Text('Open Step-Up'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Step-Up'));
      await tester.pumpAndSettle();

      // Summary receipt and audit footer are visible
      expect(find.text('AUTHORIZATION SUMMARY'), findsOneWidget);
      expect(find.text('joseph'), findsOneWidget);
      expect(find.text('AV Production'), findsOneWidget);
      expect(find.text('Auto-Assigned (EMP-1001)'), findsOneWidget);
      expect(find.textContaining('Amara Mushi (Executive)'), findsOneWidget);

      // Entering 3 digits does NOT submit yet
      await tester.enterText(find.byType(TextField), '999');
      await tester.pumpAndSettle();
      expect(submittedPins, isEmpty);

      // Entering 4th wrong digit auto-submits, displays error, and clears input
      await tester.enterText(find.byType(TextField), '9999');
      await tester.pumpAndSettle();
      expect(submittedPins, equals(['9999']));
      expect(find.text('Incorrect Admin PIN.'), findsOneWidget);
      expect(find.text('Authorize Staff Activation'), findsOneWidget);

      // Entering correct 4-digit PIN auto-submits and resolves dialog with returned code
      await tester.enterText(find.byType(TextField), '1234');
      await tester.pumpAndSettle();
      expect(submittedPins, equals(['9999', '1234']));
      expect(dialogResult, equals('EMP-1001'));
      expect(find.text('Authorize Staff Activation'), findsNothing);
    });

    testWidgets('PendingActivationScreen renders concise bilingual labels in English and Swahili', (tester) async {
      final state = AppState();
      state.setLanguage(AppLanguage.english);
      state.loginWithUserData({
        'fullName': 'Amina Hassan',
        'email': 'amina@magique.co.tz',
        'department': 'Bar',
        'status': 'PendingActivation',
        'authorizedModules': ['systemHub'],
      });

      await tester.pumpWidget(MaterialApp(home: PendingActivationScreen(state: state)));
      await tester.pumpAndSettle();

      expect(find.text('Pending Account'), findsOneWidget);
      expect(find.text('Waiting Approval'), findsNWidgets(2));
      expect(find.text('Sign Out'), findsOneWidget);
      expect(find.text('Refresh'), findsOneWidget);

      state.setLanguage(AppLanguage.swahili);
      await tester.pumpWidget(MaterialApp(home: PendingActivationScreen(state: state)));
      await tester.pumpAndSettle();

      expect(find.text('Akaunti Inasubiri'), findsOneWidget);
      expect(find.text('Inasubiri Idhini'), findsNWidgets(2));
      expect(find.text('Toka'), findsOneWidget);
      expect(find.text('Sasisha'), findsOneWidget);
    });
  });
}
