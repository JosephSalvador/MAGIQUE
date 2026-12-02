import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_core/core/models/invoice_models.dart';
import 'package:magique_core/magique_core.dart' hide InvoiceLineItem;
import 'package:magique_portal/features/invoices/views/builder_view.dart';
import 'package:magique_portal/features/invoices/views/invoice_detail_drawer.dart';

void main() {
  group('Stripe-grade Invoice Builder & Detail Drawer UI', () {
    testWidgets('InvoiceBuilderView displays live split preview on Desktop', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final appState = AppState(initialLoggedIn: true);
      final invoiceState = InvoiceState(appState);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: InvoiceBuilderView(state: invoiceState),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('LIVE INVOICE PREVIEW'), findsOneWidget);
      expect(find.text('AMOUNT DUE:'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('InvoiceDetailDrawer shows settlement lifecycle progress timeline', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final appState = AppState(initialLoggedIn: true);
      final invoiceState = InvoiceState(appState);
      final sampleInvoice = Invoice(
        id: 'inv-stripe-1',
        invoiceNumber: 'INV-2026-777',
        businessUnitId: 'bu-1',
        businessUnitName: 'Magique Events Ltd',
        walkInClientName: 'Azam Media',
        documentType: DocumentType.taxInvoice,
        status: InvoiceStatus.partiallyPaid,
        issueDate: DateTime(2026, 11, 1),
        dueDate: DateTime(2026, 11, 20),
        items: const [
          InvoiceLineItem(id: 'li-1', description: 'Broadcast Audio Rig', quantity: 1, unitPrice: 1000000, applyVat: false),
        ],
        payments: [
          PaymentRecord(
            id: 'pay-1',
            invoiceId: 'inv-stripe-1',
            amount: 500000,
            date: DateTime(2026, 11, 5),
            paymentMethod: 'Bank Transfer',
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (ctx) => Scaffold(
              body: ElevatedButton(
                onPressed: () => InvoiceDetailDrawer.show(
                  ctx,
                  invoice: sampleInvoice,
                  state: invoiceState,
                  onRefresh: () {},
                ),
                child: const Text('Inspect Invoice'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Inspect Invoice'));
      await tester.pumpAndSettle();

      expect(find.text('SETTLEMENT & LIFECYCLE'), findsOneWidget);
      expect(find.text('50% Paid'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
