import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

const columns = [
  'Name',
  'Category',
  'Type',
  'Unit',
  'Sale TZS',
  'Cost TZS',
  'ml',
  'Units per pack',
  'Tots per bottle',
  'Tot TZS',
  'Return bottle'
];
String readSheet(Uint8List data) {
  final zip = ZipDecoder().decodeBytes(data);
  XmlDocument doc(String path) {
    final file = zip.findFile(path);
    if (file == null || file.size > 3000000) {
      throw const FormatException('Invalid workbook');
    }
    final text = utf8.decode(file.content);
    if (text.contains('<!DOCTYPE')) {
      throw const FormatException('Invalid workbook');
    }
    return XmlDocument.parse(text);
  }

  String value(XmlElement e) =>
      e.findAllElements('t').map((n) => n.innerText).join();
  final shared = zip.findFile('xl/sharedStrings.xml') == null
      ? <String>[]
      : doc('xl/sharedStrings.xml').findAllElements('si').map(value).toList();
  final book = doc('xl/workbook.xml');
  if (book.findAllElements('sheet').first.getAttribute('name') != 'Products') {
    throw const FormatException('Products must be first');
  }
  final lines = <String>[];
  for (final row in doc('xl/worksheets/sheet1.xml').findAllElements('row')) {
    final cells = List.filled(11, '');
    for (final cell in row.findElements('c')) {
      final ref = cell.getAttribute('r')!;
      if (cell.findElements('f').isNotEmpty) {
        throw FormatException('Use values only • $ref');
      }
      final raw = cell.getElement('v')?.innerText ?? '';
      final v = switch (cell.getAttribute('t')) {
        'inlineStr' => value(cell),
        's' => shared[int.parse(raw)],
        _ => raw
      };
      if (v.isEmpty) continue;
      if (!RegExp(r'^[A-K][0-9]+$').hasMatch(ref) ||
          v.contains(RegExp(r'[\t\r\n]'))) {
        throw FormatException('Check $ref');
      }
      cells[ref.codeUnitAt(0) - 65] = v;
    }
    if (cells.any((v) => v.isNotEmpty)) lines.add(cells.join('\t'));
  }
  if (lines.isEmpty || lines.first != columns.join('\t')) {
    throw const FormatException('Use Magique template');
  }
  return lines.join('\n');
}
