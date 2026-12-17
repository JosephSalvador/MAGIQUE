import 'slip_file_picker_stub.dart'
    if (dart.library.html) 'slip_file_picker_web.dart'
    if (dart.library.io) 'slip_file_picker_io.dart';

class PickedSlipFile {
  final String fileName;
  final String dataUrl;

  const PickedSlipFile({required this.fileName, required this.dataUrl});
}

Future<PickedSlipFile?> pickSupplierSlipFile() => pickSupplierSlipFileImpl();
