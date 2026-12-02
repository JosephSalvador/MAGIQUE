import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_core/magique_core.dart';
import 'package:magique_portal/shared/widgets/command_palette_dialog.dart';

void main() {
  testWidgets('CommandPaletteDialog filters modules and navigates on tap', (tester) async {
    final state = AppState();
    state.switchRole(UserRole.managingDirector);

    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => Scaffold(
            body: ElevatedButton(
              onPressed: () => CommandPaletteDialog.show(ctx, state),
              child: const Text('Open Palette'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Palette'));
    await tester.pumpAndSettle();

    expect(find.text('ESC'), findsOneWidget);
    expect(find.text('Executive Dashboard'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Invoice');
    await tester.pumpAndSettle();

    expect(find.text('Invoices & Billing'), findsOneWidget);
    await tester.tap(find.text('Create New Invoice'));
    await tester.pumpAndSettle();

    expect(state.activeModule, AppModule.invoiceManagement);
    expect(state.subScreenIndex, 6);
  });
}
