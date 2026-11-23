import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_business_os/core/models/app_models.dart';
import 'package:magique_business_os/core/state/app_state.dart';
import 'package:magique_business_os/features/users/users_access_screen.dart';
import 'package:magique_business_os/shared/design_system/magique_data_table.dart';

void main() {
  group('UsersAccessScreen with MagiqueDataTable', () {
    late AppState state;

    setUp(() {
      state = AppState();
    });

    testWidgets('Renders Employee Directory with MagiqueDataTable and pagination', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: UsersAccessScreen(state: state),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Employee table is present
      expect(find.byType(MagiqueDataTable<EmployeeAccount>), findsOneWidget);

      // Verify pagination size label exists
      expect(find.text('Rows per page:'), findsOneWidget);
      expect(find.byType(DropdownButton<int>), findsWidgets);

      // Verify at least one employee is rendered
      if (state.employees.isNotEmpty) {
        expect(find.text(state.employees.first.name), findsOneWidget);
      }
    });

    testWidgets('Clicking Security Audit Log KPI card renders Audit MagiqueDataTable and CSV export', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: UsersAccessScreen(state: state),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Tap on Security Audit Log KPI card
      final auditCardFinder = find.text('Security Audit Log');
      expect(auditCardFinder, findsOneWidget);
      await tester.tap(auditCardFinder);
      await tester.pumpAndSettle();

      // Audit table renders
      expect(find.byType(MagiqueDataTable<SecurityAuditEntry>), findsOneWidget);

      // Export CSV button is present
      expect(find.text('Export CSV'), findsOneWidget);
    });
  });
}
