import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_core/core/models/invoice_models.dart';
import 'package:magique_core/magique_core.dart' hide InvoiceLineItem;
import 'package:magique_portal/features/invoices/invoice_management_screen.dart';
import 'package:magique_portal/features/invoices/views/builder_view.dart';
import 'package:magique_portal/features/invoices/views/direct_receipt_print_dialog.dart';
import 'package:magique_portal/features/invoices/views/invoice_detail_drawer.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';
import 'package:magique_ui/shared/widgets/common_widgets.dart';

void main() {
  group('Invoice Builder, Detail Drawer & Thermal Receipt UI', () {
    testWidgets('InvoiceBuilderView displays live split preview, quick stepper, presets & collapsed More Details', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final appState = AppState(initialLoggedIn: true);
      appState.setLanguage(AppLanguage.english);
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

      // Live split preview
      expect(find.text('LIVE PREVIEW'), findsOneWidget);
      expect(find.text('AMOUNT DUE:'), findsOneWidget);

      // Fast 30-second controls: Due-day presets & MagiqueQuickStepper
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('7d'), findsOneWidget);
      expect(find.text('14d'), findsOneWidget);
      expect(find.text('30d'), findsOneWidget);
      expect(find.byType(MagiqueQuickStepper), findsOneWidget);

      // Advanced fields collapsed behind More Details by default
      expect(find.text('More Details'), findsOneWidget);
      expect(find.text('PO #'), findsNothing);
      expect(find.text('Notes'), findsNothing);

      await tester.tap(find.text('More Details'));
      await tester.pumpAndSettle();
      expect(find.text('PO #'), findsOneWidget);
      expect(find.text('Notes'), findsOneWidget);

      // R3 boundary: zero POS strings
      expect(find.textContaining('POS'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('InvoiceDetailDrawer shows traffic-light progress & simplified labels', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final appState = AppState(initialLoggedIn: true);
      appState.setLanguage(AppLanguage.english);
      final invoiceState = InvoiceState(appState);
      final sampleInvoice = Invoice(
        id: 'inv-detail-1',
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
            invoiceId: 'inv-detail-1',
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

      expect(find.text('PROGRESS'), findsOneWidget);
      expect(find.text('50% Paid'), findsOneWidget);
      expect(find.byType(MagiqueStatusBadge), findsOneWidget);
      expect(find.textContaining('POS'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('DirectReceiptPrintDialog has zero POS copy and collapses Technical Setup', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final sampleInvoice = Invoice(
        id: 'inv-rcpt-1',
        invoiceNumber: 'INV-2026-888',
        businessUnitId: 'bu-1',
        businessUnitName: 'Magique Events Ltd',
        walkInClientName: 'Azam Media',
        documentType: DocumentType.taxInvoice,
        status: InvoiceStatus.sent,
        issueDate: DateTime(2026, 11, 1),
        dueDate: DateTime(2026, 11, 15),
        items: const [
          InvoiceLineItem(id: 'li-1', description: 'Stage Lights', quantity: 1, unitPrice: 500000),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DirectReceiptPrintDialog(invoice: sampleInvoice),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Thermal Receipt'), findsOneWidget);
      expect(find.text('58mm Paper'), findsOneWidget);
      expect(find.text('80mm Paper'), findsOneWidget);
      expect(find.text('Test'), findsOneWidget);
      expect(find.text('Print Receipt'), findsOneWidget);

      // Technical Setup collapsed by default
      expect(find.text('Technical Setup'), findsOneWidget);
      expect(find.text('Printer Address'), findsNothing);
      expect(find.text('Open Cash Drawer'), findsNothing);

      await tester.tap(find.text('Technical Setup'));
      await tester.pumpAndSettle();
      expect(find.text('Printer Address'), findsOneWidget);
      expect(find.text('Open Cash Drawer'), findsOneWidget);

      // R3 boundary: zero POS or ESC/POS copy
      expect(find.textContaining('POS'), findsNothing);
      expect(find.textContaining('ESC/POS'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('InvoiceManagementScreen declutters header and renders concise bilingual KPIs', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final appState = AppState(initialLoggedIn: true);
      appState.setLanguage(AppLanguage.english);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: InvoiceManagementScreen(appState: appState),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final header = tester.widget<ModulePageHeader>(find.byType(ModulePageHeader));
      expect(header.eyebrow, isEmpty);
      expect(header.subtitle, isEmpty);
      expect(header.showEyebrow, isFalse);

      expect(find.text('All Invoices'), findsWidgets);
      expect(find.text('Waiting Pay'), findsOneWidget);
      expect(find.text('Overdue'), findsWidgets);
      expect(find.text('Paid'), findsWidgets);
      expect(find.text('New Invoice'), findsOneWidget);
      expect(find.textContaining('POS'), findsNothing);

      // Switch to Swahili
      appState.setLanguage(AppLanguage.swahili);
      await tester.pumpAndSettle();

      expect(find.text('Ankara Zote'), findsWidgets);
      expect(
        find.descendant(
          of: find.byType(MagiqueInteractiveKpiStrip),
          matching: find.text('Zinasubiri'),
        ),
        findsOneWidget,
      );
      expect(find.text('Zimechelewa'), findsWidgets);
      expect(find.text('Zimelipwa'), findsWidgets);
      expect(find.text('Ankara Mpya'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
