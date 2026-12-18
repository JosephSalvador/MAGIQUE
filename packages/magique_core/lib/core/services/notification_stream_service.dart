import '../models/app_models.dart';
import 'notification_stream_io.dart'
    if (dart.library.js_interop) 'notification_stream_web.dart';

/// Unified Real-Time Server-Sent Events (SSE) client for live PostgreSQL notifications.
/// Automatically uses Browser Fetch ReadableStream + Browser Notification API on Web
/// and native HTTP streaming on Windows, macOS, Android, and iOS.
class NotificationStreamService {
  final PlatformNotificationStream _platform = PlatformNotificationStream();

  void start({
    required void Function(AppNotification notification) onNotification,
    void Function(bool isConnected)? onConnectionChanged,
  }) {
    _platform.start(
      onNotification: onNotification,
      onConnectionChanged: onConnectionChanged,
    );
  }

  void stop() => _platform.stop();

  void showSystemAlert(AppNotification notification, {bool playSound = false}) =>
      _platform.showSystemAlert(notification, playSound: playSound);
}
