import 'network_printer_helper.dart';

class NetworkPrinterService {
  /// Sends raw ZPL, TSPL, or ESC/POS payload directly to a thermal printer on the local network (Port 9100).
  /// Perfect for Zebra, Xprinter, TSC, Bixolon, Epson, Rongta, and Honeywell printers on LAN.
  static Future<NetworkPrintResult> printDirectToNetwork({
    required String ipAddress,
    int port = 9100,
    String? rawData,
    List<int>? rawBytes,
    Duration timeout = const Duration(seconds: 4),
  }) async {
    return platformSendRawNetworkPrint(
      ipAddress: ipAddress,
      port: port,
      rawData: rawData,
      rawBytes: rawBytes,
      timeout: timeout,
    );
  }

  /// Tests if a thermal printer is reachable on the given IP and port.
  static Future<bool> testConnection({
    required String ipAddress,
    int port = 9100,
    Duration timeout = const Duration(seconds: 2),
  }) async {
    return platformTestPrinterConnection(
      ipAddress: ipAddress,
      port: port,
      timeout: timeout,
    );
  }
}
