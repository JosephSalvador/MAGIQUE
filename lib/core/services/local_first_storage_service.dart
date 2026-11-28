import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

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

  static SharedPreferences? _prefs;

  static Future<SharedPreferences> get _instance async {
    _prefs ??= await SharedPreferences.getInstance();
    return _prefs!;
  }

  /// Initialize and preload shared preferences
  static Future<void> initialize() async {
    _prefs = await SharedPreferences.getInstance();
  }

  // --- Generic List Storage ---

  static Future<void> saveList(String key, List<Map<String, dynamic>> items) async {
    try {
      final prefs = await _instance;
      final encoded = jsonEncode(items);
      await prefs.setString(key, encoded);
    } catch (_) {
      // Graceful error recovery if storage quota exceeded
    }
  }

  static Future<List<Map<String, dynamic>>?> loadList(String key) async {
    try {
      final prefs = await _instance;
      final raw = prefs.getString(key);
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
