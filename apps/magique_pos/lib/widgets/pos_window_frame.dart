import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Always-visible window actions, including on borderless POS displays.
class PosWindowFrame extends StatelessWidget {
  final Widget child;
  const PosWindowFrame({super.key, required this.child});
  static const _channel = MethodChannel('magique/window');

  Future<void> _act(String action) async {
    try {
      await _channel.invokeMethod<void>(action);
    } on PlatformException catch (error) {
      debugPrint('Window action failed: $error');
    } on MissingPluginException catch (error) {
      debugPrint('Window controls unavailable: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.windows) return child;
    return Column(children: [
      Material(
        color: const Color(0xFF111935),
        child: SafeArea(bottom: false, child: SizedBox(
          height: 40,
          child: Row(children: [
            const SizedBox(width: 12),
            const Spacer(),
            Semantics(label: 'Punguza / Minimize', button: true, child: IconButton(key: const ValueKey('minimize'), onPressed: () => _act('minimize'), icon: const Icon(Icons.remove, color: Colors.white, size: 20))),
            Semantics(label: 'Ukubwa / Restore or maximize', button: true, child: IconButton(key: const ValueKey('toggleMaximize'), onPressed: () => _act('toggleMaximize'), icon: const Icon(Icons.crop_square, color: Colors.white, size: 20))),
            Semantics(label: 'Funga app / Close', button: true, child: IconButton(key: const ValueKey('close'), onPressed: () => _act('close'), icon: const Icon(Icons.close, color: Color(0xFFFF9B9B), size: 22))),
          ]),
        )),
      ),
      Expanded(child: child),
    ]);
  }
}
