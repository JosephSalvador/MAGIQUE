// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:async';
import 'dart:convert';
import 'dart:html' as html;
import 'dart:typed_data';
import 'slip_file_picker.dart';

Future<PickedSlipFile?> pickSupplierSlipFileImpl() {
  final completer = Completer<PickedSlipFile?>();
  final input = html.FileUploadInputElement()..accept = 'image/*,.pdf';
  input.onChange.listen((_) {
    final files = input.files;
    if (files == null || files.isEmpty) {
      if (!completer.isCompleted) completer.complete(null);
      return;
    }
    final file = files.first;
    final reader = html.FileReader();
    reader.readAsArrayBuffer(file);
    reader.onLoadEnd.listen((_) {
      final result = reader.result;
      if (result is Uint8List) {
        final mime = file.type.isNotEmpty ? file.type : 'application/octet-stream';
        final dataUrl = 'data:$mime;base64,${base64Encode(result)}';
        if (!completer.isCompleted) {
          completer.complete(PickedSlipFile(fileName: file.name, dataUrl: dataUrl));
        }
      } else if (!completer.isCompleted) {
        completer.complete(null);
      }
    });
  });
  input.click();
  return completer.future;
}
