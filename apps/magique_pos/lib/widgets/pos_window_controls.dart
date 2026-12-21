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
    return Tooltip(
      message: isSwahili ? 'Punguza Dirisha (Minimize)' : 'Minimize Window',
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: PosWindowControls.minimize,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
          decoration: BoxDecoration(
            color: (iconColor ?? Colors.white).withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: (iconColor ?? Colors.white).withValues(alpha: 0.35),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.remove_rounded, size: 17, color: iconColor ?? Colors.white),
              const SizedBox(width: 4),
              Text(
                isSwahili ? 'Punguza' : 'Min',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: iconColor ?? Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
