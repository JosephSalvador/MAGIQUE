import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_bar_ui/widgets/pos_vertical_scroll.dart';

void main() {
  testWidgets('POS list scrolls to the last item', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: PosVerticalScroll(
      child: Column(children: [for (var i = 0; i < 100; i++)
        SizedBox(height: 48, child: Text('Item $i'))]),
    ))));
    await tester.dragUntilVisible(find.text('Item 99'), find.byType(SingleChildScrollView),
      const Offset(0, -500), maxIteration: 20);
    await tester.pumpAndSettle();
    expect(find.text('Item 99').hitTestable(), findsOneWidget);
  });
}
