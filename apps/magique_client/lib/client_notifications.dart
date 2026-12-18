import 'package:flutter/material.dart';
import 'package:magique_core/magique_core.dart';

/// Account-scoped inbox for the external client portal.
class ClientNotifications extends StatefulWidget {
  final bool swahili;
  const ClientNotifications({super.key, required this.swahili});

  @override
  State<ClientNotifications> createState() => _ClientNotificationsState();
}

class _ClientNotificationsState extends State<ClientNotifications> {
  final _stream = NotificationStreamService();
  List<AppNotification> _items = [];
  int _unread = 0;

  @override
  void initState() {
    super.initState();
    _stream.start(onNotification: (item) {
      if (!mounted || _items.any((n) => n.id == item.id)) return;
      setState(() {
        _items.insert(0, item);
        if (!item.isRead) _unread++;
      });
    }, onConnectionChanged: (connected) {
      if (connected) _load();
    });
    _load();
  }

  Future<void> _load() async {
    final feed = await ApiService.fetchNotifications();
    if (!mounted || feed == null) return;
    setState(() {
      final fetched = (feed['items'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>().map(AppNotification.fromJson).toList();
      final newer = _items.where((n) => !fetched.any((f) => f.id == n.id) &&
          (fetched.isEmpty || n.createdAt.isAfter(fetched.first.createdAt))).toList();
      _items = [...newer, ...fetched];
      _unread = (feed['unreadCount'] as num?)?.toInt() ?? _items.where((n) => !n.isRead).length;
    });
  }

  @override
  void dispose() {
    _stream.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: widget.swahili ? 'Taarifa' : 'Notifications',
    icon: Badge(isLabelVisible: _unread > 0, label: Text('$_unread'),
      child: const Icon(Icons.notifications_outlined)),
    onPressed: () async {
      await _load();
      if (!mounted) return;
      await showDialog<void>(context: this.context, builder: (dialogContext) => AlertDialog(
        title: Text(widget.swahili ? 'Taarifa' : 'Notifications'),
        content: SizedBox(width: 420, height: 360, child: _items.isEmpty
          ? Center(child: Text(widget.swahili ? 'Hakuna taarifa' : 'No notifications'))
          : ListView.builder(itemCount: _items.length, itemBuilder: (_, index) {
            final item = _items[index];
            return ListTile(title: Text(item.title, style: TextStyle(
              fontWeight: item.isRead ? FontWeight.normal : FontWeight.bold)),
              subtitle: Text(item.message), onTap: () async {
                if (await ApiService.markNotificationRead(item.id) && mounted) {
                  await _load();
                  if (dialogContext.mounted) Navigator.of(dialogContext).pop();
                }
              });
          })),
        actions: [TextButton(onPressed: () async {
          if (await ApiService.markAllNotificationsRead() && mounted) {
            await _load();
            if (dialogContext.mounted) Navigator.of(dialogContext).pop();
          }
        }, child: Text(widget.swahili ? 'Soma zote' : 'Mark all read')),
        TextButton(onPressed: () => Navigator.of(dialogContext).pop(),
          child: Text(widget.swahili ? 'Funga' : 'Close'))],
      ));
    },
  );
}
