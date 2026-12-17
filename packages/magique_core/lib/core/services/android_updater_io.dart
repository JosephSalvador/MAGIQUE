import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const MethodChannel _updaterChannel = MethodChannel('com.magiquegroup/app_updater');

/// Downloads an APK natively on Android and invokes the PackageInstaller prompt.
/// Returns `"INSTALLER_LAUNCHED"`, `"PERMISSION_REQUIRED"`, or an error/null string.
Future<String?> platformDownloadAndInstallApk(String url, {String? fileName}) async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
    return null;
  }
  try {
    final res = await _updaterChannel.invokeMethod<String>('downloadAndInstallApk', {
      'url': url.trim(),
      'fileName': fileName ?? 'magique-update.apk',
    });
    return res;
  } on PlatformException catch (e) {
    return 'ERROR:${e.message ?? e.code}';
  } catch (e) {
    return 'ERROR:$e';
  }
}

Future<bool> platformOpenAndroidUrl(String url) async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
    return false;
  }
  try {
    final res = await _updaterChannel.invokeMethod<bool>('openExternalUrl', {
      'url': url.trim(),
    });
    return res == true;
  } catch (_) {
    return false;
  }
}
