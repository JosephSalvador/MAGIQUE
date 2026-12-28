import 'package:http/http.dart' as http;

/// Web / non-IO metadata stub matching `desktop_pos_updater_io.dart`.
class OfficePosUpdateInfo {
  final String version;
  final String fileName;
  final int sizeBytes;
  final String sha256;
  final String downloadUrl;
  final String? releaseNotes;
  final DateTime? updatedAtUtc;

  const OfficePosUpdateInfo({
    required this.version,
    required this.fileName,
    required this.sizeBytes,
    required this.sha256,
    required this.downloadUrl,
    this.releaseNotes,
    this.updatedAtUtc,
  });

  String get formattedSize => sizeBytes <= 0 ? '0 MB' : '${(sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB';

  bool isNewerThan(String currentVersion) => isSemverNewer(version, currentVersion);
}

/// Numeric semver comparison ignoring optional `+build` or `-prerelease` suffixes.
bool isSemverNewer(String candidate, String current) {
  List<int> parse(String raw) {
    final core = raw.trim().replaceFirst(RegExp(r'^[vV]'), '').split(RegExp(r'[+-]')).first;
    final parts = core.split('.');
    return List<int>.generate(3, (i) => i < parts.length ? (int.tryParse(parts[i]) ?? 0) : 0);
  }

  final c = parse(candidate);
  final cur = parse(current);
  for (var i = 0; i < 3; i++) {
    if (c[i] != cur[i]) return c[i] > cur[i];
  }
  return false;
}

Future<OfficePosUpdateInfo?> checkOfficePosUpdate({
  required String serverBaseUrl,
  required String currentVersion,
  http.Client? client,
}) async =>
    null;

Future<dynamic> downloadAndVerifyOfficePosInstaller({
  required String serverBaseUrl,
  required OfficePosUpdateInfo update,
  dynamic targetDir,
  http.Client? client,
  void Function(double progress)? onProgress,
}) async =>
    throw UnsupportedError('Windows LAN installer download is not supported on Web.');

Future<void> launchVerifiedOfficePosInstaller(dynamic installerFile) async {}

Future<String?> platformForceUpdateDesktopPos({
  String? serverBaseUrl,
  String? currentVersion,
}) async =>
    null;
