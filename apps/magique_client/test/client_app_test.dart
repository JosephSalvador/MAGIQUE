import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_client/client_login_screen.dart';
import 'package:magique_client/client_shell.dart';
import 'package:magique_client/main.dart';
import 'package:magique_core/core/models/invoice_models.dart';
import 'package:magique_core/magique_core.dart' hide InvoiceLineItem;

void main() {
  group('Magique Client Portal App Tests', () {
    testWidgets('Unauthenticated launch lands on ClientLoginScreen without internal PIN', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final slice = ClientPortalSlice();
      addTearDown(slice.dispose);

      await tester.pumpWidget(MagiqueClientApp(initialSlice: slice));
      await tester.pumpAndSettle();

      expect(find.byType(ClientLoginScreen), findsOneWidget);
      expect(find.byType(ClientShell), findsNothing);
      expect(find.text('MAGIQUE CLIENT PORTAL'), findsOneWidget);
      expect(find.byIcon(Icons.dialpad_rounded), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Internal staff accounts are blocked from ClientShell', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final slice = ClientPortalSlice()
        ..setAuthenticatedUser({'userType': 'Employee', 'email': 'staff@magique.co.tz'});
      addTearDown(slice.dispose);

      await tester.pumpWidget(MagiqueClientApp(initialSlice: slice));
      await tester.pumpAndSettle();

      expect(find.byType(ClientShell), findsNothing);
      expect(find.text('Internal Staff Account Detected'), findsOneWidget);
    });

    testWidgets('ClientPortal user views KYC, filters invoices, and opens Statement cleanly on Mobile & Desktop', (tester) async {
      final profile = const ClientProfile(
        id: 'clt-1',
        name: 'Vodacom Tanzania PLC',
        tinNumber: '100-482-911',
        billingAddress: 'Mlimani City Tower, Dar es Salaam',
      );
      final taxInv = Invoice(
        id: 'inv-1',
        invoiceNumber: 'INV-2026-0041',
        businessUnitId: 'bu-1',
        businessUnitName: 'Magique Media & Film Studios Ltd',
        registeredClient: profile,
        documentType: DocumentType.taxInvoice,
        status: InvoiceStatus.sent,
        issueDate: DateTime(2026, 11, 1),
        dueDate: DateTime(2027, 1, 15),
        items: const [
          InvoiceLineItem(id: 'li-1', description: 'Live Event Production', quantity: 1, unitPrice: 2000000),
        ],
      );
      final proForma = Invoice(
        id: 'inv-2',
        invoiceNumber: 'PF-2026-0099',
        businessUnitId: 'bu-1',
        businessUnitName: 'Magique Media & Film Studios Ltd',
        registeredClient: profile,
        documentType: DocumentType.proForma,
        status: InvoiceStatus.proForma,
        issueDate: DateTime(2026, 11, 20),
        dueDate: DateTime(2026, 12, 20),
        items: const [
          InvoiceLineItem(id: 'li-2', description: 'Stage Lighting Package', quantity: 1, unitPrice: 500000),
        ],
      );

      final slice = ClientPortalSlice()
        ..setAuthenticatedUser({'userType': 'ClientPortal', 'email': 'ap@vodacom.co.tz'})
        ..setData(profile: profile, invoices: [taxInv, proForma]);
      addTearDown(slice.dispose);

      // 1. Mobile viewport
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(MagiqueClientApp(initialSlice: slice));
      await tester.pumpAndSettle();

      expect(find.byType(ClientShell), findsOneWidget);
      expect(find.text('Vodacom Tanzania PLC'), findsWidgets);
      expect(find.text('Account Settlement Progress'), findsOneWidget);
      expect(find.text('INV-2026-0041'), findsOneWidget);
      expect(find.text('PF-2026-0099'), findsOneWidget);

      await tester.tap(find.text('Pro-Forma & Quotes'));
      await tester.pumpAndSettle();
      expect(find.text('INV-2026-0041'), findsNothing);
      expect(find.text('PF-2026-0099'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Overdue'));
      await tester.pumpAndSettle();
      expect(find.text('No Matching Invoices'), findsOneWidget);
      expect(find.text('Show All'), findsOneWidget);

      // 2. Desktop Web viewport + Statement tab
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Statement'));
      await tester.pumpAndSettle();
      expect(find.text('Account Statement Summary'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
