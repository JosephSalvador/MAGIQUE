/// Formats an amount in Tanzanian Shillings (TZS), optionally in compact K/M notation.
String formatTzs(double amount, {bool compact = false}) {
  if (compact) {
    if (amount.abs() >= 1000000) {
      final m = amount / 1000000;
      return 'TZS ${m.toStringAsFixed(m.truncateToDouble() == m ? 0 : 1)}M';
    } else if (amount.abs() >= 1000) {
      final k = amount / 1000;
      return 'TZS ${k.toStringAsFixed(0)}K';
    }
  }
  final intVal = amount.round();
  final formatted = intVal.toString().replaceAllMapped(
        RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
        (Match m) => '${m[1]},',
      );
  return 'TZS $formatted';
}
