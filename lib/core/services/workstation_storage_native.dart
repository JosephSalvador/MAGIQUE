import 'dart:io';

File _configFile() {
  final home = Platform.environment['APPDATA'] ??
      Platform.environment['XDG_CONFIG_HOME'] ??
      Platform.environment['HOME'] ??
      Directory.systemTemp.path;
  final dir = Directory('$home${Platform.pathSeparator}MagiqueBusinessOS');
  if (!dir.existsSync()) {
    dir.createSync(recursive: true);
  }
  return File('${dir.path}${Platform.pathSeparator}workstation_hardware.json');
}

Future<String?> platformReadWorkstationJson() async {
  try {
    final file = _configFile();
    if (!await file.exists()) return null;
    return await file.readAsString();
  } catch (_) {
    return null;
  }
}

Future<void> platformWriteWorkstationJson(String content) async {
  try {
    final file = _configFile();
    await file.writeAsString(content, flush: true);
  } catch (_) {
    // Non-fatal in sandboxed or headless test environments
  }
}

File _requisitionStatusFile() {
  final home = Platform.environment['APPDATA'] ??
      Platform.environment['XDG_CONFIG_HOME'] ??
      Platform.environment['HOME'] ??
      Directory.systemTemp.path;
  final dir = Directory('$home${Platform.pathSeparator}MagiqueBusinessOS');
  if (!dir.existsSync()) {
    dir.createSync(recursive: true);
  }
  return File('${dir.path}${Platform.pathSeparator}requisition_status.json');
}

Future<String?> platformReadRequisitionStatusJson() async {
  try {
    final file = _requisitionStatusFile();
    if (!await file.exists()) return null;
    return await file.readAsString();
  } catch (_) {
    return null;
  }
}

Future<void> platformWriteRequisitionStatusJson(String content) async {
  try {
    final file = _requisitionStatusFile();
    await file.writeAsString(content, flush: true);
  } catch (_) {
    // Non-fatal
  }
}

