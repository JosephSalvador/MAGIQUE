// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;

bool platformOpenExternalUrl(String url, {String? downloadFileName}) {
  final trimmed = url.trim();
  if (trimmed.isEmpty) return false;

  if (downloadFileName != null && downloadFileName.isNotEmpty) {
    final anchor = html.AnchorElement(href: trimmed)
      ..setAttribute('download', downloadFileName)
      ..rel = 'noopener noreferrer'
      ..style.display = 'none';
    html.document.body?.append(anchor);
    anchor.click();
    anchor.remove();
    return true;
  }

  html.window.open(trimmed, '_blank', 'noopener,noreferrer');
  return true;
}
