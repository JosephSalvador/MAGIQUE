import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';

typedef BarcodeScanCallback = void Function(String barcode);

/// Global Zero-Click Hardware Laser / 2D QR Scanner Gun Interceptor.
/// Hardware barcode guns (Honeywell, Zebra, Netum, Eyoyo, Datalogic) connect
/// as USB HID or Bluetooth keyboards and transmit characters in ultra-fast bursts (< 45ms per key),
/// concluding with Enter / Return.
///
/// This service intercepts keystroke bursts anywhere in the application
/// without requiring cursor focus in a text field, enabling true hands-free warehouse scanning.
class HardwareScannerService {
  HardwareScannerService._();
  static final HardwareScannerService instance = HardwareScannerService._();

  final Map<String, BarcodeScanCallback> _listeners = {};
  final StringBuffer _buffer = StringBuffer();
  DateTime _lastKeyDownTime = DateTime.fromMillisecondsSinceEpoch(0);
  int _consecutiveFastKeys = 0;

  /// Max milliseconds between keys to qualify as a hardware scanner burst.
  /// Human typists average 150-300ms per key; laser guns send characters every 5-35ms.
  static const int maxBurstIntervalMs = 85;

  /// Minimum characters for a valid industrial tag / asset barcode.
  static const int minBarcodeLength = 3;

  /// Reactive notifier for the most recently scanned barcode
  final ValueNotifier<String?> lastScannedBarcode = ValueNotifier<String?>(null);

  bool _isInitialized = false;

  void initialize() {
    if (_isInitialized) return;
    _isInitialized = true;
    HardwareKeyboard.instance.addHandler(_handleKeyEvent);
  }

  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleKeyEvent);
    _isInitialized = false;
    _listeners.clear();
  }

  /// Registers a subscriber for hardware barcode scans.
  /// [id] should be unique (e.g. widget class name or route).
  void registerListener(String id, BarcodeScanCallback callback) {
    _listeners[id] = callback;
  }

  /// Unregisters a subscriber.
  void unregisterListener(String id) {
    _listeners.remove(id);
  }

  bool _handleKeyEvent(KeyEvent event) {
    if (event is! KeyDownEvent) {
      return false;
    }

    final now = DateTime.now();
    final interval = now.difference(_lastKeyDownTime).inMilliseconds;
    _lastKeyDownTime = now;

    // Detect Enter / Return (Hardware Scanner End-Of-Transmission)
    if (event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.numpadEnter) {
      final barcode = _buffer.toString().trim();
      final length = barcode.length;
      final fastKeys = _consecutiveFastKeys;

      _buffer.clear();
      _consecutiveFastKeys = 0;

      // Validate burst: sufficient length and fast machine transmission
      // Or matches standard Magique asset prefixes
      final isMagiqueTag = barcode.startsWith('MQ-') || barcode.startsWith('AST-');
      final isFastBurst = length >= minBarcodeLength && fastKeys >= (length - 1);

      if (isFastBurst || (isMagiqueTag && length >= minBarcodeLength)) {
        _dispatchScan(barcode);
        // Return true to consume the enter key event so it doesn't accidentally trigger focused buttons
        return true;
      }
      return false;
    }

    // Measure typing speed
    if (interval <= maxBurstIntervalMs) {
      _consecutiveFastKeys++;
    } else {
      // Human pause: reset buffer if interval was too slow
      if (_buffer.isNotEmpty && _consecutiveFastKeys < 3) {
        _buffer.clear();
      }
      _consecutiveFastKeys = 0;
    }

    // Accumulate printable characters
    final char = event.character;
    if (char != null && char.isNotEmpty && char.codeUnitAt(0) >= 32) {
      _buffer.write(char);
    }

    return false;
  }

  void _dispatchScan(String barcode) {
    lastScannedBarcode.value = barcode;
    final activeListeners = Map<String, BarcodeScanCallback>.from(_listeners);
    for (final callback in activeListeners.values) {
      try {
        callback(barcode);
      } catch (e) {
        debugPrint('Error in HardwareScannerService listener: $e');
      }
    }
  }

  /// Programmatic trigger for testing or camera modal integration
  void simulateScan(String barcode) {
    _dispatchScan(barcode);
  }
}
