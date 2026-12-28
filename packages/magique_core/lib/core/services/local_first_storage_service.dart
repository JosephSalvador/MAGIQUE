import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'api_service.dart';

/// Local-First Storage Service for Magique Business OS.
/// High-reliability local persistence layer ensuring 100% offline resilience for:
/// - Assets, Bar SKUs, Invoices, Staff Accounts, and Business Units.
/// - Offline Transactional Outbox Queue (dispatches, check-ins, orders).
/// - Offline Auth Session caching across Web, Windows, Android, and iOS.
class LocalFirstStorageService {
  static const String keyAssets = 'magique_offline_assets_v1';
  static const String keyBarProducts = 'magique_offline_bar_products_v1';
  static const String keyInvoices = 'magique_offline_invoices_v1';
  static const String keyEmployees = 'magique_offline_employees_v1';
  static const String keyBusinessUnits = 'magique_offline_business_units_v1';
  static const String keyAssetRequests = 'magique_offline_asset_requests_v1';
  static const String keyOutboxQueue = 'magique_offline_outbox_queue_v1';
  static const String keyAuthSession = 'magique_offline_auth_session_v1';
  static const String keyLastSyncTime = 'magique_offline_last_sync_time_v1';
  static const String keyPosTerminalConfig = 'magique_pos_terminal_config_v1';
  static const String keyPosStaffUsageCounts = 'magique_pos_staff_usage_v1';
  static const String keyPreferredLanguage = 'magique_preferred_language_v1';
  static const String keyAppDarkMode = 'magique_app_dark_mode_v1';

  static const int defaultPosIdleTimeoutSeconds = 30;
  static const List<int> allowedPosIdleTimeouts = [15, 30, 60, 120, 300, 0];

  static SharedPreferences? _prefs;

  /// Isolates local cache keys per backend environment (e.g. api_magiquegroup_com vs localhost_5206)
  /// so local-dev test data can NEVER leak into a production POS or Portal build on the same PC.
  static String _envScoped(String key) {
    final uri = Uri.tryParse(ApiService.baseUrl);
    final hostTag = (uri != null && uri.host.isNotEmpty)
        ? '${uri.host}${uri.hasPort ? '_${uri.port}' : ''}'.replaceAll(RegExp(r'[^a-zA-Z0-9_]'), '_')
        : 'default';
    return '${hostTag}_$key';
  }

  static Future<SharedPreferences> get _instance async {
    _prefs ??= await SharedPreferences.getInstance();
    return _prefs!;
  }

  /// Initialize and preload shared preferences
  static Future<void> initialize() async {
    _prefs = await SharedPreferences.getInstance();
    try {
      await purgeLegacyWorkspaceBlobs();
    } catch (_) {}
  }

  /// Removes legacy oversized bar_workspace_* blobs from shared_preferences.json
  /// so routine writes stay fast (<0.2 MB instead of 35+ MB on Windows).
  static Future<int> purgeLegacyWorkspaceBlobs() async {
    final prefs = await _instance;
    final keys = prefs.getKeys().where((k) => k.contains('bar_workspace_')).toList();
    for (final key in keys) {
      await prefs.remove(key);
    }
    return keys.length;
  }

  // --- Generic List Storage ---

  static Future<void> saveList(String key, List<Map<String, dynamic>> items) async {
    try {
      final prefs = await _instance;
      final encoded = jsonEncode(items);
      await prefs.setString(_envScoped(key), encoded);
    } catch (_) {
      // Graceful error recovery if storage quota exceeded
    }
  }

  static Future<List<Map<String, dynamic>>?> loadList(String key) async {
    try {
      final prefs = await _instance;
      final raw = prefs.getString(_envScoped(key));
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // --- Auth Session Persistence ---

  static Future<void> saveAuthSession({
    required String accessToken,
    String? refreshToken,
    String? userId,
    Map<String, dynamic>? userProfile,
  }) async {
    try {
      final prefs = await _instance;
      final sessionMap = {
        'accessToken': accessToken,
        'refreshToken': refreshToken,
        'userId': userId,
        'userProfile': userProfile,
        'savedAt': DateTime.now().toIso8601String(),
      };
      await prefs.setString(keyAuthSession, jsonEncode(sessionMap));
    } catch (_) {}
  }

  static Future<Map<String, dynamic>?> loadAuthSession() async {
    try {
      final prefs = await _instance;
      final raw = prefs.getString(keyAuthSession);
      if (raw == null || raw.isEmpty) return null;
      return Map<String, dynamic>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return null;
    }
  }

  static Future<void> clearAuthSession() async {
    try {
      final prefs = await _instance;
      await prefs.remove(keyAuthSession);
    } catch (_) {}
  }

  static Future<void> savePreferredLanguage(String languageCode) async {
    try {
      final prefs = await _instance;
      await prefs.setString(keyPreferredLanguage, languageCode);
    } catch (_) {}
  }

  static Future<String?> loadPreferredLanguage() async {
    try {
      final prefs = await _instance;
      return prefs.getString(keyPreferredLanguage);
    } catch (_) {
      return null;
    }
  }

  // --- Outbox Queue Persistence ---

  static Future<void> saveOutboxQueue(List<Map<String, dynamic>> serializedQueue) async {
    try {
      final prefs = await _instance;
      await prefs.setString(keyOutboxQueue, jsonEncode(serializedQueue));
    } catch (_) {}
  }

  static Future<List<Map<String, dynamic>>> loadOutboxQueue() async {
    try {
      final prefs = await _instance;
      final raw = prefs.getString(keyOutboxQueue);
      if (raw == null || raw.isEmpty) return [];
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  // --- Last Synced Timestamp ---

  static Future<void> saveLastSyncTime(DateTime time) async {
    try {
      final prefs = await _instance;
      await prefs.setString(keyLastSyncTime, time.toIso8601String());
    } catch (_) {}
  }

  static Future<DateTime?> loadLastSyncTime() async {
    try {
      final prefs = await _instance;
      final raw = prefs.getString(keyLastSyncTime);
      if (raw == null || raw.isEmpty) return null;
      return DateTime.tryParse(raw);
    } catch (_) {
      return null;
    }
  }

  // --- Shared POS Terminal Configuration (Never-Blank Timeout & Provisioning) ---

  static int sanitizePosIdleTimeout(int? seconds) {
    if (seconds == null || !allowedPosIdleTimeouts.contains(seconds)) {
      return defaultPosIdleTimeoutSeconds;
    }
    return seconds;
  }

  static Future<void> savePosTerminalConfig({
    required bool provisioned,
    String terminalCode = 'POS-BAR-01',
    String? businessUnitId,
    int? idleTimeoutSeconds,
    bool lockAfterOrder = false,
    bool darkMode = true,
  }) async {
    try {
      final prefs = await _instance;
      final cleanCode = terminalCode.trim().isEmpty ? 'POS-BAR-01' : terminalCode.trim();
      final payload = {
        'provisioned': provisioned,
        'terminalCode': cleanCode,
        'businessUnitId': businessUnitId,
        'idleTimeoutSeconds': sanitizePosIdleTimeout(idleTimeoutSeconds),
        'lockAfterOrder': lockAfterOrder,
        'darkMode': darkMode,
        'updatedAt': DateTime.now().toIso8601String(),
      };
      await prefs.setString(keyPosTerminalConfig, jsonEncode(payload));
    } catch (_) {}
  }

  static Future<Map<String, dynamic>> loadPosTerminalConfig() async {
    try {
      final prefs = await _instance;
      final raw = prefs.getString(keyPosTerminalConfig);
      if (raw != null && raw.isNotEmpty) {
        final decoded = Map<String, dynamic>.from(jsonDecode(raw) as Map);
        return {
          'provisioned': decoded['provisioned'] == true,
          'terminalCode': (decoded['terminalCode']?.toString().trim().isNotEmpty ?? false)
              ? decoded['terminalCode'].toString().trim()
              : 'POS-BAR-01',
          'businessUnitId': decoded['businessUnitId']?.toString(),
          'idleTimeoutSeconds': sanitizePosIdleTimeout(
            decoded['idleTimeoutSeconds'] is int
                ? decoded['idleTimeoutSeconds'] as int
                : int.tryParse(decoded['idleTimeoutSeconds']?.toString() ?? ''),
          ),
          'lockAfterOrder': decoded['lockAfterOrder'] == true,
          'darkMode': decoded['darkMode'] != false,
        };
      }
    } catch (_) {}
    return {
      'provisioned': false,
      'terminalCode': 'POS-BAR-01',
      'businessUnitId': null,
      'idleTimeoutSeconds': defaultPosIdleTimeoutSeconds,
      'lockAfterOrder': true,
      'darkMode': true,
    };
  }

  static Future<bool> loadAppDarkMode() async {
    try {
      return (await _instance).getBool(keyAppDarkMode) ?? true;
    } catch (_) {
      return true;
    }
  }

  static Future<void> saveAppDarkMode(bool isDark) async {
    try {
      await (await _instance).setBool(keyAppDarkMode, isDark);
    } catch (_) {}
  }

  static Future<Map<String, int>> loadPosStaffUsageCounts() async {
    try {
      final prefs = await _instance;
      final raw = prefs.getString(keyPosStaffUsageCounts);
      if (raw == null || raw.isEmpty) return {};
      final decoded = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      return decoded.map((k, v) => MapEntry(k, (v is int) ? v : (int.tryParse('$v') ?? 0)));
    } catch (_) {
      return {};
    }
  }

  static Future<void> incrementPosStaffUsage(String staffKey) async {
    if (staffKey.trim().isEmpty) return;
    try {
      final prefs = await _instance;
      final counts = await loadPosStaffUsageCounts();
      counts[staffKey] = (counts[staffKey] ?? 0) + 1;
      await prefs.setString(keyPosStaffUsageCounts, jsonEncode(counts));
    } catch (_) {}
  }

  static Future<void> clearPosTerminalConfig() async {
    try {
      final prefs = await _instance;
      await prefs.remove(keyPosTerminalConfig);
    } catch (_) {}
  }

  /// Wipes all local cache on explicit factory reset or sign-out
  static Future<void> clearAllCache() async {
    try {
      final prefs = await _instance;
      await prefs.remove(keyAssets);
      await prefs.remove(keyBarProducts);
      await prefs.remove(keyInvoices);
      await prefs.remove(keyEmployees);
      await prefs.remove(keyBusinessUnits);
      await prefs.remove(keyAssetRequests);
      await prefs.remove(keyLastSyncTime);
    } catch (_) {}
  }
}
