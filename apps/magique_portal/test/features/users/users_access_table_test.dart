import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_portal/features/users/users_access_screen.dart';
import 'package:magique_portal/features/users/widgets/add_staff_dialog.dart';
import 'package:magique_ui/shared/design_system/magique_data_table.dart';

void main() {
  group('UsersAccessScreen & AddStaffDialog Simplification Tests', () {
    late AppState state;

    setUp(() {
      state = AppState(initialLoggedIn: true);
      state.setLanguage(AppLanguage.english);
    });

    testWidgets('Renders Active Staff with MagiqueDataTable, pagination, and traffic-light status', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: UsersAccessScreen(state: state)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(MagiqueDataTable<EmployeeAccount>), findsOneWidget);
      expect(find.text('Rows per page:'), findsOneWidget);
      expect(find.byType(DropdownButton<int>), findsWidgets);

      if (state.employees.isNotEmpty) {
        expect(find.text(state.employees.first.name), findsOneWidget);
      }

      // Cluttering security banners are gone
      expect(find.textContaining('Zero-Trust'), findsNothing);
      expect(find.textContaining('Argon2id'), findsNothing);
    });

    testWidgets('Waiting Approval and Locked tabs omit verbose security banners', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      state.setSubScreen(1);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: UsersAccessScreen(state: state)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Waiting Approval'), findsWidgets);
      expect(find.textContaining('Zero-Trust Staff Activation Gate'), findsNothing);

      state.setSubScreen(2);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: UsersAccessScreen(state: state)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Locked'), findsWidgets);
      expect(find.textContaining('Brute-Force & PIN Tamper Defense'), findsNothing);
    });

    testWidgets('Navigating to Audit Log subscreen renders Audit MagiqueDataTable and CSV export', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      state.setSubScreen(3);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: UsersAccessScreen(state: state)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(MagiqueDataTable<SecurityAuditEntry>), findsOneWidget);
      expect(find.text('Export CSV'), findsOneWidget);
    });

    testWidgets('AddStaffDialog provides 1-tap Role Preset Chips, Auto PIN, and collapsed Custom Access for System Admins', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      state.switchRole(UserRole.systemAdministrator);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: UsersAccessScreen(state: state)),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Add Staff'));
      await tester.pumpAndSettle();

      // Role preset chips visible
      expect(find.text('Bartender'), findsOneWidget);
      expect(find.text('Waiter'), findsOneWidget);
      expect(find.text('Storekeeper'), findsOneWidget);
      expect(find.text('Manager'), findsOneWidget);
      expect(find.text('Accountant'), findsOneWidget);

      // Default Bartender -> 1 permission; tap Storekeeper -> 7 permissions
      expect(find.text('1 permissions'), findsOneWidget);
      await tester.tap(find.text('Storekeeper'));
      await tester.pumpAndSettle();
      expect(find.text('7 permissions'), findsOneWidget);

      // Custom Access collapsed by default for System Admin
      expect(find.text('Custom Access'), findsOneWidget);
      expect(find.text('Edit settings'), findsNothing);

      await tester.tap(find.text('Custom Access'));
      await tester.pumpAndSettle();
      expect(find.text('Edit settings'), findsOneWidget);

      // Fast 4-digit PIN generator works
      await tester.tap(find.text('Auto PIN'));
      await tester.pumpAndSettle();
      final pinField = tester.widget<TextField>(
        find.widgetWithText(TextField, '4-Digit PIN'),
      );
      expect(pinField.controller?.text.length, 4);
    });

    testWidgets('AddStaffDialog hides Custom Access toggle for non-System Admin roles', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      state.switchRole(UserRole.barOperationsManager);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AddStaffDialog(
              state: state,
              onStaffAdded: () async {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Bartender'), findsOneWidget);
      expect(find.text('Custom Access'), findsNothing);
    });

    testWidgets('Swahili bilingual labels render across UsersAccessScreen and AddStaffDialog', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      state.setLanguage(AppLanguage.swahili);
      state.switchRole(UserRole.systemAdministrator);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: UsersAccessScreen(state: state)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Wafanyakazi Hai'), findsWidgets);
      expect(find.text('Ongeza Mfanyakazi'), findsOneWidget);

      await tester.tap(find.text('Ongeza Mfanyakazi'));
      await tester.pumpAndSettle();

      expect(find.text('Mhudumu Baa'), findsOneWidget);
      expect(find.text('Mtunza Stoo'), findsOneWidget);
      expect(find.text('Ruhusa Maalum'), findsOneWidget);
    });
  });
}
