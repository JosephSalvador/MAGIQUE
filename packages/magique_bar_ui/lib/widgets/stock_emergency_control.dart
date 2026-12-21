import 'package:flutter/material.dart';

class StockEmergencyControl extends StatelessWidget {
  final String? unit;
  final DateTime? until;
  final bool canManage, sw, offline;
  final bool compact;
  final Future<void> Function() refresh;
  const StockEmergencyControl(
      {super.key,
      required this.unit,
      required this.until,
      required this.canManage,
      required this.sw,
      required this.offline,
      required this.refresh,
      this.compact = false});
  @override
  Widget build(BuildContext context) => Chip(
    avatar: const Icon(Icons.check_circle_outline, size: 18, color: Colors.green),
    label: Text(sw ? 'Kuuza bila stoo kunaruhusiwa' : 'Sales allowed without stock'),
    backgroundColor: compact ? const Color(0xff1e293b) : null,
    labelStyle: compact ? const TextStyle(color: Colors.white) : null,
  );
}
