import 'dart:convert';
import 'dart:io';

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
  final String connectionType; // WindowsSpooler | SerialCom | UsbHid | Bluetooth
  final String deviceKind; // ReceiptPrinter | LabelPrinter | BarcodeScanner | Printer | SerialPort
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

  /// Returns true when this detected computer device is compatible with the requested hardware kind.
  bool supportsDeviceType(String requestedType) {
    switch (requestedType) {
      case 'BarcodeScanner':
        return deviceKind == 'BarcodeScanner';
      case 'LabelPrinter':
        return deviceKind == 'LabelPrinter' ||
            deviceKind == 'ReceiptPrinter' ||
            deviceKind == 'Printer' ||
            deviceKind == 'SerialPort';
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

  /// Higher priority sorts matching hardware first in dropdowns.
  int priorityForDeviceType(String requestedType) {
    if (deviceKind == requestedType) return 0;
    if (requestedType == 'CashDrawer' && deviceKind == 'ReceiptPrinter') return 1;
    if (deviceKind == 'Printer') return 2;
    if (deviceKind == 'SerialPort') return 3;
    return 4;
  }

  String get suggestedProtocol {
    if (deviceKind == 'BarcodeScanner') return 'HidKeyboard';
    if (deviceKind == 'LabelPrinter') {
      final lower = '$name $driverName'.toLowerCase();
      if (lower.contains('zebra') || lower.contains('zdesigner') || lower.contains('zpl')) {
        return 'Zpl';
      }
      return 'Tspl';
    }
    return 'EscPos';
  }
}

final RegExp _strictComPortRegex = RegExp(r'^COM([1-9][0-9]{0,2})$');
final RegExp _safePrinterNameRegex = RegExp(r'^[a-zA-Z0-9 _\-().\\/:]{1,128}$');

bool isValidPrinterName(String name) => _safePrinterNameRegex.hasMatch(name.trim());
bool isValidComPort(String port) => _strictComPortRegex.hasMatch(port.trim().toUpperCase());

/// Native implementation supporting:
/// 1. Direct Windows Print Spooler raw printing (MHT-P18L Label Printer, KD582, etc.)
/// 2. Direct Serial COM Port connection (COM1 - COM256 for Bluetooth SPP / USB Virtual COM).
/// 3. Direct TCP Socket connection (Port 9100 / JetDirect / Zebra Net on LAN/Wi-Fi).
///
/// Security: Printer names, COM ports, and payloads are validated and passed via
/// process environment variables (never string-interpolated into PowerShell commands)
/// to eliminate OS command injection risks.
Future<NetworkPrintResult> platformSendRawNetworkPrint({
  required String ipAddress,
  int port = 9100,
  String? rawData,
  List<int>? rawBytes,
  Duration timeout = const Duration(seconds: 4),
}) async {
  final target = ipAddress.trim();
  if (target.isEmpty) {
    return const NetworkPrintResult(isSuccess: false, message: 'Printer target cannot be empty.');
  }

  final List<int> payload = rawBytes ?? (rawData != null ? utf8.encode(rawData) : <int>[]);

  // 1. Check if target is a Windows installed printer name (or starts with "printer:")
  if (Platform.isWindows &&
      (target.toLowerCase().startsWith('printer:') ||
          target.toLowerCase().contains('printer') ||
          target.toLowerCase().contains('mht') ||
          target.toLowerCase().contains('pos') ||
          target.toLowerCase().contains('zebra'))) {
    final printerName = target.toLowerCase().startsWith('printer:')
        ? target.substring(8).trim()
        : target;

    if (!isValidPrinterName(printerName)) {
      return const NetworkPrintResult(
        isSuccess: false,
        message: 'Invalid printer name: contains disallowed characters.',
      );
    }

    try {
      const script = r'''
$printerName = $env:MAGIQUE_PRINTER_NAME
$payloadB64 = $env:MAGIQUE_PAYLOAD_B64
$code = @"
using System;
using System.IO;
using System.Runtime.InteropServices;
public class RawPrinterHelper {
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Ansi)]
    public class DOCINFOA {
        [MarshalAs(UnmanagedType.LPStr)] public string pDocName;
        [MarshalAs(UnmanagedType.LPStr)] public string pOutputFile;
        [MarshalAs(UnmanagedType.LPStr)] public string pDataType;
    }
    [DllImport("winspool.Drv", EntryPoint = "OpenPrinterA", SetLastError = true, CharSet = CharSet.Ansi, ExactSpelling = true, CallingConvention = CallingConvention.StdCall)]
    public static extern bool OpenPrinter([MarshalAs(UnmanagedType.LPStr)] string szPrinter, out IntPtr hPrinter, IntPtr pd);
    [DllImport("winspool.Drv", EntryPoint = "ClosePrinter", SetLastError = true, ExactSpelling = true, CallingConvention = CallingConvention.StdCall)]
    public static extern bool ClosePrinter(IntPtr hPrinter);
    [DllImport("winspool.Drv", EntryPoint = "StartDocPrinterA", SetLastError = true, CharSet = CharSet.Ansi, ExactSpelling = true, CallingConvention = CallingConvention.StdCall)]
    public static extern bool StartDocPrinter(IntPtr hPrinter, Int32 level, [In, MarshalAs(UnmanagedType.LPStruct)] DOCINFOA di);
    [DllImport("winspool.Drv", EntryPoint = "EndDocPrinter", SetLastError = true, ExactSpelling = true, CallingConvention = CallingConvention.StdCall)]
    public static extern bool EndDocPrinter(IntPtr hPrinter);
    [DllImport("winspool.Drv", EntryPoint = "StartPagePrinter", SetLastError = true, ExactSpelling = true, CallingConvention = CallingConvention.StdCall)]
    public static extern bool StartPagePrinter(IntPtr hPrinter);
    [DllImport("winspool.Drv", EntryPoint = "EndPagePrinter", SetLastError = true, ExactSpelling = true, CallingConvention = CallingConvention.StdCall)]
    public static extern bool EndPagePrinter(IntPtr hPrinter);
    [DllImport("winspool.Drv", EntryPoint = "WritePrinter", SetLastError = true, ExactSpelling = true, CallingConvention = CallingConvention.StdCall)]
    public static extern bool WritePrinter(IntPtr hPrinter, IntPtr pBytes, Int32 dwCount, out Int32 dwWritten);
    public static bool SendBytesToPrinter(string szPrinterName, byte[] bytes) {
        IntPtr hPrinter = new IntPtr(0);
        DOCINFOA di = new DOCINFOA();
        bool bSuccess = false;
        di.pDocName = "Magique Thermal Print";
        di.pDataType = "RAW";
        if (OpenPrinter(szPrinterName.Normalize(), out hPrinter, IntPtr.Zero)) {
            if (StartDocPrinter(hPrinter, 1, di)) {
                if (StartPagePrinter(hPrinter)) {
                    IntPtr pUnmanagedBytes = Marshal.AllocCoTaskMem(bytes.Length);
                    Marshal.Copy(bytes, 0, pUnmanagedBytes, bytes.Length);
                    int dwWritten = 0;
                    bSuccess = WritePrinter(hPrinter, pUnmanagedBytes, bytes.Length, out dwWritten);
                    Marshal.FreeCoTaskMem(pUnmanagedBytes);
                    EndPagePrinter(hPrinter);
                }
                EndDocPrinter(hPrinter);
            }
            ClosePrinter(hPrinter);
        }
        return bSuccess;
    }
}
"@
Add-Type -TypeDefinition $code -Language CSharp
$bytes = [Convert]::FromBase64String($payloadB64)
$res = [RawPrinterHelper]::SendBytesToPrinter($printerName, $bytes)
Write-Output "RESULT:$res"
''';
      final res = await Process.run(
        'powershell',
        ['-NoProfile', '-NonInteractive', '-Command', script],
        environment: {
          'MAGIQUE_PRINTER_NAME': printerName,
          'MAGIQUE_PAYLOAD_B64': base64Encode(payload),
        },
      );
      if (res.stdout.toString().contains('RESULT:True')) {
        return NetworkPrintResult(
          isSuccess: true,
          message: 'Successfully sent ${payload.length} bytes to $printerName',
          bytesSent: payload.length,
        );
      } else {
        return NetworkPrintResult(
          isSuccess: false,
          message: 'Printer $printerName error: ${res.stdout}\n${res.stderr}',
        );
      }
    } catch (e) {
      return NetworkPrintResult(
        isSuccess: false,
        message: 'Spooler write error: $e',
      );
    }
  }

  // 2. Check if target is a Serial COM Port (strictly COM1..COM999)
  if (Platform.isWindows && target.toUpperCase().startsWith('COM')) {
    final normalizedCom = target.toUpperCase();
    if (!isValidComPort(normalizedCom)) {
      return const NetworkPrintResult(
        isSuccess: false,
        message: 'Invalid COM port format. Expected COM1-COM999.',
      );
    }

    try {
      final file = File(normalizedCom);
      final sink = file.openWrite();
      sink.add(payload);
      await sink.flush();
      await sink.close();
      return NetworkPrintResult(
        isSuccess: true,
        message: 'Successfully sent ${payload.length} bytes to $normalizedCom',
        bytesSent: payload.length,
      );
    } catch (e) {
      try {
        const script = r'''
$sp = [System.IO.Ports.SerialPort]::new($env:MAGIQUE_COM_PORT, 9600)
$sp.Open()
$bytes = [Convert]::FromBase64String($env:MAGIQUE_PAYLOAD_B64)
$sp.Write($bytes, 0, $bytes.Length)
Start-Sleep -Milliseconds 250
$sp.Close()
''';
        final res = await Process.run(
          'powershell',
          ['-NoProfile', '-NonInteractive', '-Command', script],
          environment: {
            'MAGIQUE_COM_PORT': normalizedCom,
            'MAGIQUE_PAYLOAD_B64': base64Encode(payload),
          },
        );
        if (res.exitCode == 0) {
          return NetworkPrintResult(
            isSuccess: true,
            message: 'Successfully sent ${payload.length} bytes to $normalizedCom via Serial',
            bytesSent: payload.length,
          );
        } else {
          return NetworkPrintResult(
            isSuccess: false,
            message: 'Serial port $normalizedCom error: ${res.stderr}',
          );
        }
      } catch (err) {
        return NetworkPrintResult(
          isSuccess: false,
          message: 'Failed to write to $normalizedCom: $err',
        );
      }
    }
  }

  // Otherwise, standard TCP Socket connection
  Socket? socket;
  try {
    socket = await Socket.connect(target, port, timeout: timeout);
    socket.add(payload);
    await socket.flush();
    await socket.close();
    return NetworkPrintResult(
      isSuccess: true,
      message: 'Successfully sent ${payload.length} bytes to printer at $target:$port',
      bytesSent: payload.length,
    );
  } catch (e) {
    socket?.destroy();
    return NetworkPrintResult(
      isSuccess: false,
      message: 'Failed to connect to printer at $target:$port: $e',
    );
  }
}

/// Pings/tests connection on Windows Printer, TCP port 9100 or COM port.
Future<bool> platformTestPrinterConnection({
  required String ipAddress,
  int port = 9100,
  Duration timeout = const Duration(seconds: 2),
}) async {
  final target = ipAddress.trim();
  if (target.isEmpty) return false;

  if (Platform.isWindows &&
      (target.toLowerCase().startsWith('printer:') ||
          target.toLowerCase().contains('printer') ||
          target.toLowerCase().contains('mht') ||
          target.toLowerCase().contains('pos') ||
          target.toLowerCase().contains('zebra'))) {
    final printerName = target.toLowerCase().startsWith('printer:')
        ? target.substring(8).trim()
        : target;
    if (!isValidPrinterName(printerName)) return false;

    try {
      final res = await Process.run(
        'powershell',
        [
          '-NoProfile',
          '-NonInteractive',
          '-Command',
          r'([bool](Get-Printer -Name $env:MAGIQUE_PRINTER_NAME -ErrorAction SilentlyContinue))'
        ],
        environment: {'MAGIQUE_PRINTER_NAME': printerName},
      );
      return res.stdout.toString().trim().toLowerCase() == 'true';
    } catch (_) {
      return false;
    }
  }

  if (Platform.isWindows && target.toUpperCase().startsWith('COM')) {
    final normalizedCom = target.toUpperCase();
    if (!isValidComPort(normalizedCom)) return false;

    try {
      final res = await Process.run(
        'powershell',
        [
          '-NoProfile',
          '-NonInteractive',
          '-Command',
          r'([System.IO.Ports.SerialPort]::getportnames() -contains $env:MAGIQUE_COM_PORT)'
        ],
        environment: {'MAGIQUE_COM_PORT': normalizedCom},
      );
      return res.stdout.toString().trim().toLowerCase() == 'true';
    } catch (_) {
      return false;
    }
  }

  try {
    final socket = await Socket.connect(target, port, timeout: timeout);
    socket.destroy();
    return true;
  } catch (_) {
    return false;
  }
}

String _classifyWindowsPrinter(String name, String driverName) {
  final haystack = '$name $driverName'.toLowerCase();
  const labelKeywords = [
    'mht',
    'p18',
    'label',
    'zebra',
    'zdesigner',
    'tsc',
    'gprinter',
    'sticker',
    'barcode',
    'dymo',
    'niimbot',
    'phomemo',
    'brother ql',
    'xp-3',
    'xp-4',
    '4bar',
  ];
  for (final k in labelKeywords) {
    if (haystack.contains(k)) return 'LabelPrinter';
  }

  const receiptKeywords = [
    'pos',
    'receipt',
    'thermal',
    'kd582',
    '58mm',
    '80mm',
    'epson tm',
    'tm-t',
    'star tsp',
    'bixolon',
    'rongta',
    'citizen',
    'xprinter',
    'xp-58',
    'xp-80',
    'sunmi',
  ];
  for (final k in receiptKeywords) {
    if (haystack.contains(k)) return 'ReceiptPrinter';
  }

  return 'Printer';
}

bool _isIgnoredVirtualPrinter(String name, String portName) {
  final n = name.toLowerCase();
  final p = portName.toLowerCase();
  return n == 'fax' ||
      n.contains('onenote') ||
      n.contains('xps document writer') ||
      p == 'shrfax:';
}

/// Discovers real hardware available on this Windows machine in a single fast PowerShell call:
/// 1. Installed Windows printers (`Get-Printer`), auto-classified into ReceiptPrinter / LabelPrinter / Printer.
/// 2. Active Serial COM ports (`GetPortNames` + friendly PnP descriptions).
/// 3. Connected Barcode Scanners / USB & Bluetooth HID scanner devices (`Get-PnpDevice`).
/// Zero string interpolation — uses a static script outputting strict JSON.
Future<List<LocalPrinterInfo>> platformDiscoverLocalPrinters() async {
  if (!Platform.isWindows || Platform.environment.containsKey('FLUTTER_TEST')) {
    return const [];
  }

  final results = <LocalPrinterInfo>[];

  const discoveryScript = r'''
$out = @{
  printers = @()
  comPorts = @()
  scanners = @()
}

try {
  $printers = Get-Printer -ErrorAction SilentlyContinue | Select-Object Name, PortName, DriverName, Default, @{Name='Status';Expression={$_.PrinterStatus.ToString()}}
  if ($null -ne $printers) { $out.printers = @($printers) }
} catch {}

try {
  $portNames = [System.IO.Ports.SerialPort]::GetPortNames()
  $pnpPorts = @()
  try {
    $pnpPorts = Get-CimInstance Win32_PnPEntity -Filter "Name LIKE '%(COM%'" -ErrorAction SilentlyContinue | Select-Object Name
  } catch {}
  foreach ($p in $portNames) {
    $friendly = ($pnpPorts | Where-Object { $_.Name -match "\($p\)" } | Select-Object -First 1).Name
    $out.comPorts += @{
      Port = $p
      FriendlyName = if ($friendly) { $friendly } else { "Serial Port ($p)" }
    }
  }
} catch {}

try {
  $pnp = Get-PnpDevice -Status OK -ErrorAction SilentlyContinue | Where-Object {
    $_.Class -eq 'POSBarcodeScanner' -or
    ($_.FriendlyName -match '(?i)barcode|scanner|honeywell|zebra|symbol|datalogic|netum|eyoyo|newland|opticon|2d\s*code|qr\s*reader') -or
    ($_.Class -eq 'Keyboard' -and $_.InstanceId -match '^HID\\VID_')
  } | Select-Object FriendlyName, InstanceId, Class, Manufacturer
  if ($null -ne $pnp) { $out.scanners = @($pnp) }
} catch {}

$out | ConvertTo-Json -Depth 4 -Compress
''';

  try {
    final res = await Process.run(
      'powershell',
      ['-NoProfile', '-NonInteractive', '-Command', discoveryScript],
    ).timeout(const Duration(seconds: 8));

    final raw = res.stdout.toString().trim();
    if (raw.isEmpty || !raw.startsWith('{')) return results;

    final decoded = jsonDecode(raw) as Map<String, dynamic>;

    // 1. Windows Printers
    final rawPrinters = decoded['printers'];
    final printerList = rawPrinters is List ? rawPrinters : (rawPrinters is Map ? [rawPrinters] : const []);
    for (final item in printerList) {
      if (item is! Map) continue;
      final map = Map<String, dynamic>.from(item);
      final name = (map['Name'] ?? '').toString().trim();
      final portName = (map['PortName'] ?? '').toString().trim();
      final driverName = (map['DriverName'] ?? '').toString().trim();
      if (name.isEmpty || _isIgnoredVirtualPrinter(name, portName)) continue;

      final kind = _classifyWindowsPrinter(name, driverName);
      results.add(LocalPrinterInfo(
        name: name,
        connectionTarget: 'printer:$name',
        connectionType: 'WindowsSpooler',
        deviceKind: kind,
        portName: portName,
        driverName: driverName,
        isDefault: map['Default'] == true,
        status: (map['Status'] ?? 'Ready').toString(),
      ));
    }

    // 2. Serial COM Ports
    final rawComs = decoded['comPorts'];
    final comList = rawComs is List ? rawComs : (rawComs is Map ? [rawComs] : const []);
    for (final item in comList) {
      if (item is! Map) continue;
      final map = Map<String, dynamic>.from(item);
      final port = (map['Port'] ?? '').toString().trim().toUpperCase();
      if (port.isEmpty) continue;
      final friendly = (map['FriendlyName'] ?? 'Serial Port ($port)').toString().trim();
      results.add(LocalPrinterInfo(
        name: friendly,
        connectionTarget: port,
        connectionType: 'SerialCom',
        deviceKind: 'SerialPort',
        portName: port,
        driverName: 'Serial / Bluetooth SPP',
        status: 'Connected',
      ));
    }

    // 3. Barcode Scanners / USB & Bluetooth HID Devices
    final rawScanners = decoded['scanners'];
    final scannerList = rawScanners is List ? rawScanners : (rawScanners is Map ? [rawScanners] : const []);
    final seenScannerTargets = <String>{};
    for (final item in scannerList) {
      if (item is! Map) continue;
      final map = Map<String, dynamic>.from(item);
      final name = (map['FriendlyName'] ?? '').toString().trim();
      final instanceId = (map['InstanceId'] ?? '').toString().trim();
      if (name.isEmpty || instanceId.isEmpty) continue;
      final target = 'hid:$instanceId';
      if (!seenScannerTargets.add(target)) continue;

      final isBt = instanceId.toUpperCase().contains('BTH');
      results.add(LocalPrinterInfo(
        name: name,
        connectionTarget: target,
        connectionType: isBt ? 'Bluetooth' : 'UsbHid',
        deviceKind: 'BarcodeScanner',
        portName: isBt ? 'Bluetooth HID' : 'USB HID',
        driverName: (map['Manufacturer'] ?? map['Class'] ?? 'HID Scanner').toString(),
        status: 'Connected',
      ));
    }
  } catch (_) {
    // Non-fatal on restricted environments
  }

  return results;
}
