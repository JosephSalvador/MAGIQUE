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
  DateTime? _burstStartTime;
  int _consecutiveFastKeys = 0;

  /// Default max milliseconds between keys to qualify as a hardware scanner burst.
  static const int defaultMaxBurstIntervalMs = 85;

  /// Runtime-calibrated max interval (configurable from Settings -> Hardware & Devices).
  int maxBurstIntervalMs = defaultMaxBurstIntervalMs;

  /// Enables or disables global HID keyboard wedge interception at runtime.
  bool isEnabled = true;

  /// Minimum characters for a valid industrial tag / asset barcode.
  static const int minBarcodeLength = 3;

  /// Reactive notifier for the most recently scanned barcode.
  final ValueNotifier<String?> lastScannedBarcode = ValueNotifier<String?>(null);

  /// Reactive notifier for the total burst duration (ms) of the last hardware scan.
  final ValueNotifier<int?> lastScanLatencyMs = ValueNotifier<int?>(null);

  bool _isInitialized = false;

  void initialize() {
    if (_isInitialized) return;
    _isInitialized = true;
    HardwareKeyboard.instance.addHandler(_handleKeyEvent);
  }

  /// Updates live scanner settings from WorkstationHardwareStore or Settings UI.
  void configure({bool? enabled, int? burstIntervalMs}) {
    if (enabled != null) {
      isEnabled = enabled;
      if (!enabled) {
        _buffer.clear();
        _consecutiveFastKeys = 0;
        _burstStartTime = null;
      }
    }
    if (burstIntervalMs != null) {
      maxBurstIntervalMs = burstIntervalMs.clamp(25, 250);
    }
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
    if (!isEnabled) return false;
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
      final elapsedMs = _burstStartTime != null ? now.difference(_burstStartTime!).inMilliseconds : null;

      _buffer.clear();
      _consecutiveFastKeys = 0;
      _burstStartTime = null;

      // Validate burst: sufficient length and fast machine transmission
      // Or matches standard Magique asset prefixes
      final isMagiqueTag = barcode.startsWith('MQ-') || barcode.startsWith('AST-') || barcode.startsWith('DEV-');
      final isFastBurst = length >= minBarcodeLength && fastKeys >= (length - 1);

      if (isFastBurst || (isMagiqueTag && length >= minBarcodeLength)) {
        lastScanLatencyMs.value = elapsedMs;
        _dispatchScan(barcode);
        // Consume Enter so it doesn't accidentally trigger focused buttons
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
      _burstStartTime = now;
    }

    // Accumulate printable characters
    final char = event.character;
    if (char != null && char.isNotEmpty && char.codeUnitAt(0) >= 32) {
      _burstStartTime ??= now;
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
  void simulateScan(String barcode, {int latencyMs = 18}) {
    lastScanLatencyMs.value = latencyMs;
    _dispatchScan(barcode);
  }
}
