import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_client/client_login_screen.dart';
import 'package:magique_client/client_shell.dart';
import 'package:magique_client/main.dart';
import 'package:magique_core/core/models/invoice_models.dart';
import 'package:magique_core/magique_core.dart' hide InvoiceLineItem;
import 'package:magique_ui/magique_ui.dart';

void main() {
  group('Magique Client Portal App Tests', () {
    testWidgets('Unauthenticated launch lands on ClientLoginScreen without internal PIN and supports EN/SW', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final slice = ClientPortalSlice();
      addTearDown(slice.dispose);

      await tester.pumpWidget(MagiqueClientApp(initialSlice: slice));
      await tester.pumpAndSettle();

      final ctx = tester.element(find.byType(ClientLoginScreen));
      expect(MagiqueL10n.of(ctx)?.localeName, 'sw');
      expect(find.byType(ClientLoginScreen), findsOneWidget);
      expect(find.byType(ClientShell), findsNothing);
      expect(find.text('Ingia Mteja'), findsOneWidget);
      expect(find.text('Ingia'), findsOneWidget);
      expect(find.byIcon(Icons.dialpad_rounded), findsNothing);

      await tester.tap(find.text('EN'));
      await tester.pumpAndSettle();
      expect(find.text('MAGIQUE CLIENT PORTAL'), findsOneWidget);
      expect(find.text('Client Sign In'), findsOneWidget);

      final signInFinder = find.widgetWithText(ElevatedButton, 'Sign In');
      expect(signInFinder, findsOneWidget);
      expect(tester.getSize(signInFinder).height, greaterThanOrEqualTo(48));
      expect(tester.takeException(), isNull);
    });

    testWidgets('Internal staff accounts are blocked from ClientShell with simplified message', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final slice = ClientPortalSlice()
        ..setAuthenticatedUser({'userType': 'Employee', 'email': 'staff@magique.co.tz'});
      addTearDown(slice.dispose);

      await tester.pumpWidget(MagiqueClientApp(initialSlice: slice, initialSwahili: false));
      await tester.pumpAndSettle();

      expect(find.byType(ClientShell), findsNothing);
      expect(find.text('Staff Account'), findsOneWidget);
      expect(find.text('Use Staff Portal'), findsOneWidget);
      expect(tester.getSize(find.widgetWithText(ElevatedButton, 'Sign Out')).height, greaterThanOrEqualTo(48));
    });

    testWidgets('ClientPortal user views traffic-light settlement states, filters, and Statement on Mobile & Desktop', (tester) async {
      final profile = const ClientProfile(
        id: 'clt-1',
        name: 'Vodacom Tanzania PLC',
        tinNumber: '100-482-911',
        billingAddress: 'Mlimani City Tower, Dar es Salaam',
      );
      final paidInv = Invoice(
        id: 'inv-paid',
        invoiceNumber: 'INV-2026-0040',
        businessUnitId: 'bu-1',
        businessUnitName: 'Magique Media & Film Studios Ltd',
        registeredClient: profile,
        documentType: DocumentType.taxInvoice,
        status: InvoiceStatus.paid,
        issueDate: DateTime(2026, 10, 1),
        dueDate: DateTime(2026, 10, 31),
        items: const [
          InvoiceLineItem(id: 'li-0', description: 'Audio Package', quantity: 1, unitPrice: 1000000),
        ],
        payments: [
          PaymentRecord(
            id: 'pay-1',
            invoiceId: 'inv-paid',
            amount: 1180000,
            date: DateTime(2026, 10, 15),
            paymentMethod: 'Bank Transfer',
          ),
        ],
      );
      final partialInv = Invoice(
        id: 'inv-partial',
        invoiceNumber: 'INV-2026-0041',
        businessUnitId: 'bu-1',
        businessUnitName: 'Magique Media & Film Studios Ltd',
        registeredClient: profile,
        documentType: DocumentType.taxInvoice,
        status: InvoiceStatus.partiallyPaid,
        issueDate: DateTime(2026, 11, 1),
        dueDate: DateTime(2027, 1, 15),
        items: const [
          InvoiceLineItem(id: 'li-1', description: 'Live Event Production', quantity: 1, unitPrice: 2000000),
        ],
        payments: [
          PaymentRecord(
            id: 'pay-2',
            invoiceId: 'inv-partial',
            amount: 1000000,
            date: DateTime(2026, 11, 10),
            paymentMethod: 'Bank Transfer',
          ),
        ],
      );
      final overdueInv = Invoice(
        id: 'inv-overdue',
        invoiceNumber: 'INV-2026-0035',
        businessUnitId: 'bu-1',
        businessUnitName: 'Magique Media & Film Studios Ltd',
        registeredClient: profile,
        documentType: DocumentType.taxInvoice,
        status: InvoiceStatus.sent,
        issueDate: DateTime(2026, 8, 1),
        dueDate: DateTime(2026, 8, 31),
        items: const [
          InvoiceLineItem(id: 'li-3', description: 'LED Wall Rental', quantity: 1, unitPrice: 800000),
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
        ..setData(profile: profile, invoices: [paidInv, partialInv, overdueInv, proForma]);
      addTearDown(slice.dispose);

      // 1. Mobile viewport
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(MagiqueClientApp(initialSlice: slice, initialSwahili: false));
      await tester.pumpAndSettle();

      expect(find.byType(ClientShell), findsOneWidget);
      expect(find.text('Vodacom Tanzania PLC'), findsWidgets);
      expect(find.text('Account Settlement Progress'), findsNothing);
      expect(find.text('INV-2026-0040'), findsOneWidget);
      expect(find.text('INV-2026-0041'), findsOneWidget);
      expect(find.text('INV-2026-0035'), findsOneWidget);
      expect(find.text('PF-2026-0099'), findsOneWidget);

      // Traffic-light badge colors: Paid = green, Partial = amber, Overdue = red
      final paidBadges = tester.widgetList<MagiqueStatusBadge>(find.byType(MagiqueStatusBadge));
      expect(
        paidBadges.any((b) => b.status == 'Paid' && b.color == AppColors.successGreen),
        isTrue,
      );
      expect(
        paidBadges.any((b) => b.status == 'Partial' && b.color == AppColors.warningAmber),
        isTrue,
      );
      expect(
        paidBadges.any((b) => b.status == 'Overdue' && b.color == AppColors.dangerRed),
        isTrue,
      );

      // Large >= 48px tap targets on filter chips and Download PDF button
      expect(tester.getSize(find.text('Quotes')).height, lessThan(48));
      final quotesChipInk = find.ancestor(of: find.text('Quotes'), matching: find.byType(InkWell)).first;
      expect(tester.getSize(quotesChipInk).height, greaterThanOrEqualTo(48));
      expect(
        tester.getSize(find.widgetWithText(OutlinedButton, 'Download PDF').first).height,
        greaterThanOrEqualTo(48),
      );

      await tester.tap(find.text('Quotes'));
      await tester.pumpAndSettle();
      expect(find.text('INV-2026-0041'), findsNothing);
      expect(find.text('PF-2026-0099'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Filter to Overdue when no invoices match? Use empty slice to verify empty state + Show All
      slice.setData(profile: profile, invoices: [paidInv, proForma]);
      await tester.pumpAndSettle();
      await tester.tap(find.ancestor(of: find.text('Overdue'), matching: find.byType(InkWell)).last);
      await tester.pumpAndSettle();
      expect(find.text('No Invoices'), findsOneWidget);
      expect(find.text('Show All'), findsOneWidget);
      expect(tester.getSize(find.widgetWithText(OutlinedButton, 'Show All')).height, greaterThanOrEqualTo(48));

      await tester.tap(find.text('Show All'));
      await tester.pumpAndSettle();
      expect(find.text('INV-2026-0040'), findsOneWidget);

      // 2. Desktop Web viewport + Statement tab
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Statement'));
      await tester.pumpAndSettle();
      expect(find.text('Statement'), findsWidgets);
      expect(find.text('No entries'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Swahili mode & localizedError display bilingual labels and traffic-light error banner', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final profile = const ClientProfile(
        id: 'clt-1',
        name: 'Azam Media Ltd',
        tinNumber: '101-222-333',
        billingAddress: 'Dar es Salaam',
      );
      final paidInv = Invoice(
        id: 'inv-1',
        invoiceNumber: 'INV-2026-0100',
        businessUnitId: 'bu-1',
        businessUnitName: 'Magique Media & Film Studios Ltd',
        registeredClient: profile,
        documentType: DocumentType.taxInvoice,
        status: InvoiceStatus.paid,
        issueDate: DateTime(2026, 11, 1),
        dueDate: DateTime(2026, 11, 30),
        items: const [
          InvoiceLineItem(id: 'li-1', description: 'Camera Rig', quantity: 1, unitPrice: 500000),
        ],
        payments: [
          PaymentRecord(
            id: 'p-1',
            invoiceId: 'inv-1',
            amount: 590000,
            date: DateTime(2026, 11, 5),
            paymentMethod: 'M-Pesa',
          ),
        ],
      );

      final slice = ClientPortalSlice()
        ..setAuthenticatedUser({'userType': 'ClientPortal', 'email': 'ap@azam.co.tz'})
        ..setData(
          profile: profile,
          invoices: [paidInv],
          errorKey: ClientPortalErrorKey.networkError,
        );
      addTearDown(slice.dispose);

      await tester.pumpWidget(MagiqueClientApp(initialSlice: slice, initialSwahili: true));
      await tester.pumpAndSettle();

      expect(find.text('Tatizo la mtandao'), findsOneWidget);
      expect(find.text('Ankara'), findsWidgets);
      expect(find.text('Nukuu'), findsOneWidget);
      expect(find.text('Taarifa'), findsOneWidget);
      expect(find.text('Pakua PDF'), findsOneWidget);
      expect(find.text('Imelipwa'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });
}
