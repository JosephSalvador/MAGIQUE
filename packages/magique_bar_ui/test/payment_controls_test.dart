import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_bar_ui/widgets/pos_quick_sale_dialog.dart';

void main() {
  for (final sw in [false, true]) {
    testWidgets('Quick sale checks cash and reference, Swahili=$sw', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 640);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: PosQuickSaleDialog(totalAmount: 5000, isSwahili: sw)),
      ));
      await tester.enterText(find.byType(TextField), '4000');
      await tester.pumpAndSettle();
      expect(tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed, isNull);
      await tester.ensureVisible(find.text('M-Pesa'));
      await tester.tap(find.text('M-Pesa'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), 'BAD REF');
      await tester.pumpAndSettle();
      await tester.tap(find.byType(ElevatedButton));
      await tester.pumpAndSettle();
      expect(find.text(sw ? 'Weka namba bila nafasi' : 'Enter a reference without spaces'), findsOneWidget);
    });
  }
}
