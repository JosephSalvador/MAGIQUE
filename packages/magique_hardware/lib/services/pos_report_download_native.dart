import 'package:flutter/foundation.dart';
import 'package:file_selector_platform_interface/file_selector_platform_interface.dart' show SaveDialogOptions;
import 'package:file_selector_windows/file_selector_windows.dart';
import 'package:share_plus/share_plus.dart';

Future<void> downloadReport(Uint8List bytes, String name, String mimeType) async {
  if (defaultTargetPlatform == TargetPlatform.windows) {
    final location = await FileSelectorWindows().getSaveLocation(
      options: SaveDialogOptions(suggestedName: name));
    if (location != null) {
      await XFile.fromData(bytes, name: name, mimeType: mimeType).saveTo(location.path);
    }
    return;
  }
  await SharePlus.instance.share(ShareParams(
    files: [XFile.fromData(bytes, name: name, mimeType: mimeType)],
    fileNameOverrides: [name],
    downloadFallbackEnabled: true,
  ));
}
