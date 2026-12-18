import 'dart:io';

/// Triggers an immediate 1-click self-update on Windows Desktop POS:
/// 1. Deletes `%LOCALAPPDATA%\Magique\BarPOS\last_check.txt` (bypasses daily throttle)
/// 2. Launches `MagiqueBar.exe` (detached) which downloads & verifies the latest SHA-256 bundle
/// 3. Exits the current `magique_pos.exe` process so the new build opens cleanly.
///
/// Returns `'LAUNCHED'` if the updater was started, `'RESET_ONLY'` if the daily marker was cleared
/// (user only needs to reopen the shortcut), or `null` on non-Windows platforms.
Future<String?> platformForceUpdateDesktopPos() async {
  if (!Platform.isWindows) return null;

  final localAppData = Platform.environment['LOCALAPPDATA'] ?? '';
  if (localAppData.isEmpty) return 'ERROR:LOCALAPPDATA_NOT_FOUND';

  // 1. Clear daily check marker so MagiqueBar.exe checks immediately
  try {
    final marker = File('$localAppData\\Magique\\BarPOS\\last_check.txt');
    if (await marker.exists()) {
      await marker.delete();
    }
  } catch (_) {}

  // 2. Locate MagiqueBar.exe launcher
  final candidates = <String>[
    '$localAppData\\Programs\\Magique Bar POS\\MagiqueBar.exe',
    'C:\\Program Files\\Magique Bar POS\\MagiqueBar.exe',
    'C:\\Program Files (x86)\\Magique Bar POS\\MagiqueBar.exe',
  ];

  String? launcherPath;
  for (final path in candidates) {
    if (await File(path).exists()) {
      launcherPath = path;
      break;
    }
  }

  if (launcherPath == null) {
    return 'RESET_ONLY';
  }

  // 3. Launch MagiqueBar.exe detached and exit current POS process
  try {
    await Process.start(
      launcherPath,
      const [],
      workingDirectory: File(launcherPath).parent.path,
      mode: ProcessStartMode.detached,
    );
    Future<void>.delayed(const Duration(milliseconds: 250), () => exit(0));
    return 'LAUNCHED';
  } catch (e) {
    return 'ERROR:$e';
  }
}
