import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_pos/widgets/pos_window_controls.dart';

void main() {
  testWidgets('PosMinimizeButton invokes minimizeWindow on magique/pos_window channel', (tester) async {
    final calls = <MethodCall>[];
    const channel = MethodChannel('magique/pos_window');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (MethodCall call) async {
        calls.add(call);
        return null;
      },
    );
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
    });

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: PosMinimizeButton(isSwahili: false, forceVisible: true),
        ),
      ),
    );

    expect(find.byTooltip('Minimize Window'), findsOneWidget);
    await tester.tap(find.byTooltip('Minimize Window'));
    await tester.pump();

    expect(calls, hasLength(1));
    expect(calls.first.method, 'minimizeWindow');
  });
}
