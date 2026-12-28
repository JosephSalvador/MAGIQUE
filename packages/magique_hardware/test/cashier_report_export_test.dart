import 'dart:convert';
import 'package:archive/archive.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_hardware/services/bar_bill.dart';
import 'package:magique_hardware/services/report_workbook.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('summary and detailed cashier PDFs use A4 and exact 80 mm thermal paper',
      () async {
    for (final detailed in [false, true]) {
      final headers =
          detailed ? ['Time', 'Waiter', 'Method', 'TSh'] : ['Method', 'TSh'];
      final rows = detailed
          ? [
              ['2026-12-27', 'Asha', 'Cash', '300,000'],
              ['2026-12-27', 'Asha', 'M-Pesa', '120,000']
            ]
          : [
              ['Cash', '300,000'],
              ['M-Pesa', '120,000']
            ];
      for (final thermal in [false, true]) {
        final bytes = await BarBill.reportPdf(
            'Cashier collections', headers, rows,
            thermal: thermal, paperWidthMm: 80);
        final content = latin1.decode(bytes);
        expect(content, startsWith('%PDF'));
        final box =
            RegExp(r'/MediaBox\s*\[\s*0\s+0\s+([\d.]+)').firstMatch(content);
        expect(box, isNotNull);
        expect(double.parse(box!.group(1)!),
            closeTo(thermal ? 80 * 72 / 25.4 : 595.28, .1));
      }
    }
  });
  test('Excel cashier report contains selected columns, rows and embedded logo',
      () async {
    final logo =
        await rootBundle.load('packages/magique_hardware/assets/lounge.png');
    final bytes = reportWorkbook([
      ['Cashier collections', 'Detailed'],
      ['Waiter', 'Method', 'TSh'],
      ['Asha', 'M-Pesa', '120000']
    ], logo.buffer.asUint8List());
    final archive = ZipDecoder().decodeBytes(bytes);
    final sheet = archive.findFile('xl/worksheets/sheet1.xml');
    expect(sheet, isNotNull);
    final xml = utf8.decode(sheet!.content as List<int>);
    expect(xml, contains('Asha'));
    expect(xml, contains('M-Pesa'));
    expect(xml, contains('120000'));
    expect(archive.findFile('xl/media/logo.png'), isNotNull);
  });
}
