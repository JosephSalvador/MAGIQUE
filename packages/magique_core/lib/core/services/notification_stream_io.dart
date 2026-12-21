import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/app_models.dart';
import 'api_service.dart';

/// Native / Desktop (Windows, macOS, Android, iOS) SSE streaming transport.
class PlatformNotificationStream {
  http.Client? _client;
  StreamSubscription<String>? _lineSub;
  Timer? _reconnectTimer;
  bool _isRunning = false;
  int _reconnectAttempts = 0;
  String? _lastEventId;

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
    unawaited(_connect());
  }

  void stop() {
    _isRunning = false;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _lineSub?.cancel();
    _lineSub = null;
    _client?.close();
    _client = null;
    _onConnectionChanged?.call(false);
  }

  void showSystemAlert(AppNotification notification, {bool playSound = false}) {
    // Native desktop/mobile in-app banner & toast handle display directly.
  }

  Future<void> _connect() async {
    if (!_isRunning || !ApiService.hasActiveSession) return;

    _lineSub?.cancel();
    _client?.close();
    final client = http.Client();
    _client = client;

    try {
      final request = http.Request(
        'GET',
        Uri.parse('${ApiService.baseUrl}/api/v1/notifications/stream'),
      );
      request.headers['Accept'] = 'text/event-stream';
      request.headers['Cache-Control'] = 'no-cache';
      if (_lastEventId != null && _lastEventId!.isNotEmpty) {
        request.headers['Last-Event-ID'] = _lastEventId!;
      }
      if (ApiService.authToken != null) {
        request.headers['Authorization'] = 'Bearer ${ApiService.authToken}';
      }

      final response = await client.send(request).timeout(const Duration(seconds: 15));

      if (response.statusCode == 401) {
        final refreshed = await ApiService.refreshAccessToken();
        if (refreshed && _isRunning) {
          _scheduleReconnect(immediate: true);
        } else {
          stop();
        }
        return;
      }

      if (response.statusCode != 200) {
        _onConnectionChanged?.call(false);
        _scheduleReconnect();
        return;
      }

      _reconnectAttempts = 0;
      _onConnectionChanged?.call(true);

      String currentEvent = 'message';
      final dataBuffer = StringBuffer();

      _lineSub = response.stream
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(
        (line) {
          if (line.isEmpty) {
            if (dataBuffer.isNotEmpty) {
              final rawData = dataBuffer.toString().trim();
              dataBuffer.clear();
              if (currentEvent == 'notification' && rawData.isNotEmpty) {
                try {
                  final decoded = jsonDecode(rawData);
                  if (decoded is Map<String, dynamic>) {
                    final parsed = AppNotification.fromJson(decoded);
                    if (parsed.id.isNotEmpty) _lastEventId = parsed.id;
                    _onNotification?.call(parsed);
                  }
                } catch (_) {}
              }
            }
            currentEvent = 'message';
            return;
          }

          if (line.startsWith(':')) return;
          if (line.startsWith('id:')) {
            _lastEventId = line.substring(3).trim();
          } else if (line.startsWith('event:')) {
            currentEvent = line.substring(6).trim();
          } else if (line.startsWith('data:')) {
            dataBuffer.writeln(line.substring(5).trim());
          }
        },
        onError: (_) {
          _onConnectionChanged?.call(false);
          _scheduleReconnect();
        },
        onDone: () {
          _onConnectionChanged?.call(false);
          _scheduleReconnect();
        },
        cancelOnError: true,
      );
    } catch (_) {
      _onConnectionChanged?.call(false);
      _scheduleReconnect();
    }
  }

  void _scheduleReconnect({bool immediate = false}) {
    if (!_isRunning || !ApiService.hasActiveSession) return;
    _reconnectTimer?.cancel();

    final delaySeconds = immediate ? 1 : (3 * (1 << _reconnectAttempts.clamp(0, 3))).clamp(3, 30);
    _reconnectAttempts++;
    _reconnectTimer = Timer(Duration(seconds: delaySeconds), () {
      if (_isRunning && ApiService.hasActiveSession) {
        unawaited(_connect());
      }
    });
  }
}
