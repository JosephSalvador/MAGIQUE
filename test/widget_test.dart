import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:magique_business_os/main.dart';
import 'package:magique_business_os/core/models/app_models.dart';
import 'package:magique_business_os/core/state/app_state.dart';

void main() {
  testWidgets('Magique Business OS loads and displays executive dashboard on desktop', (WidgetTester tester) async {
    // Set desktop screen size
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MagiqueBusinessOsApp());
    await tester.pumpAndSettle();

    // Verify Magique Branding
    expect(find.text('MAGIQUE'), findsWidgets);
    expect(find.text('BUSINESS OS'), findsWidgets);

    // Verify Main System Hub is rendered for Managing Director
    expect(find.text('Main System Hub'), findsOneWidget);
    expect(find.text('GOOD MORNING, AMARA'), findsOneWidget);
    expect(find.text('Asset Management'), findsWidgets);
    expect(find.textContaining('Bar Stock'), findsWidgets);
  });

  testWidgets('Magique Business OS loads on mobile without overflow', (WidgetTester tester) async {
    // Set mobile screen size (390 x 844 iPhone standard)
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MagiqueBusinessOsApp());
    await tester.pumpAndSettle();

    expect(find.text('Main System Hub'), findsOneWidget);
    expect(find.text('GOOD MORNING, AMARA'), findsOneWidget);
  });

  test('AppState persona switching works across all 11 roles', () {
    final state = AppState();
    expect(state.currentRole, UserRole.managingDirector);
    expect(state.currentPersona.name, 'Amara Mushi');

    for (final role in UserRole.values) {
      state.switchRole(role);
      expect(state.currentRole, role);
      expect(state.currentPersona.title.isNotEmpty, true);
      expect(state.currentPersona.authorizedModules.isNotEmpty, true);
    }
  });
}
