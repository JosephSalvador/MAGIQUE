import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_core/core/localization/app_strings.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_portal/features/auth/login_screen.dart';
import 'package:magique_portal/features/shell/main_shell.dart';
import 'package:magique_portal/main.dart';

void main() {
  testWidgets('Magique Business OS requires authentication on initial launch', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MagiqueBusinessOsApp());
    await tester.pumpAndSettle();

    // Must land on LoginScreen (never auto-authenticated as Managing Director)
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(MainShell), findsNothing);
  });

  testWidgets('Authenticated MainShell displays executive dashboard on desktop', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = AppState(initialLoggedIn: true);
    await tester.pumpWidget(MaterialApp(home: MainShell(state: state)));
    await tester.pumpAndSettle();

    // Verify Magique Branding
    expect(find.text('MAGIQUE'), findsWidgets);
    expect(find.text('BUSINESS OS'), findsWidgets);

    final s = AppStrings.of(state.currentLanguage);

    // Verify Main System Hub is rendered for Managing Director
    expect(find.text(s.hubTitle), findsOneWidget);
    expect(find.text(s.greetingTimeOfDay('JOSEPH')), findsOneWidget);
    expect(find.text(s.menuAssetManagement), findsWidgets);
    expect(find.textContaining(s.menuBarStock), findsWidgets);
  });

  testWidgets('Authenticated MainShell loads on mobile without overflow', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = AppState(initialLoggedIn: true);
    final s = AppStrings.of(state.currentLanguage);
    await tester.pumpWidget(MaterialApp(home: MainShell(state: state)));
    await tester.pumpAndSettle();

    expect(find.text(s.hubTitle), findsOneWidget);
    expect(find.text(s.greetingTimeOfDay('JOSEPH')), findsOneWidget);
  });

  test('AppState defaults to unauthenticated and persona switching works across all 11 roles', () {
    final state = AppState();
    expect(state.isLoggedIn, isFalse);
    expect(AppState.enableDemoMode, isFalse);
    expect(state.currentRole, UserRole.managingDirector);
    expect(state.currentPersona.name, 'Joseph Mutayoba');

    for (final role in UserRole.values) {
      state.switchRole(role);
      expect(state.currentRole, role);
      expect(state.currentPersona.title.isNotEmpty, true);
      expect(state.currentPersona.authorizedModules.isNotEmpty, true);
    }
  });
}
