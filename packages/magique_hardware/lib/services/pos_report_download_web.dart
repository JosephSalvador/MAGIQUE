import 'dart:typed_data';
import 'package:web/web.dart' as web;

Future<void> downloadReport(Uint8List bytes, String name, String mimeType) async {
  final anchor = web.HTMLAnchorElement()
    ..href = Uri.dataFromBytes(bytes, mimeType: mimeType).toString()
    ..download = name;
  anchor.click();
}
