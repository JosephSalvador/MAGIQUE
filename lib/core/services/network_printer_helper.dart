// Conditional export for Raw TCP Socket network printing (Native vs Web)
export 'network_printer_native.dart' if (dart.library.html) 'network_printer_stub.dart';
