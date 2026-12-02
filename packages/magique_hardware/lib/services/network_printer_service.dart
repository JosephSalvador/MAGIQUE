import 'package:flutter/foundation.dart';
import 'esc_pos_receipt_service.dart';
import 'network_printer_helper.dart';

export 'network_printer_helper.dart' show NetworkPrintResult, LocalPrinterInfo;

class NetworkPrinterService {
  /// Optional override used strictly in automated widget/unit tests.
  @visibleForTesting
  static Future<List<LocalPrinterInfo>> Function()? testDiscoveryOverride;

  /// Sends raw ZPL, TSPL, or ESC/POS payload directly to a thermal printer
  /// via Windows Spooler (`printer:<name>`), Serial COM (`COM3`), or TCP LAN (`192.168.1.50:9100`).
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

  /// Tests if a thermal printer is reachable on Windows Spooler, Serial COM, or TCP port.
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

  /// Discovers all hardware devices installed/attached to this computer
  /// (Windows printers, Serial COM ports, and USB/Bluetooth HID barcode scanners).
  static Future<List<LocalPrinterInfo>> discoverLocalPrinters() async {
    if (testDiscoveryOverride != null) {
      return testDiscoveryOverride!();
    }
    return platformDiscoverLocalPrinters();
  }

  /// Filters and sorts discovered computer devices matching a specific device kind.
  static List<LocalPrinterInfo> filterForDeviceType(
    List<LocalPrinterInfo> allDevices,
    String deviceType,
  ) {
    final matching = allDevices.where((d) => d.supportsDeviceType(deviceType)).toList();
    matching.sort((a, b) {
      final p = a.priorityForDeviceType(deviceType).compareTo(b.priorityForDeviceType(deviceType));
      if (p != 0) return p;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return matching;
  }

  /// Sends an ESC/POS cash drawer kick pulse to an RJ11/RJ12 drawer attached to a receipt printer.
  static Future<NetworkPrintResult> kickCashDrawer({
    required String target,
    int port = 9100,
    bool pin5 = false,
  }) async {
    return platformSendRawNetworkPrint(
      ipAddress: target,
      port: port,
      rawBytes: EscPosReceiptService.buildCashDrawerKickBytes(pin5: pin5),
    );
  }
}
