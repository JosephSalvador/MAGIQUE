import 'package:flutter/material.dart';
import 'package:magique_core/magique_core.dart';
import '../widgets/pos_billing_dialog.dart';

/// Cashier settlement workspace; no floor-plan or order-entry controls.
class CashierSettlementScreen extends StatelessWidget {
  final BarWorkspaceSnapshot snapshot;
  final bool isSwahili;
  final bool canApproveVoid;
  final Future<void> Function() onRefresh;
  final VoidCallback onSettings, onHandover, onReports, onPrinters, onCloseout;
  const CashierSettlementScreen({super.key, required this.snapshot,
    required this.isSwahili, required this.canApproveVoid, required this.onRefresh,
    required this.onSettings, required this.onHandover, required this.onReports,
    required this.onPrinters, required this.onCloseout});

  @override
  Widget build(BuildContext context) => Column(children: [
    Material(color: const Color(0xFFF3F5FA), child: Padding(
      padding: const EdgeInsets.all(8), child: Wrap(spacing: 8, runSpacing: 6, children: [
        OutlinedButton.icon(onPressed: onHandover, icon: const Icon(Icons.payments_outlined), label: Text(isSwahili ? 'Pokea makabidhiano' : 'Cash handover')),
        OutlinedButton.icon(onPressed: onReports, icon: const Icon(Icons.bar_chart), label: Text(isSwahili ? 'Mauzo na bills' : 'Sales and bills')),
        OutlinedButton.icon(onPressed: onSettings, icon: const Icon(Icons.settings_outlined), label: Text(isSwahili ? 'Vitendo vya keshia' : 'Cashier actions')),
        OutlinedButton.icon(onPressed: onPrinters, icon: const Icon(Icons.print_outlined), label: Text(isSwahili ? 'Printa' : 'Printers')),
        OutlinedButton.icon(onPressed: onCloseout, icon: const Icon(Icons.logout), label: Text(isSwahili ? 'Funga hesabu / Ondoka' : 'Closeout / Sign out')),
      ]),
    )),
    Expanded(child: PosBillingDialog(snapshot: snapshot, isSwahili: isSwahili,
      canApproveVoid: canApproveVoid, onRefresh: onRefresh, embedded: true)),
  ]);
}
