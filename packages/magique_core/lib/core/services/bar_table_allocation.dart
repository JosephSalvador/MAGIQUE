/// Persisted server ownership has no daily expiry. Pending handovers are hidden
/// on the old POS before it acknowledges their release to the server.
Set<String> assignedTables(Map workspace, String? terminal, DateTime now) {
  final plan = workspace['tablePlan'];
  if (terminal == null || plan is! Map) return {};
  final map = plan['assignments'];
  final ids = map is Map ? map[terminal] : null;
  if (ids is! List) return {};
  final expiry = DateTime.tryParse(plan['untilUtc'].toString());
  // Only legacy daily plans expire. The server keeps new assignments until release.
  if ((plan['revision'] as num? ?? 0) == 0 && (expiry == null || !now.isBefore(expiry))) return {};
  final pending = plan['pending'];
  final released = pending is Map ? pending.keys.toSet() : <dynamic>{};
  return ids.whereType<String>().where((id) => !released.contains(id)).toSet();
}
bool waiterOwnsTable(Map table, String? name) {
  final me = name?.trim().toLowerCase() ?? '';
  if (me.isEmpty) return false;
  if ((table['lockedByName']?.toString().trim().toLowerCase() ?? '') == me) return true;
  return (table['activeTabs'] as List? ?? const []).any((t) =>
      t is Map && t['waiterName']?.toString().trim().toLowerCase() == me);
}
Map<String,dynamic> terminalFloor(Map<String,dynamic> workspace, String? code, DateTime now, [String? waiter]) {
  final ids = assignedTables(workspace, code, now);
  final plan = workspace['tablePlan'];
  final pending = plan is Map ? plan['pending'] : null;
  return {...workspace, 'terminalPendingTableCount': code != null && pending is Map ? pending.values.where((v) => v == code).length : 0, 'zones': [
    for(final zone in (workspace['zones'] as List? ?? const []))
      <String,dynamic>{...zone as Map<String,dynamic>, 'tables': [
        for(final table in (zone['tables'] as List? ?? const []))
          if(ids.contains(table['id']) || waiterOwnsTable(table as Map, waiter)) table
      ]}
  ]};
}
