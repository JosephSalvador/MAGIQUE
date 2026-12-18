import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_portal/features/bar/product_sheet.dart';
import 'package:magique_portal/features/bar/bulk_bottles.dart';

void main() {
  test('Read completed template without codes', () {
    final items = parseBottles(
        readSheet(File('test/mixed.xlsx').readAsBytesSync()), false);
    expect(items.length, 5);
    expect(items[1]['totPrice'], 3500);
    expect(items[2]['type'], 'Portion');
    expect(items[3]['type'], 'Service');
    expect(items.first.containsKey('code'), false);
    expect(items.first['returnBottle'], true);
  });
  test('Reject missing tot quantities', () {
    expect(() => parseBottles('Spirit,Whisky,Tot,BTL,60000,42000', true),
        throwsFormatException);
  });
}
