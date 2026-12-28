/// Shared POS product display-name guard.
/// Rejects blank/whitespace and pure numeric/ID labels (e.g. "12345", "#0042"),
/// while keeping legitimate product names that contain numbers (e.g. "7UP", "Safari 500ml").
bool isValidPosProductName(String? rawName) {
  if (rawName == null) return false;
  final trimmed = rawName.trim();
  if (trimmed.length < 2) return false;
  final onlyDigitsOrPunct = RegExp(r'^[\d\s\-_#./]+$');
  if (onlyDigitsOrPunct.hasMatch(trimmed)) return false;
  return RegExp(r'[A-Za-z]').hasMatch(trimmed);
}

String? classifyInvalidPosProductName(String? rawName) {
  if (rawName == null || rawName.trim().isEmpty) return 'MISSING_NAME';
  final trimmed = rawName.trim();
  if (RegExp(r'^[\d\s\-_#./]+$').hasMatch(trimmed)) return 'NUMERIC_OR_ID_ONLY';
  if (!RegExp(r'[A-Za-z]').hasMatch(trimmed)) return 'NO_LETTERS';
  if (trimmed.length < 2) return 'TOO_SHORT';
  return null;
}
