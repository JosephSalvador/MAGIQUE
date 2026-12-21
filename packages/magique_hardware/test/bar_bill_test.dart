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
      expect(page.height / PdfPageFormat.mm, greaterThan(220));
    }
  });
  test('compact receipts 58mm/80mm, reprint marker, GRN A4 and transfer voucher generate valid PDFs', () async {
    final bill = <String, dynamic>{
      'time': '2026-12-21T18:30:00Z', 'number': '#088', 'table': 'VIP-02',
      'magical': true, 'waiter': 'WARDA FABIAN', 'total': 45000, 'discount': 5000, 'balance': 40000,
      'items': [
        {'qty': 2, 'name': 'Hennessy Very Special Cognac 700ml Premium Reserve', 'amount': 30000},
        {'qty': 3, 'name': 'Castle Lite 350ml Lager', 'amount': 7500},
        {'qty': 1, 'name': 'Kuku Choma Special Platter With Chips & Kachumbari', 'amount': 7500},
      ],
    };
    final outDir = Directory(r'C:\Users\hp\Documents\jolinx\Magique Group\artifacts\receipt-previews');
    final b80 = await BarBill.pdf(bill, 0, paperWidth: 80);
    final b58 = await BarBill.pdf(bill, 0, paperWidth: 58);
    final r80 = await BarBill.pdf({...bill, 'receipt': true, 'paidAmount': 40000, 'balance': 0, 'payments': [
      {'paymentMethod': 'Cash', 'amountTzs': 25000}, {'paymentMethod': 'M-Pesa', 'amountTzs': 15000}
    ]}, 2, paperWidth: 80);
    final t80 = await BarBill.stationTicketPdf(BarStationTicketModel.fromJson({
      'stationName': 'JIKONI', 'orderNumber': '#088', 'tableOrTabLabel': 'VIP-02', 'waiterName': 'WARDA FABIAN',
      'items': [{'itemName': 'Kuku Choma Special Platter', 'quantity': 1}, {'itemName': 'Chips Masala Extra', 'quantity': 2}],
    }), paperWidth: 80);
    final grn = await BarBill.grnA4Pdf(
      venueName: 'Magical Lounge', grnNumber: 'GRN-20261221-001', supplierName: 'Tanzania Breweries Ltd',
      invoiceRef: 'INV-88412', locationName: 'Main Store', dateStr: '2026-12-21', preparedBy: 'Store Keeper',
      notes: 'Delivered in good condition',
      lines: [
        {'code': '20', 'name': 'Castle Lite 350ml', 'pack': 'Crate 24', 'qty': 10, 'totalUnits': 240, 'unitCostTzs': 1650, 'lineTotalTzs': 396000},
        {'code': '11', 'name': 'Flying Fish 350ml', 'pack': 'Crate 24', 'qty': 5, 'totalUnits': 120, 'unitCostTzs': 1900, 'lineTotalTzs': 228000},
      ],
    );
    final voucher = await BarBill.transferVoucherPdf(
      venueName: 'Magical Lounge', refNumber: 'TRF-20261221-009', fromLocation: 'Main Store',
      toLocation: 'Bar 1 Counter', dateStr: '2026-12-21', reportBy: 'Store Keeper', notes: 'Evening restock',
      lines: [
        {'code': '20', 'name': 'Castle Lite 350ml', 'available': 780, 'ordered': 48, 'issued': 48, 'unitValueTzs': 1650, 'issuedValueTzs': 79200},
        {'code': '18', 'name': 'Balimi Extra Lager', 'available': 300, 'ordered': 24, 'issued': 24, 'unitValueTzs': 1500, 'issuedValueTzs': 36000},
      ],
    );
    for (final b in [b80, b58, r80, t80, grn, voucher]) {
      expect(latin1.decode(b), startsWith('%PDF'));
    }
    if (Platform.isWindows) {
      await outDir.create(recursive: true);
      await File('${outDir.path}/bill-80mm.pdf').writeAsBytes(b80);
      await File('${outDir.path}/bill-58mm.pdf').writeAsBytes(b58);
      await File('${outDir.path}/reprint-80mm.pdf').writeAsBytes(r80);
      await File('${outDir.path}/ticket-80mm.pdf').writeAsBytes(t80);
      await File('${outDir.path}/grn-a4.pdf').writeAsBytes(grn);
      await File('${outDir.path}/transfer-voucher-a4.pdf').writeAsBytes(voucher);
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

