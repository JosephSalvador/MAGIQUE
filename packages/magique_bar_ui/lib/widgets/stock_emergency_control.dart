import 'package:flutter/material.dart';
import 'package:magique_core/core/services/api_service.dart';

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
  Widget build(BuildContext context) {
    final active =
        !offline && until != null && until!.isAfter(DateTime.now().toUtc());
    if (!active && !canManage) return const SizedBox.shrink();
    if (compact)
      return OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              backgroundColor: const Color(0xff1e293b),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              side: const BorderSide(color: Color(0xff334155))),
          onPressed:
              offline || !canManage ? null : () => _change(context, !active),
          icon: Icon(active ? Icons.lock_open : Icons.lock_outline, size: 16),
          label: Text(
              '${sw ? 'RUHUSU KUUZA BILA STOO' : 'SELL WITHOUT STOCK'}  ${active ? (sw ? 'IMEWASHWA' : 'ON') : (sw ? 'IMEZIMWA' : 'OFF')}',
              style:
                  const TextStyle(fontSize: 11, fontWeight: FontWeight.w800)));

    return Material(
        color: active ? Colors.orange.shade100 : Colors.transparent,
        child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(children: [
              if (active) ...[
                const Icon(Icons.warning_amber_rounded,
                    color: Colors.deepOrange),
                const SizedBox(width: 8),
                Expanded(
                    child: Text(
                        sw
                            ? 'Tahadhari: mauzo bila stoo yameruhusiwa kwa dharura'
                            : 'Warning: emergency stock sales enabled',
                        style: const TextStyle(
                            color: Colors.brown, fontWeight: FontWeight.bold))),
              ] else
                const Spacer(),
              if (canManage && unit != null)
                TextButton.icon(
                    onPressed: offline ? null : () => _change(context, !active),
                    icon: Icon(active ? Icons.lock_outline : Icons.lock_open),
                    label: Text(active
                        ? (sw ? 'Zima dharura' : 'Disable override')
                        : (sw
                            ? 'Ruhusu mauzo bila stoo'
                            : 'Emergency stock override'))),
            ])));
  }

  Future<void> _change(BuildContext context, bool enabled) async {
    final pin = TextEditingController();
    final value = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
              title: Text(
                  sw ? 'Thibitisha kwa PIN ya meneja' : 'Confirm manager PIN'),
              content: TextField(
                  controller: pin,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  maxLength: 4,
                  decoration: const InputDecoration(labelText: 'PIN')),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(sw ? 'Ghairi' : 'Cancel')),
                FilledButton(
                    onPressed: () => Navigator.pop(ctx, pin.text),
                    child: Text(sw ? 'Thibitisha' : 'Confirm'))
              ],
            ));
    pin.dispose();
    if (value == null || !context.mounted) return;
    final result = await ApiService.setBarStockEmergency(unit!, enabled, value);
    if (!context.mounted) return;
    if (result['success'] == true) {
      await refresh();
    } else {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(result['error'].toString())));
    }
  }
}
