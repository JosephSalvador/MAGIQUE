import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_pos/widgets/pos_window_frame.dart';

void main() {
  testWidgets('window controls stay visible and send native actions', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    const channel = MethodChannel('magique/window');
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async { calls.add(call.method); return null; });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(MaterialApp(builder: (_, child) => PosWindowFrame(child: child!), home: const Scaffold(body: Text('Login'))));
    expect(find.text('Login'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('minimize')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('toggleMaximize')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('close')));
    await tester.pump();
    expect(calls, ['minimize', 'toggleMaximize', 'close']);
    expect(tester.takeException(), isNull);
  });
}
