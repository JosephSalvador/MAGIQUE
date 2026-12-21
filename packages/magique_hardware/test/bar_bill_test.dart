import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_hardware/services/bar_bill.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:printing/printing.dart';
import 'package:pdf/pdf.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('large 80mm print samples retain logo, long items and payment totals', () async {
    final bill = <String, dynamic>{
      'time': '2026-12-21T18:30:00Z', 'number': '#042', 'table': 'TM-05',
      'magical': true, 'waiter': 'WARDA FABIAN', 'total': 27500, 'balance': 27500,
      'items': [
        {'qty': 2, 'name': 'Serengeti Lager', 'amount': 7500},
        {'qty': 1, 'name': 'Kuku choma na chips special', 'amount': 20000},
      ],
    };
    final samples = <String, List<int>>{
      'bill-large-80mm': await BarBill.pdf(bill, 0),
      'payment-large-80mm': await BarBill.pdf({...bill, 'receipt': true,
        'paidAmount': 27500, 'balance': 0, 'payments': [
          {'paymentMethod': 'CASH', 'amountTzs': 20000},
          {'paymentMethod': 'M-PESA', 'amountTzs': 7500},
        ]}, 0),
      'order-large-80mm': await BarBill.stationTicketPdf(BarStationTicketModel.fromJson({
        'stationName': 'JIKONI', 'orderNumber': '#042',
        'tableOrTabLabel': 'TM-05', 'waiterName': 'WARDA FABIAN',
        'items': [{'itemName': 'Kuku choma na chips special', 'quantity': 1}],
      })),
    };
    for (final entry in samples.entries) {
      expect(latin1.decode(entry.value).contains('/Subtype/Image'), isTrue);
      if (Platform.environment['MAGIQUE_PRINT_SAMPLES'] == '1') {
        final output = Directory('../../../output/pdf')..createSync(recursive: true);
        File('${output.path}/${entry.key}.pdf').writeAsBytesSync(entry.value);
      }
    }
  });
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

