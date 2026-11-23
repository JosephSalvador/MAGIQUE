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
