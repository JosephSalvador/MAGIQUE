import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_core/core/models/invoice_models.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_core/core/state/invoice_state.dart';
import 'package:magique_portal/features/invoices/views/pipeline_view.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';

void main() {
  group('InvoicePipelineView with MagiqueDataTable', () {
    late AppState appState;
    late InvoiceState state;

    setUp(() {
      appState = AppState();
      appState.setLanguage(AppLanguage.english);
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
      expect(find.descendant(of: find.byType(ChoiceChip), matching: find.text('All')), findsOneWidget);
      expect(find.descendant(of: find.byType(ChoiceChip), matching: find.text('Waiting')), findsOneWidget);
      expect(find.descendant(of: find.byType(ChoiceChip), matching: find.text('Overdue')), findsOneWidget);
      expect(find.descendant(of: find.byType(ChoiceChip), matching: find.text('Paid')), findsOneWidget);

      // Rows per page dropdown exists
      expect(find.text('Rows per page:'), findsOneWidget);
      expect(find.byType(DropdownButton<int>), findsOneWidget);

      // Invoices render with traffic-light status badges
      expect(find.text('Vodacom Tanzania PLC'), findsOneWidget);
      expect(find.byType(MagiqueStatusBadge), findsWidgets);
    });

    testWidgets('Tapping invoice row opens InvoiceDetailDrawer with traffic-light badge', (tester) async {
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

      // Slide-over drawer opens showing simplified invoice details
      final drawer = find.byType(MagiqueDetailDrawer);
      expect(drawer, findsOneWidget);
      expect(find.descendant(of: drawer, matching: find.text('DETAILS')), findsOneWidget);
      expect(find.descendant(of: drawer, matching: find.text('TOTAL')), findsOneWidget);
      expect(find.descendant(of: drawer, matching: find.text('PAID')), findsOneWidget);
      expect(find.descendant(of: drawer, matching: find.text('BALANCE')), findsOneWidget);
      expect(find.descendant(of: drawer, matching: find.text('Vodacom Tanzania PLC')), findsWidgets);
    });

    testWidgets('Pipeline renders traffic-light colors for Paid, Waiting, and Overdue', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final paidInv = state.createInvoice(
        registeredClient: null,
        walkInName: 'Paid Walkin',
        items: const [InvoiceLineItem(id: 'p1', description: 'Audio', quantity: 1, unitPrice: 100000)],
        type: DocumentType.taxInvoice,
      );
      state.registerPayment(paidInv.id, paidInv.grandTotal, 'Cash', 'REF-1', syncToApi: false);

      state.createInvoice(
        registeredClient: null,
        walkInName: 'Overdue Walkin',
        items: const [InvoiceLineItem(id: 'o1', description: 'Lights', quantity: 1, unitPrice: 200000)],
        type: DocumentType.taxInvoice,
        dueDate: DateTime.now().subtract(const Duration(days: 5)),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: InvoicePipelineView(state: state),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final badges = tester.widgetList<MagiqueStatusBadge>(find.byType(MagiqueStatusBadge)).toList();
      expect(badges.any((b) => b.status == 'Paid' && b.color == AppColors.successGreen), isTrue);
      expect(badges.any((b) => b.status == 'Waiting' && b.color == AppColors.warningAmber), isTrue);
      expect(badges.any((b) => b.status == 'Overdue' && b.color == AppColors.dangerRed), isTrue);
    });

    test('Line item discounts, credit hold, void exclusion, and credit notes work accurately', () async {
      final limitedClient = const ClientProfile(
        id: 'client-limited',
        name: 'Safari Events Ltd',
        billingAddress: 'Masaki',
        maxCreditLimit: 2000000,
      );
      await state.addClient(limitedClient);

      // Line item with discount: (2 * 500,000) - 200,000 = 800,000; VAT 18% = 144,000; Total = 944,000
      final inv1 = state.createInvoice(
        registeredClient: limitedClient,
        items: const [
          InvoiceLineItem(
            id: 'li-d1',
            description: 'PA System Hire',
            quantity: 2,
            unitPrice: 500000,
            discount: 200000,
            applyVat: true,
          ),
        ],
        type: DocumentType.taxInvoice,
        dueDate: DateTime.now().subtract(const Duration(days: 5)),
      );
      expect(inv1.subtotal, 800000);
      expect(inv1.totalVat, 144000);
      expect(inv1.grandTotal, 944000);
      expect(inv1.isOverdue, isTrue);

      // Credit hold prevents exceeding 2,000,000 limit
      expect(
        () => state.createInvoice(
          registeredClient: limitedClient,
          items: const [
            InvoiceLineItem(
              id: 'li-d2',
              description: 'LED Wall',
              quantity: 1,
              unitPrice: 1500000,
              applyVat: true,
            ),
          ],
          type: DocumentType.taxInvoice,
        ),
        throwsException,
      );

      // Draft does NOT trigger credit hold or count in receivables
      final draft = state.createInvoice(
        registeredClient: limitedClient,
        items: const [
          InvoiceLineItem(
            id: 'li-draft',
            description: 'Draft Rig',
            quantity: 1,
            unitPrice: 5000000,
            applyVat: true,
          ),
        ],
        type: DocumentType.taxInvoice,
        saveAsDraft: true,
      );
      expect(draft.status, InvoiceStatus.draft);
      expect(draft.isReceivable, isFalse);

      // Voiding inv1 removes it from overdue & outstanding client balance
      final balanceBeforeVoid = state.totalOutstandingBalance;
      await state.voidInvoice(inv1.id, reason: 'Client postponed event');
      final voided = state.invoices.firstWhere((i) => i.id == inv1.id);
      expect(voided.status, InvoiceStatus.cancelled);
      expect(voided.isOverdue, isFalse);
      expect(voided.isReceivable, isFalse);
      expect(state.totalOutstandingBalance, closeTo(balanceBeforeVoid - 944000, 0.01));

      // Issue Credit Note linked to parent invoice
      final cn = state.issueCreditNote(
        originalInvoice: inv1,
        items: const [
          InvoiceLineItem(
            id: 'li-cn',
            description: 'Adjustment',
            quantity: 1,
            unitPrice: 100000,
            applyVat: true,
          ),
        ],
        reason: 'Partial gear return',
      );
      expect(cn.documentType, DocumentType.creditNote);
      expect(cn.parentInvoiceId, inv1.id);
    });
  });
}
