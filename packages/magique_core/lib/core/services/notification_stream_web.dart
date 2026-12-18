import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import '../models/app_models.dart';
import 'api_service.dart';

@JS('magiqueStartNotificationStream')
external void _magiqueStartNotificationStream(
  JSString url,
  JSString token,
  JSFunction onEvent,
  JSFunction onStatus,
  JSFunction onUnauthorized,
);

@JS('magiqueStopNotificationStream')
external void _magiqueStopNotificationStream();

@JS('magiqueBrowserNotify')
external void _magiqueBrowserNotify(
  JSString title,
  JSString body,
  JSString tag,
  JSBoolean playSound,
);

/// Web-native Server-Sent Events (SSE) streaming client powered by Browser Fetch ReadableStream.
/// Delivers sub-second real-time notifications in Chrome/Edge/Safari/Firefox, plus OS Browser
/// Notification popups when the tab is backgrounded and optional Web Audio chimes for Bar/POS alerts.
class PlatformNotificationStream {
  Timer? _reconnectTimer;
  bool _isRunning = false;
  int _reconnectAttempts = 0;

  void Function(AppNotification notification)? _onNotification;
  void Function(bool isConnected)? _onConnectionChanged;

  void start({
    required void Function(AppNotification notification) onNotification,
    void Function(bool isConnected)? onConnectionChanged,
  }) {
    stop();
    if (!ApiService.hasActiveSession) return;

    _isRunning = true;
    _reconnectAttempts = 0;
    _onNotification = onNotification;
    _onConnectionChanged = onConnectionChanged;
    _connect();
  }

  void stop() {
    _isRunning = false;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    try {
      _magiqueStopNotificationStream();
    } catch (_) {}
    _onConnectionChanged?.call(false);
  }

  void showSystemAlert(AppNotification notification, {bool playSound = false}) {
    try {
      _magiqueBrowserNotify(
        notification.title.toJS,
        notification.message.toJS,
        notification.id.toJS,
        playSound.toJS,
      );
    } catch (_) {}
  }

  void _connect() {
    if (!_isRunning || !ApiService.hasActiveSession) return;
    final token = ApiService.authToken ?? '';
    final url = '${ApiService.baseUrl}/api/v1/notifications/stream';

    final onEvent = (JSString jsonPayload) {
      try {
        final decoded = jsonDecode(jsonPayload.toDart);
        if (decoded is Map<String, dynamic>) {
          final item = AppNotification.fromJson(decoded);
          final shouldChime = item.severity != NotificationSeverity.info ||
              item.type.startsWith('BAR_ORDER') ||
              item.type.startsWith('BAR_GUEST_PING') ||
              item.type.startsWith('BAR_TICKET');
          showSystemAlert(item, playSound: shouldChime);
          _onNotification?.call(item);
        }
      } catch (_) {}
    }.toJS;

    final onStatus = (JSBoolean connected) {
      final isUp = connected.toDart;
      if (isUp) {
        _reconnectAttempts = 0;
      }
      _onConnectionChanged?.call(isUp);
      if (!isUp && _isRunning) {
        _scheduleReconnect();
      }
    }.toJS;

    final onUnauthorized = () {
      unawaited(_handleUnauthorized());
    }.toJS;

    try {
      _magiqueStartNotificationStream(
        url.toJS,
        token.toJS,
        onEvent,
        onStatus,
        onUnauthorized,
      );
    } catch (_) {
      _onConnectionChanged?.call(false);
      _scheduleReconnect();
    }
  }

  Future<void> _handleUnauthorized() async {
    if (!_isRunning) return;
    final refreshed = await ApiService.refreshAccessToken();
    if (refreshed && _isRunning) {
      _scheduleReconnect(immediate: true);
    } else {
      stop();
    }
  }

  void _scheduleReconnect({bool immediate = false}) {
    if (!_isRunning || !ApiService.hasActiveSession) return;
    _reconnectTimer?.cancel();

    final delaySeconds = immediate ? 1 : (3 * (1 << _reconnectAttempts.clamp(0, 3))).clamp(3, 30);
    _reconnectAttempts++;
    _reconnectTimer = Timer(Duration(seconds: delaySeconds), () {
      if (_isRunning && ApiService.hasActiveSession) {
        _connect();
      }
    });
  }
}
