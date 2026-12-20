/// Only use the server's frozen plan while it is valid.
Set<String> assignedTables(Map workspace, String? terminal, DateTime now) {
  final plan = workspace['tablePlan'];
  if (terminal == null || plan is! Map) return {};
  final expiry = DateTime.tryParse(plan['untilUtc'].toString());
  if (expiry == null || !now.isBefore(expiry) ||
      now.isBefore(expiry.subtract(const Duration(days: 1)))) return {};
  final map = plan['assignments'];
  final ids = map is Map ? map[terminal] : null;
  return ids is List ? ids.whereType<String>().toSet() : {};
}

Map<String,dynamic> terminalFloor(Map<String,dynamic> workspace, String? code, DateTime now) {
  final ids = assignedTables(workspace, code, now);
  return {...workspace,'zones': [
    for(final zone in (workspace['zones'] as List? ?? const []))
      <String,dynamic>{...zone as Map<String,dynamic>, 'tables': [
        for(final table in (zone['tables'] as List? ?? const []))
          if(ids.contains(table['id'])) table
      ]}
  ]};
}
