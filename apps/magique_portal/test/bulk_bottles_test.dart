import 'package:flutter_test/flutter_test.dart';
import 'package:magique_portal/features/bar/bulk_bottles.dart';

void main() {
  test('Excel and comma rows', () {
    final rows = parseBottles(
        'Code,Name,Category,ml,Sale price,Cost\nB1\tBeer A\tBeer\t500\t4000\t2300\r\nB2,Beer B,Beer,330,3000,2100',
        true);
    expect(rows.length, 2);
    expect(rows.first['priceTzs'], 4000);
  });
  test('reject duplicates, bad prices and oversized input', () {
    for (final input in [
      'A,a,b,500,500,1\na,x,b,500,500,1',
      'A,a,b,500,0,1',
      List.generate(51, (i) => 'B$i,a,b,500,500,1').join('\n')
    ]) {
      expect(() => parseBottles(input, false), throwsFormatException);
    }
  });
}
