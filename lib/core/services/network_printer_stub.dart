class NetworkPrintResult {
  final bool isSuccess;
  final String message;
  final int bytesSent;

  const NetworkPrintResult({
    required this.isSuccess,
    required this.message,
    this.bytesSent = 0,
  });
}

class LocalPrinterInfo {
  final String name;
  final String connectionTarget;
  final String connectionType;
  final String deviceKind;
  final String portName;
  final String driverName;
  final bool isDefault;
  final String status;

  const LocalPrinterInfo({
    required this.name,
    required this.connectionTarget,
    required this.connectionType,
    this.deviceKind = 'Printer',
    this.portName = '',
    this.driverName = '',
    this.isDefault = false,
    this.status = 'Ready',
  });

  bool supportsDeviceType(String requestedType) {
    switch (requestedType) {
      case 'BarcodeScanner':
        return deviceKind == 'BarcodeScanner';
      case 'LabelPrinter':
      case 'ReceiptPrinter':
        return deviceKind == 'ReceiptPrinter' ||
            deviceKind == 'LabelPrinter' ||
            deviceKind == 'Printer' ||
            deviceKind == 'SerialPort';
      case 'CashDrawer':
        return deviceKind == 'ReceiptPrinter' ||
            deviceKind == 'Printer' ||
            deviceKind == 'SerialPort';
      case 'PosTerminal':
        return deviceKind == 'SerialPort' || deviceKind == 'ReceiptPrinter';
      default:
        return true;
    }
  }

  int priorityForDeviceType(String requestedType) {
    if (deviceKind == requestedType) return 0;
    if (requestedType == 'CashDrawer' && deviceKind == 'ReceiptPrinter') return 1;
    if (deviceKind == 'Printer') return 2;
    if (deviceKind == 'SerialPort') return 3;
    return 4;
  }

  String get suggestedProtocol {
    if (deviceKind == 'BarcodeScanner') return 'HidKeyboard';
    if (deviceKind == 'LabelPrinter') return 'Tspl';
    return 'EscPos';
  }
}

/// Web / Headless Stub implementation.
/// Browser sandboxes prevent raw TCP socket access to port 9100.
Future<NetworkPrintResult> platformSendRawNetworkPrint({
  required String ipAddress,
  int port = 9100,
  String? rawData,
  List<int>? rawBytes,
  Duration timeout = const Duration(seconds: 4),
}) async {
  return const NetworkPrintResult(
    isSuccess: false,
    message: 'Direct TCP socket printing requires native desktop/mobile app. For Web, use USB/Driver or Download Raw File.',
  );
}

Future<bool> platformTestPrinterConnection({
  required String ipAddress,
  int port = 9100,
  Duration timeout = const Duration(seconds: 2),
}) async {
  return false;
}

Future<List<LocalPrinterInfo>> platformDiscoverLocalPrinters() async {
  return const [];
}
