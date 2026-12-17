import 'dart:convert';
import 'dart:io';
import 'slip_file_picker.dart';

Future<PickedSlipFile?> pickSupplierSlipFileImpl() async {
  if (!Platform.isWindows) return null;
  try {
    final res = await Process.run('powershell', [
      '-NoProfile',
      '-Command',
      r'''Add-Type -AssemblyName System.Windows.Forms; $dlg = New-Object System.Windows.Forms.OpenFileDialog; $dlg.Filter = "Slip / Invoice (*.png;*.jpg;*.jpeg;*.pdf)|*.png;*.jpg;*.jpeg;*.pdf"; if ($dlg.ShowDialog() -eq "OK") { Write-Output $dlg.FileName }'''
    ]);
    if (res.exitCode != 0) return null;
    final path = res.stdout.toString().trim();
    if (path.isEmpty) return null;
    final file = File(path);
    if (!await file.exists()) return null;
    final bytes = await file.readAsBytes();
    final name = path.split(Platform.pathSeparator).last;
    final lower = name.toLowerCase();
    final mime = lower.endsWith('.pdf')
        ? 'application/pdf'
        : (lower.endsWith('.png') ? 'image/png' : 'image/jpeg');
    return PickedSlipFile(
      fileName: name,
      dataUrl: 'data:$mime;base64,${base64Encode(bytes)}',
    );
  } catch (_) {
    return null;
  }
}
