import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_core/magique_core.dart';
import 'package:magique_ui/magique_ui.dart';

void main() {
  testWidgets('WorkstationTerminalDialog renders M-Pesa phone layout cleanly at 320px and enters 010 via numpad', (tester) async {
    tester.view.physicalSize = const Size(320, 680);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final state = AppState();
    addTearDown(state.dispose);
    state.setLanguage(AppLanguage.english);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WorkstationTerminalDialog(
            state: state,
            terminalCode: 'POS-BAR-SHARED',
          ),
        ),
      ),
    );

    expect(find.text('Staff ID:'), findsOneWidget);
    expect(find.text('EMP-'), findsOneWidget);
    expect(find.text('e.g. 010'), findsOneWidget);
    expect(find.text('ENTER 4-DIGIT PIN'), findsOneWidget);

    await tester.tap(find.text('0'));
    await tester.tap(find.text('1'));
    await tester.tap(find.text('0'));
    await tester.pump();

    expect(find.text('010'), findsOneWidget);
    expect(find.text('PIN →'), findsOneWidget);

    await tester.tap(find.text('PIN →'));
    await tester.pump();

    expect(find.text('Tap your 4-digit Security PIN on the keypad'), findsOneWidget);

    await tester.tap(find.text('Close Terminal'));
    await tester.pump();
  });

  testWidgets('WorkstationTerminalDialog renders classic 2-column Pro split on Desktop/Web (1280px)', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final state = AppState();
    addTearDown(state.dispose);
    state.setLanguage(AppLanguage.english);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WorkstationTerminalDialog(
            state: state,
            terminalCode: 'POS-WEB-01',
          ),
        ),
      ),
    );

    expect(find.text('TERMINAL KEYPAD'), findsOneWidget);
    expect(find.text('Staff ID:'), findsOneWidget);
    expect(find.text('EMP-'), findsOneWidget);

    await tester.tap(find.text('0'));
    await tester.tap(find.text('2'));
    await tester.tap(find.text('4'));
    await tester.pump();

    expect(find.text('024'), findsOneWidget);

    await tester.tap(find.text('Close Terminal'));
    await tester.pump();
  });

  testWidgets('WorkstationTerminalDialog uses neutral branding when terminalCode is null', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final state = AppState();
    addTearDown(state.dispose);
    state.setLanguage(AppLanguage.english);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WorkstationTerminalDialog(state: state),
        ),
      ),
    );

    expect(find.text('Magique Terminal'), findsWidgets);
    expect(find.text('Workstation Terminal POS'), findsNothing);
    expect(find.text('Mfumo wa Magique POS'), findsNothing);

    state.setLanguage(AppLanguage.swahili);
    await tester.pump();

    expect(find.text('Kituo cha Magique'), findsWidgets);
    expect(find.text('Mfumo wa Magique POS'), findsNothing);
  });
}
