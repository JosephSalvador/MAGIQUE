import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_hardware/services/bar_bill.dart';

Future<void> printSentTickets(Map<String, dynamic> order, BarWorkspaceSnapshot previous,
    {String? existingOrderId, String? venueName}) async {
  if (!BarBill.windows) return;
  final local = order['localPending'] == true;
  final newIds = (order['newTicketIds'] as List? ?? []).map((id) => id.toString()).toSet();
  for (final raw in (order['tickets'] as List? ?? []).whereType<Map>()) {
    final ticket = BarStationTicketModel.fromJson(Map<String, dynamic>.from(raw));
    if (ticket.status != 'Queued' || (!local && !newIds.contains(ticket.id))) continue;
    final printer = await BarBill.stationPrinter(ticket.stationId, venue: previous.businessUnitId);
    if (printer == null) throw StateError('No available printer configured for ${ticket.stationName}.');
    // Local tickets are already uniquely recorded in the terminal journal.
    if (order['localPending'] != true && !await ApiService.claimStationPrint(ticket.id)) continue;
    await BarBill.printStationTicket(ticket, printer, venueName: venueName);
  }
}
