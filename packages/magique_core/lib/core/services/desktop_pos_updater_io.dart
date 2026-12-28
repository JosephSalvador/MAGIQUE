import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

/// Metadata for a Windows Office POS installer staged on the local LAN Office Server.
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

  String get formattedSize {
    if (sizeBytes <= 0) return '0 MB';
    return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  bool isNewerThan(String currentVersion) => isSemverNewer(version, currentVersion);

  factory OfficePosUpdateInfo.fromJson(Map<String, dynamic> json) => OfficePosUpdateInfo(
        version: (json['version'] ?? '').toString().trim(),
        fileName: (json['fileName'] ?? 'Magique-POS-Office-Setup.exe').toString().trim(),
        sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
        sha256: (json['sha256'] ?? '').toString().trim().toLowerCase(),
        downloadUrl: (json['downloadUrl'] ?? '/api/v1/downloads/office-pos/installer').toString().trim(),
        releaseNotes: json['releaseNotes']?.toString(),
        updatedAtUtc: json['updatedAtUtc'] != null ? DateTime.tryParse(json['updatedAtUtc'].toString()) : null,
      );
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

Uri _resolveUpdateUri(String serverBaseUrl, String pathOrUrl) {
  if (pathOrUrl.startsWith('http://') || pathOrUrl.startsWith('https://')) {
    return Uri.parse(pathOrUrl);
  }
  final cleanBase = serverBaseUrl.trim().replaceAll(RegExp(r'/+$'), '');
  final cleanPath = pathOrUrl.startsWith('/') ? pathOrUrl : '/$pathOrUrl';
  return Uri.parse('$cleanBase$cleanPath');
}

/// Queries the local LAN Office Server for a newer Windows Office POS installer.
/// Returns `null` when unavailable, unreachable, or already up to date.
Future<OfficePosUpdateInfo?> checkOfficePosUpdate({
  required String serverBaseUrl,
  required String currentVersion,
  http.Client? client,
}) async {
  if (serverBaseUrl.trim().isEmpty) return null;
  final ownClient = client == null;
  final httpClient = client ?? http.Client();
  try {
    final uri = _resolveUpdateUri(serverBaseUrl, '/api/v1/downloads/office-pos/latest');
    final response = await httpClient.get(uri).timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) return null;
    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic> || decoded['available'] != true) return null;
    final info = OfficePosUpdateInfo.fromJson(decoded);
    if (info.version.isEmpty || !RegExp(r'^[a-f0-9]{64}$').hasMatch(info.sha256)) return null;
    return info.isNewerThan(currentVersion) ? info : null;
  } catch (_) {
    return null;
  } finally {
    if (ownClient) httpClient.close();
  }
}

final Map<String, Future<File>> _inFlightOfficePosDownloads = <String, Future<File>>{};

/// Downloads the Office POS installer from the LAN Office Server to a unique `.part` file,
/// verifies its SHA-256 checksum byte-for-byte, and atomically moves it to the final `.exe`.
/// Deduplicates concurrent downloads for the same target file and reuses an already-verified file.
/// Throws `FormatException('SHA256_MISMATCH')` if the downloaded file fails integrity verification.
Future<File> downloadAndVerifyOfficePosInstaller({
  required String serverBaseUrl,
  required OfficePosUpdateInfo update,
  Directory? targetDir,
  http.Client? client,
  void Function(double progress)? onProgress,
}) async {
  final dir = targetDir ??
      Directory(
        '${Platform.environment['LOCALAPPDATA'] ?? Directory.systemTemp.path}${Platform.pathSeparator}MagiquePosUpdates',
      );
  if (!await dir.exists()) {
    await dir.create(recursive: true);
  }

  final safeName = update.fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
  final finalFile = File('${dir.path}${Platform.pathSeparator}$safeName');

  final inFlight = _inFlightOfficePosDownloads[finalFile.path];
  if (inFlight != null) {
    return inFlight;
  }

  final future = _downloadAndVerifyOfficePosInstallerInternal(
    serverBaseUrl: serverBaseUrl,
    update: update,
    finalFile: finalFile,
    client: client,
    onProgress: onProgress,
  );
  _inFlightOfficePosDownloads[finalFile.path] = future;
  return future.whenComplete(() {
    if (identical(_inFlightOfficePosDownloads[finalFile.path], future)) {
      _inFlightOfficePosDownloads.remove(finalFile.path);
    }
  });
}

Future<File> _downloadAndVerifyOfficePosInstallerInternal({
  required String serverBaseUrl,
  required OfficePosUpdateInfo update,
  required File finalFile,
  http.Client? client,
  void Function(double progress)? onProgress,
}) async {
  final expectedHash = update.sha256.toLowerCase();
  if (await finalFile.exists()) {
    try {
      final existingHash = (await sha256.bind(finalFile.openRead()).first).toString().toLowerCase();
      if (existingHash == expectedHash) {
        onProgress?.call(1.0);
        return finalFile;
      }
    } catch (_) {}
  }

  final partFile = File('${finalFile.path}.$pid.${DateTime.now().microsecondsSinceEpoch}.part');
  final ownClient = client == null;
  final httpClient = client ?? http.Client();
  final sink = partFile.openWrite();
  var sinkClosed = false;
  try {
    final uri = _resolveUpdateUri(serverBaseUrl, update.downloadUrl);
    final request = http.Request('GET', uri);
    final streamed = await httpClient.send(request).timeout(const Duration(seconds: 120));
    if (streamed.statusCode != 200) {
      throw HttpException('Download failed with HTTP ${streamed.statusCode}', uri: uri);
    }

    final total = streamed.contentLength ?? (update.sizeBytes > 0 ? update.sizeBytes : null);
    var received = 0;
    await for (final chunk in streamed.stream) {
      sink.add(chunk);
      received += chunk.length;
      if (total != null && total > 0 && onProgress != null) {
        onProgress((received / total).clamp(0.0, 1.0));
      }
    }
    await sink.flush();
    await sink.close();
    sinkClosed = true;

    final actualHash = (await sha256.bind(partFile.openRead()).first).toString().toLowerCase();
    if (actualHash != expectedHash) {
      try {
        if (await partFile.exists()) await partFile.delete();
      } catch (_) {}
      throw const FormatException('SHA256_MISMATCH');
    }

    FileSystemException? lastMoveError;
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        if (await finalFile.exists()) {
          await finalFile.delete();
        }
        return await partFile.rename(finalFile.path);
      } on FileSystemException catch (e) {
        lastMoveError = e;
        if (attempt < 2) {
          await Future<void>.delayed(const Duration(milliseconds: 250));
        }
      }
    }
    try {
      final copied = await partFile.copy(finalFile.path);
      try {
        if (await partFile.exists()) await partFile.delete();
      } catch (_) {}
      return copied;
    } catch (_) {
      throw lastMoveError!;
    }
  } catch (_) {
    if (!sinkClosed) {
      try {
        await sink.close();
      } catch (_) {}
    }
    try {
      if (await partFile.exists()) await partFile.delete();
    } catch (_) {}
    rethrow;
  } finally {
    if (ownClient) httpClient.close();
  }
}

/// Launches the verified Inno Setup installer silently with elevation so it closes
/// the running POS, updates in-place (preserving taskbar pin & settings), and restarts POS.
Future<void> launchVerifiedOfficePosInstaller(File installerFile) async {
  final escapedPath = installerFile.path.replaceAll("'", "''");
  const args = '/SILENT /CLOSEAPPLICATIONS /RESTARTAPPLICATIONS /NORESTART';
  await Process.start(
    'powershell.exe',
    [
      '-NoProfile',
      '-WindowStyle',
      'Hidden',
      '-Command',
      "Start-Process -FilePath '$escapedPath' -ArgumentList '$args' -Verb RunAs",
    ],
    mode: ProcessStartMode.detached,
  );
  Future<void>.delayed(const Duration(milliseconds: 400), () => exit(0));
}

/// Triggers an immediate 1-click self-update on Windows Desktop POS.
/// Prefers the local-first LAN Office Server update hub (`/api/v1/downloads/office-pos/latest`)
/// with SHA-256 verification and silent Inno Setup install; falls back to legacy `MagiqueBar.exe`
/// only when no `serverBaseUrl` is supplied.
Future<String?> platformForceUpdateDesktopPos({
  String? serverBaseUrl,
  String? currentVersion,
}) async {
  if (!Platform.isWindows) return null;

  if (serverBaseUrl != null && serverBaseUrl.trim().isNotEmpty) {
    final client = http.Client();
    try {
      final uri = _resolveUpdateUri(serverBaseUrl, '/api/v1/downloads/office-pos/latest');
      final response = await client.get(uri).timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return 'NO_UPDATE_ON_SERVER';
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic> || decoded['available'] != true) {
        return 'NO_UPDATE_ON_SERVER';
      }
      final update = OfficePosUpdateInfo.fromJson(decoded);
      if (update.version.isEmpty || !RegExp(r'^[a-f0-9]{64}$').hasMatch(update.sha256)) {
        return 'NO_UPDATE_ON_SERVER';
      }
      if (currentVersion != null && currentVersion.isNotEmpty && !update.isNewerThan(currentVersion)) {
        return 'UP_TO_DATE';
      }
      final file = await downloadAndVerifyOfficePosInstaller(
        serverBaseUrl: serverBaseUrl,
        update: update,
        client: client,
      );
      await launchVerifiedOfficePosInstaller(file);
      return 'LAUNCHED';
    } on FormatException catch (e) {
      return 'ERROR:${e.message}';
    } catch (e) {
      return 'ERROR:$e';
    } finally {
      client.close();
    }
  }

  final localAppData = Platform.environment['LOCALAPPDATA'] ?? '';
  if (localAppData.isEmpty) return 'ERROR:LOCALAPPDATA_NOT_FOUND';

  // Legacy cloud launcher fallback
  try {
    final marker = File('$localAppData\\Magique\\BarPOS\\last_check.txt');
    if (await marker.exists()) await marker.delete();
  } catch (_) {}

  final candidates = <String>[
    '$localAppData\\Programs\\Magique Bar POS\\MagiqueBar.exe',
    'C:\\Program Files\\Magique Bar POS\\MagiqueBar.exe',
    'C:\\Program Files (x86)\\Magique Bar POS\\MagiqueBar.exe',
  ];

  String? launcherPath;
  for (final path in candidates) {
    if (await File(path).exists()) {
      launcherPath = path;
      break;
    }
  }

  if (launcherPath == null) return 'RESET_ONLY';

  try {
    await Process.start(
      launcherPath,
      const [],
      workingDirectory: File(launcherPath).parent.path,
      mode: ProcessStartMode.detached,
    );
    Future<void>.delayed(const Duration(milliseconds: 250), () => exit(0));
    return 'LAUNCHED';
  } catch (e) {
    return 'ERROR:$e';
  }
}
