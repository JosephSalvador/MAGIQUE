import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_hardware/services/bar_bill.dart';

Future<void> printSentTickets(Map<String, dynamic> order, BarWorkspaceSnapshot previous,
    {String? existingOrderId, String? venueName}) async {
  if (!BarBill.windows) return;
  if (existingOrderId != null && !previous.activeOrders.any((o) => o.id == existingOrderId)) return;
  final oldIds = {
    for (final t in previous.stationTickets) t.id,
    for (final o in previous.activeOrders) for (final t in o.tickets) t.id,
  };
  for (final raw in (order['tickets'] as List? ?? []).whereType<Map>()) {
    final ticket = BarStationTicketModel.fromJson(Map<String, dynamic>.from(raw));
    if (ticket.status != 'Queued' || oldIds.contains(ticket.id)) continue;
    final printer = await BarBill.stationPrinter(ticket.stationId);
    if (printer == null) continue;
    // Local tickets are already uniquely recorded in the terminal journal.
    if (order['localPending'] != true && !await ApiService.claimStationPrint(ticket.id)) continue;
    await BarBill.printStationTicket(ticket, printer, venueName: venueName);
  }
}
