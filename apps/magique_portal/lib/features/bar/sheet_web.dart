import 'dart:js_interop';
import 'dart:typed_data';
import 'package:web/web.dart' as web;

void downloadTemplate() {
  (web.HTMLAnchorElement()
        ..href = '/Magique-Products.xlsx'
        ..download = 'Magique-Products.xlsx')
      .click();
}

void pickSheet(void Function(Uint8List) read, void Function() fail) {
  final picker = web.HTMLInputElement()
    ..type = 'file'
    ..accept = '.xlsx';
  picker.onChange.first.then((_) async {
    try {
      final file = picker.files?.item(0);
      if (file == null) return;
      if (file.size > 2000000) {
        fail();
        return;
      }
      read((await file.arrayBuffer().toDart).toDart.asUint8List());
    } catch (_) {
      fail();
    }
  });
  picker.click();
}
