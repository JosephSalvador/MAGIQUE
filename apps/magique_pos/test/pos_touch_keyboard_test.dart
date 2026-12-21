import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_pos/widgets/pos_touch_keyboard.dart';

void main() {
  testWidgets('Windows input opens the touch keyboard and accepts keys', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => PosTouchKeyboard(child: child!),
      home: Scaffold(body: TextField(controller: controller, keyboardType: TextInputType.number)),
    ));
    await tester.tap(find.byType(TextField));
    await tester.pump();
    await tester.pump();
    expect(tester.testTextInput.isVisible, isFalse);
    expect(find.byKey(const ValueKey('pos-key-7')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('pos-key-7')));
    await tester.pump();
    expect(controller.text, '7');
    await tester.tap(find.text('Done'));
    await tester.pump();
    expect(find.byKey(const ValueKey('pos-key-7')), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: TextField())));
    await tester.tap(find.byType(TextField));
    await tester.pump();
    expect(tester.testTextInput.hasAnyClients, isTrue);
  });
}
