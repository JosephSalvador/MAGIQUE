import '../constants/app_version.dart';

class AppReleaseItem {
  final String appId;
  final String name;
  final String subtitle;
  final String packageId;
  final String version;
  final int? sizeBytes;
  final String? sha256;
  final DateTime? updatedAtUtc;
  final String downloadUrl;
  final String webUrl;
  final List<String> roles;
  final int minAndroidSdk;
  final bool available;

  const AppReleaseItem({
    required this.appId,
    required this.name,
    required this.subtitle,
    required this.packageId,
    required this.version,
    this.sizeBytes,
    this.sha256,
    this.updatedAtUtc,
    required this.downloadUrl,
    required this.webUrl,
    this.roles = const [],
    this.minAndroidSdk = 21,
    this.available = false,
  });

  factory AppReleaseItem.fromJson(Map<String, dynamic> json) {
    final rawRoles = json['roles'];
    return AppReleaseItem(
      appId: (json['appId'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      subtitle: (json['subtitle'] ?? '').toString(),
      packageId: (json['packageId'] ?? '').toString(),
      version: (json['version'] ?? AppVersion.version).toString(),
      sizeBytes: json['sizeBytes'] is num ? (json['sizeBytes'] as num).toInt() : null,
      sha256: json['sha256']?.toString(),
      updatedAtUtc: json['updatedAtUtc'] != null
          ? DateTime.tryParse(json['updatedAtUtc'].toString())
          : null,
      downloadUrl: (json['downloadUrl'] ?? '').toString(),
      webUrl: (json['webUrl'] ?? '').toString(),
      roles: rawRoles is List
          ? rawRoles.map((e) => e.toString()).toList(growable: false)
          : const [],
      minAndroidSdk: json['minAndroidSdk'] is num
          ? (json['minAndroidSdk'] as num).toInt()
          : 21,
      available: json['available'] == true,
    );
  }

  String get formattedSize {
    final bytes = sizeBytes;
    if (bytes == null || bytes <= 0) return '—';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(0)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  String get shortSha256 {
    final hash = sha256?.trim() ?? '';
    if (hash.length <= 12) return hash;
    return '${hash.substring(0, 8)}...${hash.substring(hash.length - 4)}';
  }

  /// Compares semantic MAJOR.MINOR.PATCH (ignoring optional '+build' suffix unless equal semver).
  bool isNewerThan(String currentVersion) {
    final remoteParts = _parseSemver(version);
    final localParts = _parseSemver(currentVersion);
    for (var i = 0; i < 3; i++) {
      if (remoteParts[i] > localParts[i]) return true;
      if (remoteParts[i] < localParts[i]) return false;
    }
    return remoteParts[3] > localParts[3];
  }

  static List<int> _parseSemver(String raw) {
    final plusSplit = raw.trim().split('+');
    final core = plusSplit.first.replaceFirst(RegExp(r'^[vV]'), '').split('-').first;
    final buildNum = plusSplit.length > 1 ? (int.tryParse(plusSplit[1]) ?? 0) : 0;
    final segments = core.split('.');
    int part(int idx) => idx < segments.length ? (int.tryParse(segments[idx]) ?? 0) : 0;
    return [part(0), part(1), part(2), buildNum];
  }
}

class AppReleasesCatalog {
  final String environment;
  final String channel;
  final DateTime? updatedAtUtc;
  final String? publicMediaBaseUrl;
  final List<AppReleaseItem> apps;
  final bool isFromFallback;

  const AppReleasesCatalog({
    required this.environment,
    required this.channel,
    this.updatedAtUtc,
    this.publicMediaBaseUrl,
    required this.apps,
    this.isFromFallback = false,
  });

  factory AppReleasesCatalog.fromJson(Map<String, dynamic> json) {
    final rawApps = json['apps'];
    return AppReleasesCatalog(
      environment: (json['environment'] ?? 'Staging').toString(),
      channel: (json['channel'] ?? 'staging').toString(),
      updatedAtUtc: json['updatedAtUtc'] != null
          ? DateTime.tryParse(json['updatedAtUtc'].toString())
          : null,
      publicMediaBaseUrl: json['publicMediaBaseUrl']?.toString(),
      apps: rawApps is List
          ? rawApps
              .whereType<Map>()
              .map((m) => AppReleaseItem.fromJson(Map<String, dynamic>.from(m)))
              .toList(growable: false)
          : const [],
      isFromFallback: false,
    );
  }

  AppReleaseItem? findApp(String appId) {
    final target = appId.trim().toLowerCase();
    for (final app in apps) {
      if (app.appId.toLowerCase() == target) return app;
    }
    return null;
  }

  factory AppReleasesCatalog.fallbackForBaseUrl(String baseUrl) {
    final cleanBase = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final isStaging = cleanBase.contains('staging') || cleanBase.contains('localhost');
    final portalWeb = isStaging
        ? 'https://staging.magique-business-os.pages.dev'
        : 'https://magique.joberthix.xyz';
    final clientWeb = isStaging
        ? 'https://staging.magique-client-portal.pages.dev'
        : 'https://clients.joberthix.xyz';

    return AppReleasesCatalog(
      environment: isStaging ? 'Staging' : 'Production',
      channel: isStaging ? 'staging' : 'prod',
      apps: [
        AppReleaseItem(
          appId: 'magique-pos',
          name: 'Magique POS',
          subtitle: 'Hospitality Bar Counter, Cashier Settlement & BDS Queue',
          packageId: 'com.magiquegroup.pos',
          version: AppVersion.version,
          downloadUrl: '$cleanBase/api/v1/downloads/apk/magique-pos',
          webUrl: portalWeb,
          roles: const ['Cashier / Bar Attendant', 'Bar Operations Manager', 'Kitchen / Bar Display'],
        ),
        AppReleaseItem(
          appId: 'magique-ops',
          name: 'Magique Field Ops',
          subtitle: 'QR Asset Dispatch, Return Check-In, Custody & Offline Sync',
          packageId: 'com.magiquegroup.ops',
          version: AppVersion.version,
          downloadUrl: '$cleanBase/api/v1/downloads/apk/magique-ops',
          webUrl: portalWeb,
          roles: const ['Technician', 'Asset Store Keeper', 'Inventory Auditor'],
        ),
        AppReleaseItem(
          appId: 'magique-client',
          name: 'Magique Client',
          subtitle: 'Self-Service Bookings, Event Quotes & Invoice Payments',
          packageId: 'com.magiquegroup.client',
          version: AppVersion.version,
          downloadUrl: '$cleanBase/api/v1/downloads/apk/magique-client',
          webUrl: clientWeb,
          roles: const ['External Client', 'Corporate Event Partner'],
        ),
      ],
      isFromFallback: true,
    );
  }
}
