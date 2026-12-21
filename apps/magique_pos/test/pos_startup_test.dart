import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_pos/pos_startup.dart';

void main() {
  testWidgets('first frame is visible before storage finishes', (tester) async {
    final pending = Completer<void>();
    await tester.pumpWidget(PosStartup(initialize: () => pending.future,
      child: const MaterialApp(home: Text('Ready POS'))));
    expect(find.textContaining('Opening POS'), findsOneWidget);
    pending.complete();
    await tester.pumpAndSettle();
    expect(find.text('Ready POS'), findsOneWidget);
  });
  testWidgets('storage failure is visible and retry preserves initialization flow', (tester) async {
    var tries = 0;
    await tester.pumpWidget(PosStartup(initialize: () async {
      if (++tries == 1) throw StateError('storage unavailable');
    }, child: const MaterialApp(home: Text('Ready POS'))));
    await tester.pumpAndSettle();
    expect(find.textContaining('data is preserved'), findsOneWidget);
    await tester.tap(find.text('Jaribu tena / Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Ready POS'), findsOneWidget);
  });
  testWidgets('storage stall offers retry after bounded wait', (tester) async {
    await tester.pumpWidget(PosStartup(initialize: () => Completer<void>().future,
      child: const MaterialApp(home: Text('Ready POS'))));
    await tester.pump(const Duration(seconds: 21));
    await tester.pump();
    expect(find.text('Jaribu tena / Retry'), findsOneWidget);
  });
}
