import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_business_os/core/models/invoice_models.dart';
import 'package:magique_business_os/core/state/app_state.dart';
import 'package:magique_business_os/core/state/invoice_state.dart';
import 'package:magique_business_os/features/invoices/views/pipeline_view.dart';
import 'package:magique_business_os/shared/design_system/magique_data_table.dart';

void main() {
  group('InvoicePipelineView with MagiqueDataTable', () {
    late AppState appState;
    late InvoiceState state;

    setUp(() {
      appState = AppState();
      state = InvoiceState(appState);

      final client = const ClientProfile(
        id: 'client-1',
        name: 'Vodacom Tanzania PLC',
        tinNumber: '100-890-123',
        billingAddress: 'Vodacom Tower, Ursino Estate, Dar es Salaam',
      );
      state.addClient(client);

      final testInvoice = Invoice(
        id: 'inv-101',
        invoiceNumber: 'INV-PROD-2026-001',
        businessUnitId: state.activeBusinessUnitId,
        businessUnitName: state.activeBusinessUnitName,
        registeredClient: client,
        currencyCode: 'TZS',
        exchangeRate: 1.0,
        documentType: DocumentType.taxInvoice,
        status: InvoiceStatus.partiallyPaid,
        issueDate: DateTime(2026, 3, 1),
        dueDate: DateTime(2026, 3, 20),
        items: const [
          InvoiceLineItem(
            id: 'li-1',
            description: 'Stage Lighting Rigging',
            quantity: 1,
            unitPrice: 12000000,
            applyVat: true,
          ),
        ],
        payments: [
          PaymentRecord(
            id: 'pay-1',
            invoiceId: 'inv-101',
            amount: 5000000,
            date: DateTime(2026, 3, 5),
            paymentMethod: 'Bank Wire',
          ),
        ],
      );
      state.createInvoice(
        registeredClient: client,
        items: testInvoice.items,
        type: DocumentType.taxInvoice,
      );
    });

    testWidgets('Renders MagiqueDataTable with pagination, filters, and records', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: InvoicePipelineView(state: state),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // DataTable table is present
      expect(find.byType(MagiqueDataTable<Invoice>), findsOneWidget);

      // Search field
      expect(find.byType(TextField), findsOneWidget);

      // Status filter chips
      expect(find.text('ALL'), findsOneWidget);

      // Rows per page dropdown exists
      expect(find.text('Rows per page:'), findsOneWidget);
      expect(find.byType(DropdownButton<int>), findsOneWidget);

      // Invoices render
      expect(find.text('Vodacom Tanzania PLC'), findsOneWidget);
    });

    testWidgets('Tapping invoice row opens InvoiceDetailDrawer', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: InvoicePipelineView(state: state),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Tap on client name cell
      await tester.tap(find.text('Vodacom Tanzania PLC'));
      await tester.pumpAndSettle();

      // Slide-over drawer opens showing invoice details
      expect(find.text('INVOICE DETAILS'), findsOneWidget);
      expect(find.text('GRAND TOTAL'), findsOneWidget);
      expect(find.text('Vodacom Tanzania PLC'), findsWidgets);
    });
  });
}
