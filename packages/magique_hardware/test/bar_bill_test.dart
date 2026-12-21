import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_hardware/services/bar_bill.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:printing/printing.dart';
import 'package:pdf/pdf.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('printer binding resolves URL or a unique name without choosing another station', () {
    final printers = [const Printer(url: 'printer://main', name: 'Counter Printer'),
      const Printer(url: 'printer://kitchen', name: 'Kitchen Printer')];
    expect(BarBill.findPrinter(printers, ' PRINTER://MAIN ')?.name, 'Counter Printer');
    expect(BarBill.findPrinter(printers, 'counter printer')?.url, 'printer://main');
    expect(BarBill.findPrinter(printers, 'Removed printer'), isNull);
    expect(BarBill.findPrinter(printers, null), isNull);
    expect(BarBill.findPrinter([const Printer(url: 'a', name: 'Same'),
      const Printer(url: 'b', name: 'Same')], 'Same'), isNull);
  });
  test('order ticket measures wrapped names and many lines at 80mm and 58mm', () async {
    for (final width in [80, 58]) {
      final ticket = BarStationTicketModel.fromJson({
        'stationName': 'Kitchen and Main Counter', 'orderNumber': 'MG-211226-001',
        'tableOrTabLabel': 'VIP Table 100', 'waiterName': 'Waiter With A Long Full Name',
        'items': List.generate(40, (i) => {'itemName': 'Special chicken with vegetables and extra sauce ' * 3, 'quantity': 2}),
      });
      late PdfPageFormat page;
      final bytes = await BarBill.stationTicketPdf(ticket, paperWidth: width, measured: (p) => page = p);
      expect(latin1.decode(bytes), startsWith('%PDF'));
      expect(page.width / PdfPageFormat.mm, closeTo(width, .01));
      expect(page.height.isFinite, isTrue);
      expect(page.height / PdfPageFormat.mm, greaterThan(500));
    }
  });
  test('table bill renders without optional sequence or balance', () async {
    final bytes = await BarBill.pdf({'time': '2026-12-18T18:30:00Z',
      'number': 'B-1', 'items': [{'qty': 1, 'name': 'Chips', 'amount': 5000}], 'total': 5000}, 0);
    expect(latin1.decode(bytes), startsWith('%PDF'));
  });
  test('80mm customer bill, paid and copy render for the Windows spooler',
      () async {
    expect(BarBill.money(12500), '12,500');
    for (final count in [1, 25]) {
      final bytes = await BarBill.pdf({
        'time': '2026-12-18T18:30:00Z',
        'number': 'MG-181226-024',
        'table': '05',
        'magical': true,
        'waiter': 'Warda',
        'total': count * 2500,
        'balance': count * 2500,
        'sequence': count,
        'paid': count > 1,
        'items': List.generate(
            count, (i) => {'qty': 1, 'name': 'Serengeti', 'amount': 2500})
      }, count == 1 ? 0 : 2);
      final source = latin1.decode(bytes);
      expect(source, startsWith('%PDF'));
      expect(source, contains('/MediaBox'));
      expect(source, isNot(contains('Infinity')));
    }
  });
}
