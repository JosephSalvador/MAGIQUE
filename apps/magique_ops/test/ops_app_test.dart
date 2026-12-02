import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_core/magique_core.dart';
import 'package:magique_ops/main.dart';
import 'package:magique_ops/ops_login_screen.dart';
import 'package:magique_ops/ops_shell.dart';
import 'package:magique_ops_ui/magique_ops_ui.dart';

void main() {
  group('Magique Field & Asset Ops Companion App Tests', () {
    testWidgets('Unauthenticated launch lands on OpsLoginScreen', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(initialLoggedIn: false);
      await tester.pumpWidget(MagiqueOpsApp(initialState: state));
      await tester.pumpAndSettle();

      expect(find.byType(OpsLoginScreen), findsOneWidget);
      expect(find.byType(OpsShell), findsNothing);
      expect(find.text('MAGIQUE FIELD & ASSET OPS'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Role allowlist blocks WaiterFloorStaff from OpsShell', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(initialLoggedIn: true);
      state.switchRole(UserRole.waiterFloorStaff);

      await tester.pumpWidget(MagiqueOpsApp(initialState: state));
      await tester.pumpAndSettle();

      expect(find.byType(OpsShell), findsNothing);
      expect(find.text('Field Ops Access Not Permitted'), findsOneWidget);
    });

    testWidgets('EmployeeRequester sees Scan, Custody, Outbox without Dispatch on Mobile', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(initialLoggedIn: true);
      state.switchRole(UserRole.employeeRequester);

      await tester.pumpWidget(MagiqueOpsApp(initialState: state));
      await tester.pumpAndSettle();

      expect(find.byType(OpsShell), findsOneWidget);
      expect(find.text('Scan'), findsOneWidget);
      expect(find.text('Custody'), findsOneWidget);
      expect(find.text('Outbox'), findsOneWidget);
      expect(find.text('Dispatch'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('AssetStoreKeeper sees all 4 Ops tabs and switches to Dispatch & Outbox on Tablet', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1024, 768));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(initialLoggedIn: true);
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
      expect(find.textContaining('synced with Portal'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('OpsShell displays persistent sync status banner and AssetDetailDrawer shows custody timeline', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1024, 768));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final state = AppState(initialLoggedIn: true);
      state.switchRole(UserRole.assetStoreKeeper);

      await tester.pumpWidget(MagiqueOpsApp(initialState: state));
      await tester.pumpAndSettle();

      expect(find.textContaining('Local cache active'), findsOneWidget);

      if (state.assets.isNotEmpty) {
        await tester.tap(find.text(state.assets.first.name).first);
        await tester.pumpAndSettle();
        expect(find.text('Custody & Condition Timeline'), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });
  });
}
