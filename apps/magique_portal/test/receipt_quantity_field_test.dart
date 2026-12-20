import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_portal/features/bar/tabs/bar_receive_stock_tab.dart';

void main() {
  testWidgets('quantity typing retains focus across rebuilds', (tester) async {
    int quantity = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: StatefulBuilder(builder: (context, update) {
        return ReceiptQuantityField(
          value: quantity,
          onChanged: (value) => update(() => quantity = value),
        );
      })),
    ));
    await tester.tap(find.byType(TextField));
    await tester.enterText(find.byType(TextField), '3');
    await tester.pump();
    expect(tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus, isTrue);
    tester.testTextInput.enterText('336');
    await tester.pump();
    expect(quantity, 336);
  });
}
