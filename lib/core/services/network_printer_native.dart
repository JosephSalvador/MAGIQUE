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

/// Native implementation supporting:
/// 1. Direct Windows Print Spooler raw printing (MHT-P18L Label Printer, KD582, etc.)
/// 2. Direct Serial COM Port connection (COM1 - COM9 for Bluetooth SPP / USB Virtual COM).
/// 3. Direct TCP Socket connection (Port 9100 / JetDirect / Zebra Net on LAN/Wi-Fi).
Future<NetworkPrintResult> platformSendRawNetworkPrint({
  required String ipAddress,
  int port = 9100,
  String? rawData,
  List<int>? rawBytes,
  Duration timeout = const Duration(seconds: 4),
}) async {
  final target = ipAddress.trim();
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
    try {
      final script = '''
\$printerName = "$printerName"
\$code = @"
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
Add-Type -TypeDefinition \$code -Language CSharp
\$bytes = [byte[]]@(${payload.join(',')})
\$res = [RawPrinterHelper]::SendBytesToPrinter(\$printerName, \$bytes)
Write-Output "RESULT:\$res"
''';
      final res = await Process.run('powershell', ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', script]);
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

  // 2. Check if target is a Serial COM Port (e.g. COM4, COM5 for Bluetooth / USB)
  if (Platform.isWindows && target.toUpperCase().startsWith('COM')) {
    try {
      final file = File(target);
      final sink = file.openWrite();
      sink.add(payload);
      await sink.flush();
      await sink.close();
      return NetworkPrintResult(
        isSuccess: true,
        message: 'Successfully sent ${payload.length} bytes to $target',
        bytesSent: payload.length,
      );
    } catch (e) {
      // Fallback via PowerShell script if File openWrite has port locking
      try {
        final script = '''
\$sp = [System.IO.Ports.SerialPort]::new("${target.toUpperCase()}", 9600)
\$sp.Open()
\$bytes = [byte[]]@(${payload.join(',')})
\$sp.Write(\$bytes, 0, \$bytes.Length)
Start-Sleep -Milliseconds 250
\$sp.Close()
''';
        final res = await Process.run('powershell', ['-NoProfile', '-Command', script]);
        if (res.exitCode == 0) {
          return NetworkPrintResult(
            isSuccess: true,
            message: 'Successfully sent ${payload.length} bytes to $target via Serial',
            bytesSent: payload.length,
          );
        } else {
          return NetworkPrintResult(
            isSuccess: false,
            message: 'Serial port $target error: ${res.stderr}',
          );
        }
      } catch (err) {
        return NetworkPrintResult(
          isSuccess: false,
          message: 'Failed to write to $target: $err',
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

  if (Platform.isWindows &&
      (target.toLowerCase().startsWith('printer:') ||
       target.toLowerCase().contains('printer') ||
       target.toLowerCase().contains('mht') ||
       target.toLowerCase().contains('pos') ||
       target.toLowerCase().contains('zebra'))) {
    final printerName = target.toLowerCase().startsWith('printer:')
        ? target.substring(8).trim()
        : target;
    try {
      final res = await Process.run('powershell', [
        '-NoProfile',
        '-Command',
        '([bool](Get-Printer -Name "$printerName" -ErrorAction SilentlyContinue))'
      ]);
      return res.stdout.toString().trim().toLowerCase() == 'true';
    } catch (_) {
      return false;
    }
  }

  if (Platform.isWindows && target.toUpperCase().startsWith('COM')) {
    try {
      final res = await Process.run('powershell', [
        '-NoProfile',
        '-Command',
        '([System.IO.Ports.SerialPort]::getportnames() -contains "${target.toUpperCase()}")'
      ]);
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
