import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_hardware/services/bar_bill.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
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
