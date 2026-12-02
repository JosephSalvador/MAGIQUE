import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_core/magique_core.dart';
import 'package:magique_ui/magique_ui.dart';

void main() {
  testWidgets('WorkstationTerminalDialog renders cleanly on 320px phone and enters numeric Staff ID via on-screen keypad', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final state = AppState();
    addTearDown(state.dispose);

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

    await tester.tap(find.text('0'));
    await tester.tap(find.text('1'));
    await tester.tap(find.text('0'));
    await tester.pump();

    expect(find.text('010'), findsOneWidget);
    expect(find.text('PIN →'), findsOneWidget);

    await tester.tap(find.text('PIN →'));
    await tester.pump();

    expect(find.text('Tap your 4-digit Security PIN on the keypad'), findsOneWidget);

    // Close cleanly to clear periodic countdown timer
    await tester.tap(find.text('Close Terminal'));
    await tester.pump();
  });
}
