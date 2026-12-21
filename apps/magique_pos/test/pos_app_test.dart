import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_bar_ui/magique_bar_ui.dart';
import 'package:magique_core/magique_core.dart';
import 'package:magique_pos/main.dart';
import 'package:magique_pos/pos_login_screen.dart';
import 'package:magique_pos/pos_shell.dart';
import 'package:magique_pos/widgets/quick_staff_register_dialog.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('Magique Bar & POS Companion App Tests', () {
    testWidgets('Default launch language is Swahili with standard MagiqueL1n locale', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(initialLoggedIn: false);
      expect(state.isSwahili, isTrue);
      expect(state.currentLocale, const Locale('sw'));

      await tester.pumpWidget(MagiquePosApp(initialState: state));
      await tester.pumpAndSettle();

      final ctx = tester.element(find.byType(PosLoginScreen));
      expect(MagiqueL10n.of(ctx)?.localeName, 'sw');
      expect(find.text('Kuingia kwa Wafanyakazi'), findsOneWidget);
    });

    testWidgets('Unconfigured POS offers staff setup', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(initialLoggedIn: false);
      state.setLanguage(AppLanguage.english);
      await tester.pumpWidget(MagiquePosApp(initialState: state));
      await tester.pumpAndSettle();

      expect(find.byType(PosLoginScreen), findsOneWidget);
      expect(find.byType(PosShell), findsNothing);
      expect(find.text('Staff Login'), findsOneWidget);
      await tester.tap(find.text('Set Up Terminal'));
      await tester.pumpAndSettle();
      expect(find.text('Provision Terminal'), findsOneWidget);
    });

    testWidgets('Role allowlist blocks non-hospitality staff from entering PosShell', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(initialLoggedIn: true);
      state.setLanguage(AppLanguage.english);
      state.switchRole(UserRole.assetStoreKeeper);

      await tester.pumpWidget(MagiquePosApp(initialState: state));
      await tester.pumpAndSettle();

      expect(find.byType(PosShell), findsNothing);
      expect(find.text('POS Access Only'), findsOneWidget);
    });

    testWidgets('WaiterFloorStaff enters PosShell without Shift tab and renders cleanly on Mobile', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(initialLoggedIn: true);
      state.switchRole(UserRole.waiterFloorStaff);

      await tester.pumpWidget(MagiquePosApp(initialState: state));
      await tester.pumpAndSettle();

      expect(find.byType(PosShell), findsOneWidget);
      expect(find.byType(PosCountersTab), findsOneWidget);
      expect(find.text('Cashier'), findsNothing);
      expect(find.text('Queue'), findsNothing);
      expect(find.text('Shift'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('BarOperationsManager sees Orders, Stock and Shift without cashier or kitchen clutter', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1024, 768));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(initialLoggedIn: true);
      state.setLanguage(AppLanguage.english);
      state.switchRole(UserRole.barOperationsManager);

      await tester.pumpWidget(MagiquePosApp(initialState: state));
      await tester.pumpAndSettle();

      expect(find.byType(PosShell), findsOneWidget);
      expect(find.byIcon(Icons.point_of_sale_rounded), findsOneWidget);
      expect(find.text('Shift'), findsOneWidget);
      expect(find.text('Cashier'), findsNothing);
      expect(find.text('Queue'), findsNothing);
      expect(find.text('Stock'), findsOneWidget);

      // Managers can manage stock from POS; cashier and kitchen retain their own workspaces.
      state.setLanguage(AppLanguage.swahili);
      await tester.pumpAndSettle();
      expect(find.text('Oda'), findsOneWidget);
      expect(find.text('Zamu'), findsOneWidget);
      expect(find.text('Keshia'), findsNothing);
      expect(find.text('Jikoni'), findsNothing);
      expect(find.text('Stoo'), findsOneWidget);

      expect(tester.takeException(), isNull);
    });

    testWidgets('Night Bar Mode toggles to Day Mode and renders split-pane POS & wait pill without SLA jargon', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1024, 768));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(initialLoggedIn: true);
      state.setLanguage(AppLanguage.english);
      state.switchRole(UserRole.waiterFloorStaff);

      await tester.pumpWidget(MagiquePosApp(initialState: state));
      await tester.pumpAndSettle();

      expect(state.isPosDarkMode, isTrue);
      expect(find.byIcon(Icons.light_mode_rounded), findsNothing);
      await tester.tap(find.byTooltip('More Options'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Light Mode'));
      await tester.pumpAndSettle();
      expect(state.isPosDarkMode, isFalse);

      final snapshot = BarWorkspaceSnapshot(
        stations: const [],
        zones: const [],
        products: [
          BarCatalogItem(
            id: 'prod-1',
            businessUnitId: 'bu-1',
            code: 'BR-01',
            name: 'Serengeti Lite',
            category: 'Beer',
            stationName: 'Main Bar',
            unitType: 'Bottle',
            trackingMode: 'CrateAndUnit',
            priceTzs: 5000,
            mainStoreUnits: 24,
            counterSealedUnits: 12,
            minReorderPoint: 4,
          ),
        ],
        recipes: const [],
        grnReceipts: const [],
        restockTransfers: const [],
        activeOrders: const [],
        stationTickets: [
          BarStationTicketModel(
            id: 'tkt-1',
            ticketNumber: 'TKT-01',
            orderId: 'ord-1',
            orderNumber: 'ORD-01',
            tableOrTabLabel: 'VIP 1',
            waiterName: 'Asha',
            paymentMode: 'PayFirst',
            paymentStatus: 'Paid',
            stationId: 'st-1',
            stationName: 'Main Bar',
            status: 'Queued',
            items: const [],
            createdAt: DateTime.now().subtract(const Duration(minutes: 5)),
          ),
        ],
        breakages: const [],
        recentShifts: const [],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: PosCountersTab(
                snapshot: snapshot,
                isSwahili: false,
                canVoidItems: false,
                darkMode: true,
                onRefresh: () async {},
                onNotify: (_, {isError = false}) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Serengeti Lite'));
      await tester.pumpAndSettle();
      expect(find.text('1x'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: PosBdsQueueView(
                snapshot: snapshot,
                isSwahili: false,
                onRefresh: () async {},
                onNotify: (_, {isError = false}) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Order Queue'), findsOneWidget);
      expect(find.text('5m'), findsOneWidget);
      expect(find.textContaining('SLA'), findsNothing);
      expect(find.textContaining('BDS'), findsNothing);
    });

    testWidgets('Provisioned shared POS shows Split-Screen Staff Grid + Auto-Submit Numpad', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await LocalFirstStorageService.initialize();
      await tester.binding.setSurfaceSize(const Size(1024, 768));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(initialLoggedIn: false);
      state.setLanguage(AppLanguage.english);
      state.addQuickRegisteredEmployee({
        'id': 'u-vanessa',
        'employeeCode': 'BAR-011',
        'fullName': 'Vanessa',
        'roleName': 'WaiterFloorStaff',
        'department': 'Waiter',
      });
      state.addQuickRegisteredEmployee({
        'id': 'u-kelvin-assets',
        'employeeCode': 'AST-099',
        'fullName': 'Kelvin Assets',
        'roleName': 'AssetStoreKeeper',
        'department': 'Assets',
      });
      await state.provisionPosTerminal(terminalCode: 'POS-BAR-01', businessUnitId: 'venue-test');

      await tester.pumpWidget(MagiquePosApp(initialState: state));
      await tester.pumpAndSettle();

      expect(find.text('Vanessa'), findsOneWidget);
      expect(find.text('Kelvin Assets'), findsNothing);
      expect(find.text('Muhudumu'), findsNothing);
      expect(find.text('All'), findsOneWidget);
      expect(find.text('Waiters'), findsOneWidget);
      expect(find.text('Most Used'), findsOneWidget);
      expect(find.text('CLR'), findsOneWidget);
      expect(state.posIdleTimeoutSeconds, 30);
    });

    testWidgets('Role-Smart Landing routes FrontBarBartender directly to Queue with Bar/Jikoni filter', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1024, 768));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(initialLoggedIn: true);
      state.setLanguage(AppLanguage.english);
      state.switchRole(UserRole.frontBarBartender);

      await tester.pumpWidget(MagiquePosApp(initialState: state));
      await tester.pumpAndSettle();

      expect(find.byType(PosShell), findsOneWidget);
      expect(find.byType(PosBdsQueueView), findsOneWidget);
      expect(find.text('Bar / Drinks'), findsOneWidget);
      expect(find.text('Jikoni / Kitchen'), findsOneWidget);
      expect(find.byIcon(Icons.lock_person_rounded), findsOneWidget);
    });

    test('QuickStaffRegisterDialog PIN strength & non-blank timeout sanitizer', () {
      expect(QuickStaffRegisterDialog.validateStrongPin('0000', isSwahili: false), isNotNull);
      expect(QuickStaffRegisterDialog.validateStrongPin('1234', isSwahili: false), isNotNull);
      expect(QuickStaffRegisterDialog.validateStrongPin('4829', isSwahili: false), isNull);

      expect(LocalFirstStorageService.sanitizePosIdleTimeout(null), 30);
      expect(LocalFirstStorageService.sanitizePosIdleTimeout(999), 30);
      expect(LocalFirstStorageService.sanitizePosIdleTimeout(60), 60);
      expect(LocalFirstStorageService.sanitizePosIdleTimeout(30), 30);
      expect(LocalFirstStorageService.sanitizePosIdleTimeout(0), 0);
    });

    testWidgets('Light and Dark theme mode toggles cleanly using Magique Logo colors', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1024, 768));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(initialLoggedIn: true);
      state.setLanguage(AppLanguage.english);
      state.switchRole(UserRole.waiterFloorStaff);

      await tester.pumpWidget(MagiquePosApp(initialState: state));
      await tester.pumpAndSettle();

      expect(state.isPosDarkMode, isTrue);
      expect(find.byIcon(Icons.light_mode_rounded), findsNothing);
      await tester.tap(find.byTooltip('More Options'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Light Mode'));
      await tester.pumpAndSettle();
      expect(state.isPosDarkMode, isFalse);

      await tester.tap(find.byTooltip('More Options'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dark Mode'));
      await tester.pumpAndSettle();
      expect(state.isPosDarkMode, isTrue);
    });

    testWidgets('BarCashier lands on Cashier view and KitchenChef lands on Queue', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1024, 768));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final cashierState = AppState(initialLoggedIn: true);
      cashierState.switchRole(UserRole.barCashier);
      await tester.pumpWidget(MagiquePosApp(initialState: cashierState));
      await tester.pumpAndSettle();
      expect(find.byType(PosCashierView), findsOneWidget);

      final chefState = AppState(initialLoggedIn: true);
      chefState.switchRole(UserRole.kitchenChef);
      await tester.pumpWidget(MagiquePosApp(key: const ValueKey('chef'), initialState: chefState));
      await tester.pumpAndSettle();
      expect(find.byType(PosBdsQueueView), findsOneWidget);
    });

    testWidgets('Multi-role staff sees 1-tap Working today as picker after 4-digit PIN', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await LocalFirstStorageService.initialize();
      await tester.binding.setSurfaceSize(const Size(1024, 768));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(initialLoggedIn: false);
      state.setLanguage(AppLanguage.english);
      state.addQuickRegisteredEmployee({
        'id': 'u-juma-multi',
        'employeeCode': 'BAR-020',
        'fullName': 'Juma Multi',
        'roleName': 'FrontBarBartender',
        'secondaryRoles': ['BarCashier'],
        'department': 'Bar',
      });
      expect(state.employees.last.allRoles, ['FrontBarBartender', 'BarCashier']);
      await state.provisionPosTerminal(terminalCode: 'POS-BAR-01', businessUnitId: 'venue-test');

      await tester.pumpWidget(MagiquePosApp(key: const ValueKey('multi'), initialState: state));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Juma Multi'));
      await tester.pump();
      expect(find.text('Enter 4-digit PIN (auto-login)'), findsOneWidget);

      for (final d in ['4', '8', '2', '9']) {
        await tester.tap(find.text(d));
        await tester.pump();
      }
      await tester.pump();

      expect(find.text('Working today as:'), findsOneWidget);
      expect(find.text('Bartender'), findsOneWidget);
      expect(find.text('Cashier'), findsOneWidget);
    });

    testWidgets('POS staff grid excludes Portal/high-level roles and offers dedicated Manager / Portal Gateway', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await LocalFirstStorageService.initialize();
      await tester.binding.setSurfaceSize(const Size(1024, 768));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(initialLoggedIn: false);
      state.setLanguage(AppLanguage.english);
      state.addQuickRegisteredEmployee({
        'id': 'u-waiter-1',
        'employeeCode': 'BAR-101',
        'fullName': 'Asha Waiter',
        'roleName': 'WaiterFloorStaff',
        'department': 'Waiter',
      });
      state.addQuickRegisteredEmployee({
        'id': 'u-mgr-1',
        'employeeCode': 'MGR-001',
        'fullName': 'Bar Manager Portal',
        'roleName': 'BarOperationsManager',
        'department': 'Management',
      });
      state.addQuickRegisteredEmployee({
        'id': 'u-sup-1',
        'employeeCode': 'SUP-001',
        'fullName': 'Supervisor Portal',
        'roleName': 'BarSupervisor',
        'department': 'Management',
      });
      state.addQuickRegisteredEmployee({
        'id': 'u-md-1',
        'employeeCode': 'DIR-001',
        'fullName': 'Director Portal',
        'roleName': 'ManagingDirector',
        'department': 'Executive',
      });
      await state.provisionPosTerminal(terminalCode: 'POS-BAR-01', businessUnitId: 'venue-test');

      await tester.pumpWidget(MagiquePosApp(key: const ValueKey('portal-gateway'), initialState: state));
      await tester.pumpAndSettle();

      // Floor staff appears; high-level / portal staff are NOT listed on the public grid
      expect(find.text('Asha Waiter'), findsOneWidget);
      expect(find.text('Bar Manager Portal'), findsNothing);
      expect(find.text('Supervisor Portal'), findsNothing);
      expect(find.text('Director Portal'), findsNothing);
      expect(find.text('Managers'), findsNothing);

      // Dedicated Manager / Portal Gateway opens cleanly with Email and Code + PIN modes
      await tester.tap(find.text('Manager / Portal').first);
      await tester.pumpAndSettle();

      expect(find.text('Manager / Portal Gateway'), findsOneWidget);
      expect(find.text('Portal Email'), findsOneWidget);
      expect(find.text('Code + PIN'), findsOneWidget);

      await tester.tap(find.text('Code + PIN'));
      await tester.pumpAndSettle();
      expect(find.text('Enter POS with PIN'), findsOneWidget);

      await tester.tap(find.text('Back to Staff Grid'));
      await tester.pumpAndSettle();
      expect(find.text('Asha Waiter'), findsOneWidget);
    });
  });
}
