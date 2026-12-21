import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Native Windows window controls for frameless full-screen Magique POS.
class PosWindowControls {
  static const MethodChannel _channel = MethodChannel('magique/pos_window');

  static bool get isSupported => !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

  static Future<void> minimize() async {
    try {
      await _channel.invokeMethod<void>('minimizeWindow');
    } on MissingPluginException {
      // Safe no-op on non-Windows platforms or widget tests.
    }
  }
}

/// Touch-friendly minimize button visible on Windows desktop POS builds.
class PosMinimizeButton extends StatelessWidget {
  final bool isSwahili;
  final Color? iconColor;
  final bool forceVisible;

  const PosMinimizeButton({
    super.key,
    this.isSwahili = true,
    this.iconColor,
    this.forceVisible = false,
  });

  @override
  Widget build(BuildContext context) {
    if (!forceVisible && !PosWindowControls.isSupported) {
      return const SizedBox.shrink();
    }
    return IconButton(
      tooltip: isSwahili ? 'Punguza Dirisha (Minimize)' : 'Minimize Window',
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
      icon: Icon(
        Icons.minimize_rounded,
        size: 20,
        color: iconColor,
      ),
      onPressed: PosWindowControls.minimize,
    );
  }
}
