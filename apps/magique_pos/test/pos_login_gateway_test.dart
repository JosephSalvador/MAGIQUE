import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_core/magique_core.dart';
import 'package:magique_pos/pos_login_screen.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('new terminal starts with staff setup and appearance control', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await LocalFirstStorageService.initialize();
    await tester.binding.setSurfaceSize(const Size(1024, 768));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final state = AppState(initialLoggedIn: false);
    state.setLanguage(AppLanguage.english);
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: MagiqueL10n.localizationsDelegates,
      supportedLocales: MagiqueL10n.supportedLocales,
      locale: state.currentLocale,
      home: PosLoginScreen(state: state),
    ));
    await tester.pump();
    expect(find.text('Staff Login'), findsOneWidget);
    expect(find.byTooltip(state.isPosDarkMode ? 'Light Mode' : 'Dark Mode'), findsOneWidget);
    await tester.tap(find.text('Set Up Terminal'));
    await tester.pump();
    expect(find.text('Provision Terminal'), findsOneWidget);
    await tester.tap(find.text('Back to Staff Grid'));
    await tester.pump();
    expect(find.text('Staff Login'), findsOneWidget);
  });

  testWidgets('POS gateway hides high-role names while allowing manual login', (tester) async {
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
      'id': 'u-bartender-1',
      'employeeCode': 'BAR-102',
      'fullName': 'Juma Bar',
      'roleName': 'FrontBarBartender',
      'department': 'Bar',
    });
    state.addQuickRegisteredEmployee({
      'id': 'u-cashier-1',
      'employeeCode': 'CASH-001',
      'fullName': 'Cashier Portal',
      'roleName': 'BarCashier',
      'department': 'Cashier',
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

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: MagiqueL10n.localizationsDelegates,
        supportedLocales: MagiqueL10n.supportedLocales,
        locale: state.currentLocale,
        home: PosLoginScreen(state: state),
      ),
    );
    await tester.pumpAndSettle();

    // Frontline service staff are shown; high-level/Portal staff are excluded
    expect(find.text('Asha Waiter'), findsOneWidget);
    expect(find.text('Juma Bar'), findsOneWidget);
    expect(find.text('Cashier Portal'), findsNothing);
    expect(find.text('Cashiers'), findsNothing);
    expect(find.text('Keshia'), findsNothing);
    expect(find.text('Bar Manager Portal'), findsNothing);
    expect(find.text('Supervisor Portal'), findsNothing);
    expect(find.text('Director Portal'), findsNothing);
    expect(find.text('Managers'), findsNothing);

    // Open Manager / Portal Gateway
    await tester.tap(find.text('Manager / Portal').first);
    await tester.pumpAndSettle();

    expect(find.text('Manager / Portal Gateway'), findsOneWidget);
    expect(find.text('Portal Email'), findsOneWidget);
    expect(find.text('Code + PIN'), findsOneWidget);

    await tester.tap(find.text('Code + PIN'));
    await tester.pumpAndSettle();
    expect(find.text('Enter POS with PIN'), findsOneWidget);
    expect(find.text('Staff Code or Email'), findsOneWidget);
    expect(find.textContaining('Bar Manager Portal'), findsNothing);
    expect(find.textContaining('Supervisor Portal'), findsNothing);
    expect(find.textContaining('Director Portal'), findsNothing);

    await tester.tap(find.text('Back to Staff Grid'));
    await tester.pumpAndSettle();
    expect(find.text('Asha Waiter'), findsOneWidget);
  });
}
