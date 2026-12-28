import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart' show compute;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/app_release_models.dart';
import 'bar_offline_till.dart';
import 'local_first_storage_service.dart';

Map<String, dynamic> _decodeWorkspace(String body) => jsonDecode(body) as Map<String, dynamic>;

class ApiService {
  static final _workspaceCache = <String, Map<String, dynamic>>{};
  static final _workspaceRequests = <String, Future<Map<String, dynamic>?>>{};
  static http.Client? _sharedClient;
  static http.Client get _client => _sharedClient ??= http.Client();
  static void resetHttpClient() {
    _sharedClient?.close();
    _sharedClient = null;
  }

  static final _workspaceFailures = <String, String>{};
  static Future<bool>? _healthProbe;
  static Future<bool> apiReachable() {
    if (_healthProbe != null) return _healthProbe!;
    final probe = () async {
      try {
        final response = await _client.get(Uri.parse('$baseUrl/health')).timeout(const Duration(seconds: 3));
        return response.statusCode >= 200 && response.statusCode < 500;
      } catch (_) { return false; }
    }();
    _healthProbe = probe;
    return probe.whenComplete(() { if (identical(_healthProbe, probe)) _healthProbe = null; });
  }
  static String? barWorkspaceFailure({String? businessUnitId}) => _workspaceFailures[_workspaceKey(businessUnitId)];
  static String _workspaceKey(String? unit) => '$baseUrl|$_currentUserId|${unit ?? "default"}';
  static Map<String, dynamic>? cachedBarWorkspace({String? businessUnitId}) =>
      _currentUserId == null ? null : _workspaceCache[_workspaceKey(businessUnitId)];

  static String _workspaceDiskKey(String user, String? unit) =>
      'bar_workspace_${base64Url.encode(utf8.encode('$baseUrl|$user|${unit ?? "default"}'))}';

  static Future<Map<String, dynamic>?> loadSavedBarWorkspace() async {
    final user = _currentUserId;
    if (user == null || user.isEmpty) return null;
    final rows = await LocalFirstStorageService.loadList(_workspaceDiskKey(user, null));
    if (_currentUserId != user || rows == null || rows.isEmpty) return null;
    return rows.first;
  }
  static Future<Map<String, dynamic>> offlineStockSources(String unit) async {
    final response = await _authenticatedRequest(() => http.get(
      Uri.parse('$baseUrl/api/v1/bar/offline-stock/$unit'), headers: _headers()).timeout(const Duration(seconds: 20)));
    if (response.statusCode != 200) throw StateError(_extractError(response, 'Could not load stock.'));
    return jsonDecode(response.body) as Map<String, dynamic>;
  }
  static bool get usingLocalBarWorkspace => BarOfflineTill.instance.localMode;
  static Future<Map<String, dynamic>> verifyTerminalPrinter(String venue, String pin, String? station) async {
    try {
      final result = await _authenticatedRequest(() => http.post(
          Uri.parse(venue.isEmpty ? '$baseUrl/api/v1/bar/terminal-printer/verify'
              : '$baseUrl/api/v1/bar/terminal-printer/$venue/verify'), headers: _headers(),
        body: jsonEncode({'pin': pin, 'stationId': station})).timeout(const Duration(seconds: 15)));
      if (result.statusCode == 200) return jsonDecode(result.body) as Map<String, dynamic>;
      return {'error': _extractError(result, 'Manager authorization failed.')};
    } catch (_) { return {'error': 'Network unavailable.'}; }
  }
  static Future<Map<String, dynamic>> splitBills(String order, {String? action, Object? body, bool remove = false}) async {
    if (usingLocalBarWorkspace) return {'error': 'Split bills require a connection.'};
    final url = Uri.parse('$baseUrl/api/v1/bar/orders/$order/splits${action == null ? '' : '/$action'}');
    try {
      final response = await _authenticatedRequest(() => (remove
          ? http.delete(url, headers: _headers())
          : body == null ? http.get(url, headers: _headers())
          : http.post(url, headers: _headers(), body: jsonEncode(body))).timeout(const Duration(seconds: 20)));
      if (response.statusCode == 200) return jsonDecode(response.body) as Map<String, dynamic>;
      return {'error': _extractError(response, 'Could not update split bills.')};
    } catch (_) { return {'error': 'Network unavailable. Refresh before retrying.'}; }
  }
  static Future<Map<String, dynamic>> salesAnalytics(String venue, DateTime from, DateTime to) async {
    final url = Uri.parse('$baseUrl/api/v1/bar/sales-analytics/$venue').replace(queryParameters: {
      'fromUtc': from.toUtc().toIso8601String(), 'toUtc': to.toUtc().toIso8601String(),
    });
    try {
      final response = await _authenticatedRequest(() => http.get(url, headers: _headers()).timeout(const Duration(seconds: 20)));
      if (response.statusCode == 200) return jsonDecode(response.body) as Map<String, dynamic>;
      return {'error': _extractError(response, 'Sales analytics could not be loaded. Check your access.')};
    } catch (_) { return {'error': 'Network unavailable. Please refresh.'}; }
  }
  static Future<Map<String, dynamic>> kitchenBatches(String venue, {Map<String, dynamic>? batch}) async {
    final url = Uri.parse('$baseUrl/api/v1/bar/kitchen-batches/$venue');
    try {
      final response = await _authenticatedRequest(() => (batch == null
          ? http.get(url, headers: _headers())
          : http.post(url, headers: _headers(), body: jsonEncode(batch))).timeout(const Duration(seconds: 20)));
      if (response.statusCode == 200) return jsonDecode(response.body) as Map<String, dynamic>;
      return {'error': _extractError(response, 'Could not save or load kitchen portions.')};
    } catch (_) {
      return {'error': 'Network unavailable. Refresh before retrying.'};
    }
  }
  static Future<Map<String,dynamic>?> releaseFloorTables(String unit, String code, int revision, List<String> tables) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
        Uri.parse('$baseUrl/api/v1/bar/floor/$unit/release'), headers: _headers(),
        body: jsonEncode({'terminalCode': code, 'revision': revision, 'tableIds': tables}),
      ).timeout(const Duration(seconds: 8)));
      return response.statusCode == 200 ? jsonDecode(response.body) as Map<String,dynamic>? : null;
    } catch (_) { return null; }
  }

  static Future<Map<String, dynamic>> adjustStoreStock(String id, int delta, String reason, String pin) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
        Uri.parse('$baseUrl/api/v1/bar/stock-adjustments'), headers: _headers(),
        body: jsonEncode({'barProductId': id, 'deltaUnits': delta, 'reason': reason, 'pin': pin}),
      ).timeout(const Duration(seconds: 15)));
      return {'success': response.statusCode >= 200 && response.statusCode < 300,
        'error': _extractError(response, 'Stock adjustment failed')};
    } catch (_) { return {'success': false, 'error': 'Connection failed'}; }
  }

  static Future<bool> setStorePrice(String id, double price) async {
    final response = await _authenticatedRequest(() => http.post(
      Uri.parse('$baseUrl/api/v1/bar/products/$id/store-price'),
      headers: _headers(), body: jsonEncode({'priceTzs': price}),
    ).timeout(const Duration(seconds: 15)));
    return response.statusCode == 200;
  }

  static Future<Map<String, dynamic>> barOfflinePost(
    String path, Object body,
  ) async {
    if (!RegExp(r'^offline-(grant|journal|prepare|refresh|stock)/[0-9a-fA-F-]{36}$').hasMatch(path) &&
        !RegExp(r'^floor/[0-9a-fA-F-]{36}/(bind-device|device-release)$').hasMatch(path)) {
      throw ArgumentError('Invalid offline endpoint');
    }
    try {
      final journal = path.startsWith('offline-journal/') || path.startsWith('offline-refresh/') || path.endsWith('/device-release');
      Future<http.Response> send() => http.post(
        Uri.parse('$baseUrl/api/v1/bar/$path'), headers: _headers(requiresAuth: !journal), body: jsonEncode(body),
      ).timeout(const Duration(seconds: 20));
      final response = journal ? await send() : await _authenticatedRequest(send);
      if (response.statusCode == 200) return jsonDecode(response.body) as Map<String, dynamic>;
      return {'error': _extractError(response, 'Offline authorization or sync failed.'),
        'statusCode': response.statusCode};
    } catch (_) {
      return {'error': 'Network unavailable. Keep the journal and retry.'};
    }
  }
  // Configurable Backend API Base URL
  // Override at build time: flutter build web --dart-define=API_URL=https://magique-api.joberthix.xyz
  // Local dev default: http://localhost:5206 (Android Emulator: http://10.0.2.2:5206)
  static const bool isOfficeLanBuild = String.fromEnvironment('OFFICE_SERVER_URL') != '';
  static bool? debugOfficeLanModeOverride;
  static bool get isOfficeLanMode => debugOfficeLanModeOverride ?? isOfficeLanBuild;

  static const String defaultBaseUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: 'http://localhost:5206',
  );
  static String baseUrl = defaultBaseUrl;

  static Future<void> loadPosServerAddress() async {
    final prefs = await SharedPreferences.getInstance();
    final address = prefs.getString('pos_lan_server_address');
    if (address != null && validPosServerAddress(address)) baseUrl = address;
  }

  static Future<String?> savedPosServerAddress() async =>
      (await SharedPreferences.getInstance()).getString('pos_lan_server_address');

  static bool validPosServerAddress(String address) {
    final uri = Uri.tryParse(address);
    return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty &&
        uri.userInfo.isEmpty && !uri.hasQuery && !uri.hasFragment &&
        (uri.path.isEmpty || uri.path == '/');
  }

  static Future<String?> testPosServerAddress(String address) async {
    final clean = address.trim().replaceFirst(RegExp(r'/$'), '');
    if (!validPosServerAddress(clean)) return 'Enter a valid HTTPS address.';
    try {
      // This probe deliberately sends no session token or staff credentials.
      final response = await http.get(Uri.parse('$clean/health')).timeout(const Duration(seconds: 5));
      if (response.statusCode != 200) return 'HTTP ${response.statusCode}';
      final data = jsonDecode(response.body);
      return data is Map && data['status'] == 'healthy' && data['service'] == 'Magique Business OS API'
          ? null : 'Unexpected server response.';
    } catch (e) { return 'HTTPS check failed: $e'; }
  }

  static Future<void> savePosServerAddress(String address) async {
    final clean = address.trim().replaceFirst(RegExp(r'/$'), '');
    if (clean.isNotEmpty && !validPosServerAddress(clean)) {
      throw ArgumentError('Enter a valid HTTPS server address.');
    }
    final prefs = await SharedPreferences.getInstance();
    if (clean.isEmpty) {
      await prefs.remove('pos_lan_server_address');
    } else {
      await prefs.setString('pos_lan_server_address', clean);
    }
    final nextBaseUrl = clean.isEmpty ? defaultBaseUrl : clean;
    if (nextBaseUrl != baseUrl) {
      baseUrl = nextBaseUrl;
      resetHttpClient();
    } else {
      baseUrl = nextBaseUrl;
    }
  }

  // Google OAuth 2.0 Web Client ID
  static const String googleClientId = String.fromEnvironment(
    'GOOGLE_CLIENT_ID',
    defaultValue: '95174260227-e5tbegvvg9ur2hg9d4ro75r579p308ab.apps.googleusercontent.com',
  );

  static String? _authToken;
  static String? _refreshToken;
  static String? _currentUserId;
  static String? lastAssetError;
  static Future<bool>? _inFlightRefresh;
  static void Function()? onSessionExpired;

  static String? get authToken => _authToken;
  static String? get refreshToken => _refreshToken;
  static String? get currentUserId => _currentUserId;
  static bool get hasActiveSession => _authToken != null && _authToken!.isNotEmpty;

  static void setSessionTokens({
    required String accessToken,
    String? refreshToken,
    String? userId,
  }) {
    _authToken = accessToken;
    if (refreshToken != null && refreshToken.isNotEmpty) {
      _refreshToken = refreshToken;
    }
    if (userId != null && userId.isNotEmpty) {
      _currentUserId = userId;
    }
  }

  static void setAuthToken(String token) {
    _authToken = token;
  }

  static void clearAuthToken() {
    _workspaceCache.clear();
    _authToken = null;
    _refreshToken = null;
    _currentUserId = null;
    _inFlightRefresh = null;
  }

  static void setOfflineIdentity(String userId) {
    clearAuthToken();
    _currentUserId = userId;
  }

  static Map<String, String> _headers({bool requiresAuth = true}) {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (requiresAuth && _authToken != null) {
      headers['Authorization'] = 'Bearer $_authToken';
    }
    return headers;
  }

  static String _extractError(http.Response response, String fallback) {
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        return (decoded['message'] ?? decoded['error'] ?? decoded['detail'] ?? decoded['title'] ?? fallback).toString();
      }
    } catch (_) {}
    return '$fallback (${response.statusCode})';
  }

  /// Executes an authenticated request with single-flight automatic Refresh Token Rotation (RTR) on 401.
  static Future<http.Response> _authenticatedRequest(
    Future<http.Response> Function() requestFn,
  ) async {
    var response = await requestFn();
    if (response.statusCode == 401 && _refreshToken != null && _refreshToken!.isNotEmpty) {
      final refreshed = await refreshAccessToken();
      if (refreshed) {
        response = await requestFn();
      } else {
        onSessionExpired?.call();
      }
    }
    return response;
  }

  /// Refreshes expired short-lived JWT using the rotating Refresh Token.
  /// Shares one in-flight Future so concurrent 401s never double-submit a rotated token.
  static Future<bool> refreshAccessToken() async {
    if (_refreshToken == null || _refreshToken!.isEmpty) return false;
    if (_inFlightRefresh != null) return _inFlightRefresh!;

    final completer = Completer<bool>();
    _inFlightRefresh = completer.future;

    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/v1/auth/refresh'),
        headers: _headers(requiresAuth: false),
        body: jsonEncode({'refreshToken': _refreshToken}),
      ).timeout(const Duration(seconds: 8));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final newToken = (data['token'] ?? data['accessToken'])?.toString();
        final newRefresh = data['refreshToken']?.toString();
        if (newToken != null && newToken.isNotEmpty) {
          _authToken = newToken;
          if (newRefresh != null && newRefresh.isNotEmpty) {
            _refreshToken = newRefresh;
          }
          completer.complete(true);
          return true;
        }
      }
      clearAuthToken();
      completer.complete(false);
      return false;
    } catch (_) {
      completer.complete(false);
      return false;
    } finally {
      _inFlightRefresh = null;
    }
  }

  /// Explicitly revokes the current refresh token server-side and clears local session tokens.
  static Future<void> logoutAndRevoke() async {
    final tokenToRevoke = _refreshToken;
    final accessToken = _authToken;
    clearAuthToken();

    if (tokenToRevoke == null || tokenToRevoke.isEmpty || accessToken == null) {
      return;
    }

    try {
      await http.post(
        Uri.parse('$baseUrl/api/v1/auth/revoke'),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'Authorization': 'Bearer $accessToken',
        },
        body: jsonEncode({'refreshToken': tokenToRevoke}),
      ).timeout(const Duration(seconds: 5));
    } catch (_) {
      // Best-effort network revocation; local tokens are already cleared.
    }
  }

  // --- Auth & IAM Endpoints ---

  /// Silently retries transient network/502/503/504/timeout errors (up to 2 retries with backoff)
  /// so brief server restarts or Wi-Fi hiccups never surface as scary login errors.
  /// Never retries 4xx responses (e.g. wrong PIN / 401) so 3-strike security stays exact.
  static Future<http.Response> _postWithTransientRetry(
    Future<http.Response> Function() request, {
    Duration timeout = const Duration(seconds: 20),
  }) async {
    const delays = [Duration(milliseconds: 1000), Duration(milliseconds: 2500)];
    Object? lastError;
    for (var attempt = 0; attempt <= delays.length; attempt++) {
      try {
        final response = await request().timeout(timeout);
        if (response.statusCode != 502 && response.statusCode != 503 && response.statusCode != 504) {
          return response;
        }
        if (attempt == delays.length) return response;
      } catch (e) {
        lastError = e;
        if (attempt == delays.length) rethrow;
      }
      await Future<void>.delayed(delays[attempt]);
    }
    throw lastError ?? Exception('Request failed');
  }

  static Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    try {
      final response = await http.post(
          Uri.parse('$baseUrl/api/v1/auth/login'),
          headers: _headers(requiresAuth: false),
          body: jsonEncode({
            'email': email.trim(),
            'password': password,
          }),
        ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final token = (data['token'] ?? data['accessToken'])?.toString();
        final refresh = data['refreshToken']?.toString();
        final user = data['user'] as Map<String, dynamic>?;
        final userId = user?['id']?.toString();
        if (token != null && token.isNotEmpty) {
          setSessionTokens(accessToken: token, refreshToken: refresh, userId: userId);
        }
        return {'success': true, 'data': data};
      } else {
        return {'success': false, 'error': _extractError(response, 'Authentication failed')};
      }
    } on FormatException {
      return {'success': false, 'error': 'Invalid response from the login server. Please try again.'};
    } catch (_) {
      return {
        'success': false,
        'error': 'Network unreachable — please check your internet connection and try again.',
      };
    }
  }

  /// Authenticates using Google Single Sign-On (OIDC / OAuth 2.0).
  /// Enforces Closed-Door Zero-Trust: only pre-registered staff emails are admitted.
  static Future<Map<String, dynamic>> googleSsoLogin({
    String? email,
    String? idToken,
    String? googleSubjectId,
    String? deviceName,
    bool requestAccessIfUnregistered = false,
    String? phoneOrNote,
    String? fullName,
  }) async {
    try {
      final response = await _postWithTransientRetry(
        () => http.post(
          Uri.parse('$baseUrl/api/v1/auth/google-sso'),
          headers: _headers(requiresAuth: false),
          body: jsonEncode({
            if (email != null && email.isNotEmpty) 'email': email.trim().toLowerCase(),
            if (idToken != null && idToken.isNotEmpty) 'idToken': idToken,
            if (googleSubjectId != null && googleSubjectId.isNotEmpty) 'googleSubjectId': googleSubjectId,
            'deviceName': deviceName ?? 'Magique Workstation Client',
            if (requestAccessIfUnregistered) 'requestAccessIfUnregistered': true,
            if (phoneOrNote != null && phoneOrNote.trim().isNotEmpty) 'phoneOrNote': phoneOrNote.trim(),
            if (fullName != null && fullName.trim().isNotEmpty) 'fullName': fullName.trim(),
          }),
        ),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final token = (data['token'] ?? data['accessToken'])?.toString();
        final refresh = data['refreshToken']?.toString();
        final user = data['user'] as Map<String, dynamic>?;
        final userId = user?['id']?.toString();
        if (token != null && token.isNotEmpty) {
          setSessionTokens(accessToken: token, refreshToken: refresh, userId: userId);
        }
        return {
          'success': true,
          'data': data,
          'requiresPinSetup': data['requiresPinSetup'] == true,
        };
      } else {
        Map<String, dynamic>? errBody;
        try {
          final parsed = jsonDecode(response.body);
          if (parsed is Map<String, dynamic>) errBody = parsed;
        } catch (_) {}
        return {
          'success': false,
          'error': _extractError(response, 'Google Sign-In failed'),
          if (errBody?['canRequestAccess'] == true) 'canRequestAccess': true,
          if (errBody?['googleEmail'] != null) 'googleEmail': errBody!['googleEmail'].toString(),
          if (errBody?['googleName'] != null) 'googleName': errBody!['googleName'].toString(),
        };
      }
    } catch (_) {
      return {
        'success': false,
        'error': 'Network unreachable — please check your internet connection and try again.',
      };
    }
  }

  /// Workstation & Bar/Stoo Terminal quick PIN authentication (for shared touch tablets).
  static Future<Map<String, dynamic>> terminalPinLogin({
    required String employeeCodeOrEmail,
    required String pin,
    String? terminalCode,
    String? selectedRole,
    String? terminalBusinessUnitId,
    String? terminalDeviceToken,
    bool applySession = true,
  }) async {
    try {
      final payload = <String, dynamic>{
        'employeeCodeOrEmail': employeeCodeOrEmail.trim(),
        'pin': pin.trim(),
        'terminalCode': terminalCode ?? 'POS-BAR-SHARED',
      };
      if (selectedRole != null && selectedRole.trim().isNotEmpty) {
        payload['selectedRole'] = selectedRole.trim();
      }
      if (terminalBusinessUnitId != null && terminalBusinessUnitId.trim().isNotEmpty) {
        payload['terminalBusinessUnitId'] = terminalBusinessUnitId.trim();
      }
      if (terminalDeviceToken != null && terminalDeviceToken.trim().isNotEmpty) {
        payload['terminalDeviceToken'] = terminalDeviceToken.trim();
      }
      final response = await _client.post(
          Uri.parse('$baseUrl/api/v1/auth/terminal-pin-login'),
          headers: _headers(requiresAuth: false),
          body: jsonEncode(payload),
        ).timeout(const Duration(seconds: 20));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final token = (data['token'] ?? data['accessToken'])?.toString();
        final refresh = data['refreshToken']?.toString();
        final user = data['user'] as Map<String, dynamic>?;
        final userId = user?['id']?.toString();
        if (applySession && token != null && token.isNotEmpty) {
          setSessionTokens(accessToken: token, refreshToken: refresh, userId: userId);
        }
        return {'success': true, 'data': data};
      } else {
        return {'success': false, 'error': _extractError(response, 'Terminal PIN login failed')};
      }
    } on TimeoutException {
      return {
        'success': false,
        'offlineEligible': true,
        'error': 'Login server is taking longer to respond. Offline access may be available.',
      };
    } on http.ClientException {
      return {
        'success': false,
        'offlineEligible': true,
        'error': 'No internet connection — check Wi-Fi or switch to Offline Till and try again.',
      };
    } catch (_) {
      return {'success': false, 'error': 'Terminal PIN login could not be completed.'};
    }
  }

  /// 1-Step Quick PIN login (no need to tap name first when PIN is unique at the venue).
  static Future<Map<String, dynamic>> terminalQuickPinLogin({
    required String pin,
    String? terminalCode,
    String? selectedRole,
    String? terminalBusinessUnitId,
    String? terminalDeviceToken,
    bool applySession = true,
  }) async {
    try {
      final payload = <String, dynamic>{
        'pin': pin.trim(),
        'terminalCode': terminalCode ?? 'POS-BAR-SHARED',
      };
      if (selectedRole != null && selectedRole.trim().isNotEmpty) {
        payload['selectedRole'] = selectedRole.trim();
      }
      if (terminalBusinessUnitId != null && terminalBusinessUnitId.trim().isNotEmpty) {
        payload['terminalBusinessUnitId'] = terminalBusinessUnitId.trim();
      }
      if (terminalDeviceToken != null && terminalDeviceToken.trim().isNotEmpty) {
        payload['terminalDeviceToken'] = terminalDeviceToken.trim();
      }
      final response = await _client.post(
          Uri.parse('$baseUrl/api/v1/auth/terminal-quick-pin-login'),
          headers: _headers(requiresAuth: false),
          body: jsonEncode(payload),
        ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final token = (data['token'] ?? data['accessToken'])?.toString();
        final refresh = data['refreshToken']?.toString();
        final user = data['user'] as Map<String, dynamic>?;
        final userId = user?['id']?.toString();
        if (applySession && token != null && token.isNotEmpty) {
          setSessionTokens(accessToken: token, refreshToken: refresh, userId: userId);
        }
        return {'success': true, 'data': data};
      }
      if (response.statusCode == 409) {
        return {
          'success': false,
          'ambiguous': true,
          'error': _extractError(response, 'PIN inafanana na ya mfanyakazi mwingine. Gusa jina lako kushoto kwanza.'),
        };
      }
      return {'success': false, 'error': _extractError(response, 'PIN haijatambulika. Gusa jina lako kushoto au jaribu tena.')};
    } on TimeoutException {
      return {
        'success': false,
        'offlineEligible': true,
        'error': 'Login server is taking longer to respond. Offline access may be available.',
      };
    } on http.ClientException {
      return {
        'success': false,
        'offlineEligible': true,
        'error': 'Server ya ofisi haifikiki kwa sasa. Angalia mtandao wa LAN.',
      };
    } catch (_) {
      return {'success': false, 'error': 'Quick PIN login could not be completed.'};
    }
  }

  /// Sets initial 4-digit Security PIN for staff onboarding via Google SSO.
  static Future<Map<String, dynamic>> setInitialPin({
    required String pin,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/auth/set-initial-pin'),
            headers: _headers(),
            body: jsonEncode({'pin': pin.trim()}),
          ).timeout(const Duration(seconds: 8)));

      if (response.statusCode == 200) {
        return {'success': true};
      }
      return {'success': false, 'error': _extractError(response, 'Setting Security PIN failed')};
    } catch (_) {
      return {'success': false, 'error': 'Network error while setting Security PIN.'};
    }
  }

  static Future<Map<String, dynamic>> register({
    required String fullName,
    required String email,
    String? phoneNumber,
    String? desiredDepartment,
    String? desiredBusinessUnitId,
    required String password,
    String? pin,
  }) async {
    try {
      final body = <String, dynamic>{
        'fullName': fullName.trim(),
        'email': email.trim(),
        'password': password,
      };
      if (phoneNumber != null && phoneNumber.trim().isNotEmpty) {
        body['phoneNumber'] = phoneNumber.trim();
      }
      if (desiredDepartment != null && desiredDepartment.trim().isNotEmpty) {
        body['desiredDepartment'] = desiredDepartment.trim();
      }
      if (desiredBusinessUnitId != null && desiredBusinessUnitId.trim().isNotEmpty) {
        body['desiredBusinessUnitId'] = desiredBusinessUnitId.trim();
      }
      if (pin != null && pin.trim().isNotEmpty) {
        body['pin'] = pin.trim();
      }

      final response = await http.post(
        Uri.parse('$baseUrl/api/v1/auth/register'),
        headers: _headers(requiresAuth: false),
        body: jsonEncode(body),
      ).timeout(const Duration(seconds: 8));

      if (response.statusCode == 201 || response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return {'success': true, 'data': data};
      } else {
        return {'success': false, 'error': _extractError(response, 'Registration failed')};
      }
    } catch (_) {
      return {
        'success': false,
        'error': 'Could not connect to authentication server at $baseUrl.',
      };
    }
  }

  /// Directly invites and provisions an active staff member (Administrator / Managing Director only).
  /// Bypasses holding queue and immediately provisions an Active account ready for Google SSO.
  static Future<Map<String, dynamic>> inviteStaff({
    required String fullName,
    required String email,
    required String department,
    required String businessUnitId,
    String? role,
    String? password,
    String? initialPin,
    List<String>? secondaryRoles,
    List<String>? additionalBusinessUnitIds,
  }) async {
    try {
      final body = <String, dynamic>{
        'fullName': fullName.trim(),
        'email': email.trim(),
        'department': department.trim(),
        'businessUnitId': businessUnitId.trim(),
      };
      if (role != null && role.trim().isNotEmpty) {
        body['role'] = role.trim();
      }
      if (secondaryRoles != null && secondaryRoles.isNotEmpty) {
        body['secondaryRoles'] = secondaryRoles;
      }
      if (additionalBusinessUnitIds != null && additionalBusinessUnitIds.isNotEmpty) {
        body['additionalBusinessUnitIds'] = additionalBusinessUnitIds;
      }
      if (password != null && password.isNotEmpty) {
        body['password'] = password;
      }
      if (initialPin != null && initialPin.trim().isNotEmpty) {
        body['initialPin'] = initialPin.trim();
      }

      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/users/invite'),
            headers: _headers(),
            body: jsonEncode(body),
          ).timeout(const Duration(seconds: 8)));

      if (response.statusCode == 201 || response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return {'success': true, 'data': data};
      } else {
        return {'success': false, 'error': _extractError(response, 'Staff invitation failed')};
      }
    } catch (_) {
      return {
        'success': false,
        'error': 'Could not connect to server at $baseUrl.',
      };
    }
  }

  /// Verifies a staff member's 4-digit Argon2id PIN server-side (enforces 3-attempt lockout).
  static Future<Map<String, dynamic>> verifyPin({
    String? userId,
    required String pin,
  }) async {
    try {
      final targetUserId = (userId != null && userId.isNotEmpty)
          ? userId
          : (_currentUserId ?? '00000000-0000-0000-0000-000000000000');

      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/auth/verify-pin'),
            headers: _headers(),
            body: jsonEncode({'userId': targetUserId, 'pin': pin.trim()}),
          ).timeout(const Duration(seconds: 8)));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final ok = data['isSuccess'] == true;
        return {
          'success': ok,
          'isLocked': data['isLocked'] == true,
          'remainingAttempts': data['remainingAttempts'] ?? 0,
          'message': (data['message'] ?? (ok ? 'PIN verified.' : 'Invalid PIN.')).toString(),
        };
      }

      return {
        'success': false,
        'isLocked': false,
        'remainingAttempts': 0,
        'message': _extractError(response, 'PIN verification failed'),
      };
    } catch (_) {
      return {
        'success': false,
        'isLocked': false,
        'remainingAttempts': 0,
        'message': 'Could not reach server to verify Security PIN.',
      };
    }
  }

  /// Sets (first-time after login) or rotates the authenticated employee's own 4-digit PIN.
  /// Server strictly derives actor from JWT sub claim.
  static Future<Map<String, dynamic>> changePin({
    String? oldPin,
    String? currentPassword,
    required String newPin,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/auth/change-pin'),
            headers: _headers(),
            body: jsonEncode({
              'userId': _currentUserId ?? '00000000-0000-0000-0000-000000000000',
              'oldPin': oldPin?.trim(),
              if (currentPassword != null) 'currentPassword': currentPassword,
              'newPin': newPin.trim(),
            }),
          ).timeout(const Duration(seconds: 8)));

      if (response.statusCode == 200) {
        return {'success': true, 'message': 'Security PIN saved successfully.'};
      }
      return {'success': false, 'error': _extractError(response, 'Failed to save PIN')};
    } catch (_) {
      return {'success': false, 'error': 'Could not connect to server to save PIN.'};
    }
  }

  static Future<List<Map<String, dynamic>>?> fetchUsers({String? status}) async {
    try {
      final queryParam = status != null ? '?status=$status' : '';
      final response = await _authenticatedRequest(() => http
          .get(Uri.parse('$baseUrl/api/v1/users$queryParam'), headers: _headers())
          .timeout(const Duration(seconds: 6)));

      if (response.statusCode == 200) {
        final List<dynamic> list = jsonDecode(response.body);
        return list.cast<Map<String, dynamic>>();
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>> activateUser({
    required String userId,
    String? officialEmployeeCode,
    required String assignedRole,
    required String department,
    String? departmentId,
    required String businessUnitId,
    required String scope,
    required String officeLocation,
    required String adminPin,
    String userType = 'Employee',
  }) async {
    try {
      final payload = <String, dynamic>{
        'assignedRole': assignedRole,
        'department': department,
        'businessUnitId': businessUnitId,
        'scope': scope,
        'officeLocation': officeLocation,
        'adminPin': adminPin,
        'userType': userType,
      };
      if (officialEmployeeCode != null && officialEmployeeCode.trim().isNotEmpty) {
        payload['officialEmployeeCode'] = officialEmployeeCode.trim();
      }
      if (departmentId != null && departmentId.trim().isNotEmpty) {
        payload['departmentId'] = departmentId.trim();
      }

      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/users/$userId/activate'),
            headers: _headers(),
            body: jsonEncode(payload),
          ).timeout(const Duration(seconds: 8)));

      if (response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {'success': false, 'error': _extractError(response, 'Staff activation failed')};
    } catch (_) {
      return {'success': false, 'error': 'Network error while activating staff account.'};
    }
  }

  static Future<Map<String, dynamic>> rejectUser({
    required String userId,
    required String reason,
    required String adminPin,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/users/$userId/reject'),
            headers: _headers(),
            body: jsonEncode({'reason': reason, 'adminPin': adminPin}),
          ).timeout(const Duration(seconds: 8)));

      if (response.statusCode == 200) {
        return {'success': true};
      }
      return {'success': false, 'error': _extractError(response, 'Staff rejection failed')};
    } catch (_) {
      return {'success': false, 'error': 'Network error while rejecting registration.'};
    }
  }

  static Future<Map<String, dynamic>> unlockUser({
    required String userId,
    required String adminPin,
    required String reason,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/users/$userId/unlock'),
            headers: _headers(),
            body: jsonEncode({'adminPin': adminPin, 'reason': reason}),
          ).timeout(const Duration(seconds: 8)));

      if (response.statusCode == 200) {
        return {'success': true};
      }
      return {'success': false, 'error': _extractError(response, 'Account unlock failed')};
    } catch (_) {
      return {'success': false, 'error': 'Network error while unlocking account.'};
    }
  }

  static Future<Map<String, dynamic>> updateStaff({
    required String userId,
    String? fullName,
    String? phoneNumber,
    String? department,
    String? role,
    String? scope,
    String? businessUnitId,
    String? officeLocation,
    List<String>? secondaryRoles,
    List<String>? additionalBusinessUnitIds,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.put(
            Uri.parse('$baseUrl/api/v1/users/$userId'),
            headers: _headers(),
            body: jsonEncode({
              if (fullName != null) 'fullName': fullName.trim(),
              if (phoneNumber != null) 'phoneNumber': phoneNumber.trim(),
              if (department != null) 'department': department.trim(),
              if (role != null) 'role': role.trim(),
              if (scope != null) 'scope': scope.trim(),
              if (businessUnitId != null) 'businessUnitId': businessUnitId.trim(),
              if (officeLocation != null) 'officeLocation': officeLocation.trim(),
              if (secondaryRoles != null) 'secondaryRoles': secondaryRoles,
              if (additionalBusinessUnitIds != null) 'additionalBusinessUnitIds': additionalBusinessUnitIds,
            }),
          ).timeout(const Duration(seconds: 8)));

      if (response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {'success': false, 'error': _extractError(response, 'Staff update failed')};
    } catch (_) {
      return {'success': false, 'error': 'Network error while updating staff profile.'};
    }
  }

  /// Admin/Manager lock of an employee account with Step-Up PIN verification.
  static Future<Map<String, dynamic>> lockUser({
    required String userId,
    required String adminPin,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/users/$userId/lock'),
            headers: _headers(),
            body: jsonEncode({'adminPin': adminPin.trim()}),
          ).timeout(const Duration(seconds: 8)));
      if (response.statusCode == 200) {
        return {'success': true};
      }
      return {'success': false, 'error': _extractError(response, 'Failed to lock account')};
    } catch (_) {
      return {'success': false, 'error': 'Network error while locking account.'};
    }
  }

  /// Admin/Manager reset of another staff member's 4-digit PIN (no old PIN required).
  static Future<Map<String, dynamic>> adminResetStaffPin({
    required String userId,
    required String newPin,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/users/$userId/reset-pin'),
            headers: _headers(),
            body: jsonEncode({'newPin': newPin.trim()}),
          ).timeout(const Duration(seconds: 8)));
      if (response.statusCode == 200) {
        return {'success': true};
      }
      return {'success': false, 'error': _extractError(response, 'PIN reset failed')};
    } catch (_) {
      return {'success': false, 'error': 'Network error while resetting staff PIN.'};
    }
  }

  /// Auto-generates new one-time Password and/or 4-digit PIN for a staff member who forgot theirs.
  static Future<Map<String, dynamic>> adminResetStaffCredentials({
    required String userId,
    bool resetPassword = false,
    bool resetPin = false,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http
          .post(
            Uri.parse('$baseUrl/api/v1/users/$userId/reset-credentials'),
            headers: _headers(),
            body: jsonEncode({
              'resetPassword': resetPassword,
              'resetPin': resetPin,
            }),
          )
          .timeout(const Duration(seconds: 8)));
      if (response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {'success': false, 'error': _extractError(response, 'Credential reset failed')};
    } catch (_) {
      return {'success': false, 'error': 'Network error while resetting credentials.'};
    }
  }

  /// Fetches one-time initial credentials for staff who have not yet logged in/changed them.
  static Future<Map<String, dynamic>> getInitialCredentials({
    required String userId,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http
          .get(
            Uri.parse('$baseUrl/api/v1/users/$userId/initial-credentials'),
            headers: _headers(),
          )
          .timeout(const Duration(seconds: 8)));
      if (response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {
        'success': false,
        'error': _extractError(response, 'Initial credentials no longer available'),
      };
    } catch (_) {
      return {'success': false, 'error': 'Network error while fetching initial credentials.'};
    }
  }

  /// Changes the currently signed-in employee's password (clears initial password on first login).
  static Future<Map<String, dynamic>> changePassword({
    required String oldPassword,
    required String newPassword,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http
          .post(
            Uri.parse('$baseUrl/api/v1/auth/change-password'),
            headers: _headers(),
            body: jsonEncode({'oldPassword': oldPassword, 'newPassword': newPassword}),
          )
          .timeout(const Duration(seconds: 8)));
      if (response.statusCode == 200) {
        return {'success': true};
      }
      return {'success': false, 'error': _extractError(response, 'Password update failed')};
    } catch (_) {
      return {'success': false, 'error': 'Network error while updating password.'};
    }
  }

  // --- Business Units, Onboarding Options & Audit Endpoints ---

  static Future<List<Map<String, dynamic>>?> fetchBusinessUnits() async {
    try {
      final response = await _authenticatedRequest(() => http
          .get(Uri.parse('$baseUrl/api/v1/business-units'), headers: _headers())
          .timeout(const Duration(seconds: 6)));
      if (response.statusCode == 200) {
        return (jsonDecode(response.body) as List<dynamic>).cast<Map<String, dynamic>>();
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Registers a new subsidiary / venue in PostgreSQL with category, enabled modules,
  /// default departments, primary location, optional starter bar setup, and optional venue manager.
  static Future<Map<String, dynamic>> createBusinessUnit({
    required String code,
    required String name,
    required String businessType,
    required String officeLocation,
    String? taxIdentificationNumber,
    String? vrnNumber,
    String currency = 'TZS',
    String category = 'Corporate',
    List<String>? enabledModules,
    List<String>? departments,
    bool autoCreateStarterBarSetup = true,
    String? managerFullName,
    String? managerEmail,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http
          .post(
            Uri.parse('$baseUrl/api/v1/business-units'),
            headers: _headers(),
            body: jsonEncode({
              'code': code.trim().toUpperCase(),
              'name': name.trim(),
              'businessType': businessType.trim(),
              'officeLocation': officeLocation.trim(),
              if (taxIdentificationNumber != null && taxIdentificationNumber.trim().isNotEmpty)
                'taxIdentificationNumber': taxIdentificationNumber.trim(),
              if (vrnNumber != null && vrnNumber.trim().isNotEmpty)
                'vrnNumber': vrnNumber.trim(),
              'currency': currency.trim().toUpperCase(),
              'category': category,
              if (enabledModules != null) 'enabledModules': enabledModules,
              if (departments != null && departments.isNotEmpty) 'departments': departments,
              'autoCreateStarterBarSetup': autoCreateStarterBarSetup,
              if (managerFullName != null && managerFullName.trim().isNotEmpty)
                'managerFullName': managerFullName.trim(),
              if (managerEmail != null && managerEmail.trim().isNotEmpty)
                'managerEmail': managerEmail.trim().toLowerCase(),
            }),
          )
          .timeout(const Duration(seconds: 12)));

      if (response.statusCode == 200 || response.statusCode == 201) {
        return {'success': true, 'data': jsonDecode(response.body) as Map<String, dynamic>};
      }
      return {'success': false, 'error': _extractError(response, 'Failed to register company')};
    } catch (e) {
      return {'success': false, 'error': 'Network error: $e'};
    }
  }

  /// Pairs a POS desktop/tablet to a specific Bar/Venue using a one-time 6-digit code.
  static Future<Map<String, dynamic>> pairPosTerminal(String pairingCode) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/v1/bar/terminals/pair'),
        headers: _headers(requiresAuth: false),
        body: jsonEncode({'pairingCode': pairingCode.trim()}),
      ).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body) as Map<String, dynamic>};
      }
      return {'success': false, 'error': _extractError(response, 'Invalid pairing code')};
    } catch (e) {
      return {'success': false, 'error': 'Network error: $e'};
    }
  }

  /// Registers a POS terminal directly on manager first-login provisioning.
  static Future<Map<String, dynamic>> registerPosTerminal({
    required String businessUnitId,
    String? name,
    String? barStationId,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/bar/terminals/register'),
            headers: _headers(),
            body: jsonEncode({
              'businessUnitId': businessUnitId,
              if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
              if (barStationId != null && barStationId.trim().isNotEmpty) 'barStationId': barStationId.trim(),
            }),
          ).timeout(const Duration(seconds: 10)));
      if (response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body) as Map<String, dynamic>};
      }
      return {'success': false, 'error': _extractError(response, 'Terminal registration failed')};
    } catch (e) {
      return {'success': false, 'error': 'Network error: $e'};
    }
  }

  /// Fetches company-scoped Departments, Admin-assignable Roles, and read-only auto Employee Code previews.
  static Future<Map<String, dynamic>?> fetchOnboardingOptions(String businessUnitId) async {
    try {
      final response = await _authenticatedRequest(() => http
          .get(Uri.parse('$baseUrl/api/v1/business-units/$businessUnitId/onboarding-options'), headers: _headers())
          .timeout(const Duration(seconds: 6)));
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<List<Map<String, dynamic>>?> fetchAuditLogs({int limit = 100}) async {
    try {
      final response = await _authenticatedRequest(() => http
          .get(Uri.parse('$baseUrl/api/v1/audit?limit=$limit'), headers: _headers())
          .timeout(const Duration(seconds: 6)));
      if (response.statusCode == 200) {
        return (jsonDecode(response.body) as List<dynamic>).cast<Map<String, dynamic>>();
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // --- Asset Management Endpoints ---

  static Future<List<Map<String, dynamic>>?> fetchAssets({
    String? businessUnitId,
    String? category,
    String? search,
  }) async {
    try {
      var uri = Uri.parse('$baseUrl/api/v1/assets');
      final params = <String, String>{};
      if (businessUnitId != null) params['businessUnitId'] = businessUnitId;
      if (category != null) params['category'] = category;
      if (search != null) params['search'] = search;
      if (params.isNotEmpty) {
        uri = uri.replace(queryParameters: params);
      }

      final response = await _authenticatedRequest(() => http
          .get(uri, headers: _headers())
          .timeout(const Duration(seconds: 15)));

      if (response.statusCode == 200) {
        final List<dynamic> list = jsonDecode(response.body);
        return list.cast<Map<String, dynamic>>();
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>?> quickRegisterAsset({
    required String businessUnitId,
    required String name,
    String? serialNumber,
    required String category,
    required double valueTzs,
    required String officeLocation,
    required String trackingType,
    int assetClass = 1,
    double salvageValueTzs = 0.0,
    int usefulLifeMonths = 36,
    int depreciationMethod = 1,
    Map<String, dynamic> classAttributes = const {},
    int totalQuantity = 1,
    String? storageLocationNote,
    String? customShortTag,
    String? conditionNotes,
  }) async {
    lastAssetError = null;
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/assets/quick-register'),
            headers: _headers(),
            body: jsonEncode({
              'businessUnitId': businessUnitId,
              'name': name,
              'serialNumber': serialNumber,
              'category': category,
              'valueTzs': valueTzs,
              'officeLocation': officeLocation,
              'trackingType': trackingType == 'bulkQuantity' ? 1 : 0,
              'assetClass': assetClass < 1 ? 1 : assetClass,
              'salvageValueTzs': salvageValueTzs,
              'usefulLifeMonths': usefulLifeMonths,
              'depreciationMethod': depreciationMethod,
              'classAttributesJson': classAttributes.isEmpty ? null : jsonEncode(classAttributes),
              'totalQuantity': totalQuantity,
              'storageLocationNote': storageLocationNote,
              'customShortTag': customShortTag,
              'conditionNotes': conditionNotes,
            }),
          ).timeout(const Duration(seconds: 6)));

      if (response.statusCode == 200 || response.statusCode == 201) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      if (response.body.isNotEmpty) {
        try {
          final err = jsonDecode(response.body);
          if (err is Map && err['message'] != null) {
            lastAssetError = err['message'].toString();
          }
        } catch (_) {}
      }
      lastAssetError ??= 'Registration failed (HTTP ${response.statusCode}).';
      return null;
    } catch (_) {
      lastAssetError = null; // Network/timeout — allow offline sync fallback
      return null;
    }
  }

  static Future<Map<String, dynamic>?> updateAsset({
    required String assetId,
    required String name,
    String? serialNumber,
    required String category,
    required double valueTzs,
    String? storageLocationNote,
    String? trackingType,
    int? assetClass,
    Map<String, dynamic>? classAttributes,
    int? totalQuantity,
    double? salvageValueTzs,
    int? usefulLifeMonths,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.put(
            Uri.parse('$baseUrl/api/v1/assets/$assetId'),
            headers: _headers(),
            body: jsonEncode({
              'name': name,
              'serialNumber': serialNumber,
              'category': category,
              'valueTzs': valueTzs,
              'storageLocationNote': storageLocationNote,
              'trackingType': trackingType == 'bulkQuantity' ? 1 : 0,
              'assetClass': assetClass,
              'classAttributesJson': classAttributes != null ? jsonEncode(classAttributes) : null,
              'totalQuantity': totalQuantity,
              'salvageValueTzs': salvageValueTzs,
              'usefulLifeMonths': usefulLifeMonths,
            }),
          ).timeout(const Duration(seconds: 6)));

      if (response.statusCode == 200 || response.statusCode == 204) {
        return response.body.isNotEmpty ? jsonDecode(response.body) : {'status': 'success'};
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<bool> retireAsset({
    required String assetId,
    String? reason,
  }) async {
    try {
      final queryParam = reason != null ? '?reason=${Uri.encodeComponent(reason)}' : '';
      final response = await _authenticatedRequest(() => http.delete(
            Uri.parse('$baseUrl/api/v1/assets/$assetId$queryParam'),
            headers: _headers(),
          ).timeout(const Duration(seconds: 6)));

      return response.statusCode == 200 || response.statusCode == 204;
    } catch (_) {
      return false;
    }
  }

  static Future<Map<String, dynamic>?> logAssetMaintenance({
    required String assetId,
    required String taskDescription,
    required String technicianName,
    required double costTzs,
    DateTime? nextServiceDueDate,
    String? invoiceRef,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/assets/$assetId/maintenance'),
            headers: _headers(),
            body: jsonEncode({
              'taskDescription': taskDescription,
              'technicianName': technicianName,
              'costTzs': costTzs,
              'nextServiceDueDate': nextServiceDueDate?.toIso8601String(),
              'invoiceRef': invoiceRef,
            }),
          ).timeout(const Duration(seconds: 6)));

      if (response.statusCode == 200 || response.statusCode == 201) {
        return jsonDecode(response.body);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>?> dispatchAsset({
    required String assetTagOrCode,
    required String custodianUserId,
    required int purpose,
    String? projectName,
    int quantity = 1,
    String? dispatchNotes,
    DateTime? expectedReturnAtUtc,
    String? durationLabel,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/assets/dispatch'),
            headers: _headers(),
            body: jsonEncode({
              'assetTagOrCode': assetTagOrCode,
              'custodianUserId': custodianUserId,
              'purpose': purpose,
              'projectName': projectName,
              'quantity': quantity,
              'dispatchNotes': dispatchNotes,
              if (expectedReturnAtUtc != null)
                'expectedReturnAtUtc': expectedReturnAtUtc.toUtc().toIso8601String(),
              if (durationLabel != null) 'durationLabel': durationLabel,
            }),
          ).timeout(const Duration(seconds: 6)));

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>?> checkInAsset({
    required String assetTagOrCode,
    required String storeKeeperUserId,
    int quantityReturned = 1,
    bool isDamaged = false,
    String? damageNotes,
    double? estimatedCostTzs,
    bool billToCustodian = false,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/assets/pragmatic-checkin'),
            headers: _headers(),
            body: jsonEncode({
              'assetTagOrCode': assetTagOrCode,
              'storeKeeperUserId': storeKeeperUserId,
              'quantityReturned': quantityReturned,
              'isDamaged': isDamaged,
              'damageNotes': damageNotes,
              'estimatedCostTzs': estimatedCostTzs,
              'billToCustodian': billToCustodian,
            }),
          ).timeout(const Duration(seconds: 6)));

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>?> settleRepairInvoice({
    required String tagOrCode,
    required double actualRepairCostTzs,
    required String invoiceRef,
    String? notes,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/assets/$tagOrCode/settle-repair'),
            headers: _headers(),
            body: jsonEncode({
              'actualRepairCostTzs': actualRepairCostTzs,
              'invoiceRef': invoiceRef,
              'notes': notes,
            }),
          ).timeout(const Duration(seconds: 6)));

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>?> lookupAsset(String query) async {
    try {
      final encoded = Uri.encodeComponent(query.trim());
      final response = await _authenticatedRequest(() => http
          .get(Uri.parse('$baseUrl/api/v1/assets/lookup/$encoded'), headers: _headers())
          .timeout(const Duration(seconds: 6)));

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Submits an equipment requisition to the backend database (POST /api/v1/assets/requests).
  static Future<Map<String, dynamic>?> createAssetRequest({
    required String assetId,
    String? requesterUserId,
    required DateTime startDate,
    required DateTime endDate,
    required String businessPurpose,
  }) async {
    try {
      final targetRequesterId = (requesterUserId != null && requesterUserId.isNotEmpty)
          ? requesterUserId
          : (_currentUserId ?? '00000000-0000-0000-0000-000000000000');

      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/assets/requests'),
            headers: _headers(),
            body: jsonEncode({
              'assetId': assetId,
              'requesterUserId': targetRequesterId,
              'startDate': startDate.toIso8601String(),
              'endDate': endDate.toIso8601String(),
              'businessPurpose': businessPurpose.trim().isNotEmpty ? businessPurpose.trim() : 'Official Duty',
            }),
          ).timeout(const Duration(seconds: 8)));

      if (response.statusCode == 200 || response.statusCode == 201) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Fetches equipment booking requisitions from the backend database (GET /api/v1/assets/requests).
  static Future<List<Map<String, dynamic>>?> fetchAssetRequests({int? status}) async {
    try {
      var uri = Uri.parse('$baseUrl/api/v1/assets/requests');
      if (status != null) {
        uri = uri.replace(queryParameters: {'status': status.toString()});
      }

      final response = await _authenticatedRequest(() => http
          .get(uri, headers: _headers())
          .timeout(const Duration(seconds: 15)));

      if (response.statusCode == 200) {
        final List<dynamic> list = jsonDecode(response.body);
        return list.cast<Map<String, dynamic>>();
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Approves an equipment requisition on the backend database with 4-digit Security PIN (POST /api/v1/assets/requests/{id}/approve).
  static Future<Map<String, dynamic>> approveAssetRequest({
    required String requestId,
    required String pin,
    String? notes,
  }) async {
    // If not a valid GUID and not connected to an active session, succeed locally
    final isGuid = RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$').hasMatch(requestId);
    if (!hasActiveSession && !isGuid) {
      return {'success': true, 'isLocal': true};
    }

    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/assets/requests/$requestId/approve'),
            headers: _headers(),
            body: jsonEncode({
              'reviewerUserId': _currentUserId ?? '00000000-0000-0000-0000-000000000000',
              'pin': pin.trim(),
              'notes': notes,
            }),
          ).timeout(const Duration(seconds: 8)));

      if (response.statusCode == 200) {
        return {'success': true};
      }
      // If route matching failed (e.g. 404 because mock id was used), allow local fallback in demo
      if (response.statusCode == 404 && !isGuid) {
        return {'success': true, 'isLocal': true};
      }
      return {'success': false, 'error': _extractError(response, 'Requisition approval failed')};
    } catch (_) {
      // In offline or local demo mode, succeed locally
      if (!isGuid) {
        return {'success': true, 'isLocal': true};
      }
      return {'success': false, 'error': 'Network error while approving requisition.'};
    }
  }

  /// Rejects an equipment requisition on the backend database with 4-digit Security PIN (POST /api/v1/assets/requests/{id}/reject).
  static Future<Map<String, dynamic>> rejectAssetRequest({
    required String requestId,
    required String pin,
    required String reason,
  }) async {
    final isGuid = RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$').hasMatch(requestId);
    if (!hasActiveSession && !isGuid) {
      return {'success': true, 'isLocal': true};
    }

    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/assets/requests/$requestId/reject'),
            headers: _headers(),
            body: jsonEncode({
              'reviewerUserId': _currentUserId ?? '00000000-0000-0000-0000-000000000000',
              'pin': pin.trim(),
              'reason': reason,
            }),
          ).timeout(const Duration(seconds: 8)));

      if (response.statusCode == 200) {
        return {'success': true};
      }
      if (response.statusCode == 404 && !isGuid) {
        return {'success': true, 'isLocal': true};
      }
      return {'success': false, 'error': _extractError(response, 'Requisition rejection failed')};
    } catch (_) {
      if (!isGuid) {
        return {'success': true, 'isLocal': true};
      }
      return {'success': false, 'error': 'Network error while rejecting requisition.'};
    }
  }

  /// Marks an equipment requisition as CheckedOut on the backend database (POST /api/v1/assets/requests/{id}/checkout).
  static Future<Map<String, dynamic>> checkoutAssetRequest({
    required String requestId,
    String? waybillNumber,
    String? notes,
  }) async {
    final isGuid = RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$').hasMatch(requestId);
    if (!hasActiveSession && !isGuid) {
      return {'success': true, 'isLocal': true};
    }

    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/assets/requests/$requestId/checkout'),
            headers: _headers(),
            body: jsonEncode({
              'waybillNumber': waybillNumber,
              'notes': notes,
            }),
          ).timeout(const Duration(seconds: 8)));

      if (response.statusCode == 200) {
        return {'success': true};
      }
      if (response.statusCode == 404 && !isGuid) {
        return {'success': true, 'isLocal': true};
      }
      return {'success': false, 'error': _extractError(response, 'Requisition checkout failed')};
    } catch (_) {
      if (!isGuid) {
        return {'success': true, 'isLocal': true};
      }
      return {'success': false, 'error': 'Network error while checking out requisition.'};
    }
  }

  /// Marks an equipment requisition as Returned on the backend database (POST /api/v1/assets/requests/{id}/checkin).
  static Future<Map<String, dynamic>> checkinAssetRequest({
    required String requestId,
  }) async {
    final isGuid = RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$').hasMatch(requestId);
    if (!hasActiveSession && !isGuid) {
      return {'success': true, 'isLocal': true};
    }

    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/assets/requests/$requestId/checkin'),
            headers: _headers(),
          ).timeout(const Duration(seconds: 8)));

      if (response.statusCode == 200) {
        return {'success': true};
      }
      if (response.statusCode == 404 && !isGuid) {
        return {'success': true, 'isLocal': true};
      }
      return {'success': false, 'error': _extractError(response, 'Requisition check-in failed')};
    } catch (_) {
      if (!isGuid) {
        return {'success': true, 'isLocal': true};
      }
      return {'success': false, 'error': 'Network error while checking in requisition.'};
    }
  }

  // --- Invoices & Clients Endpoints ---

  static Future<List<Map<String, dynamic>>?> fetchInvoices({String? businessUnitId}) async {
    try {
      final query = businessUnitId != null ? '?businessUnitId=$businessUnitId' : '';
      final response = await _authenticatedRequest(() => http
          .get(Uri.parse('$baseUrl/api/v1/invoices$query'), headers: _headers())
          .timeout(const Duration(seconds: 6)));
      if (response.statusCode == 200) {
        return (jsonDecode(response.body) as List<dynamic>).cast<Map<String, dynamic>>();
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<List<Map<String, dynamic>>?> fetchClients({String? search}) async {
    try {
      final query = (search != null && search.isNotEmpty) ? '?search=${Uri.encodeComponent(search)}' : '';
      final response = await _authenticatedRequest(() => http
          .get(Uri.parse('$baseUrl/api/v1/clients$query'), headers: _headers())
          .timeout(const Duration(seconds: 6)));
      if (response.statusCode == 200) {
        return (jsonDecode(response.body) as List<dynamic>).cast<Map<String, dynamic>>();
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>?> createClient({
    required String name,
    String? tinNumber,
    String? vrnNumber,
    String? billingAddress,
    String? email,
    String? phoneNumber,
    double? maxCreditLimit,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/clients'),
            headers: _headers(),
            body: jsonEncode({
              'name': name.trim(),
              'tinNumber': tinNumber?.trim(),
              'vrnNumber': vrnNumber?.trim(),
              'billingAddress': billingAddress?.trim(),
              'email': email?.trim(),
              'phoneNumber': phoneNumber?.trim(),
              'maxCreditLimit': maxCreditLimit,
            }),
          ).timeout(const Duration(seconds: 8)));

      if (response.statusCode == 200 || response.statusCode == 201) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>?> updateClient({
    required String clientId,
    required String name,
    String? tinNumber,
    String? vrnNumber,
    String? billingAddress,
    String? email,
    String? phoneNumber,
    double? maxCreditLimit,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.put(
            Uri.parse('$baseUrl/api/v1/clients/$clientId'),
            headers: _headers(),
            body: jsonEncode({
              'name': name.trim(),
              'tinNumber': tinNumber?.trim(),
              'vrnNumber': vrnNumber?.trim(),
              'billingAddress': billingAddress?.trim(),
              'email': email?.trim(),
              'phoneNumber': phoneNumber?.trim(),
              'maxCreditLimit': maxCreditLimit,
            }),
          ).timeout(const Duration(seconds: 8)));

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Creates a live Invoice on the backend database (POST /api/v1/invoices).
  static Future<Map<String, dynamic>?> createInvoice({
    required String businessUnitId,
    String? clientProfileId,
    String? walkInClientName,
    String? walkInClientTin,
    String? walkInClientAddress,
    String currencyCode = 'TZS',
    double exchangeRate = 1.0,
    String? clientPoNumber,
    int documentType = 0,
    required List<Map<String, dynamic>> items,
    String? notes,
    DateTime? dueDate,
    bool saveAsDraft = false,
    String? parentInvoiceId,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/invoices'),
            headers: _headers(),
            body: jsonEncode({
              'businessUnitId': businessUnitId,
              'actorUserId': _currentUserId ?? '00000000-0000-0000-0000-000000000000',
              'clientProfileId': clientProfileId,
              'walkInClientName': walkInClientName,
              'walkInClientTin': walkInClientTin,
              'walkInClientAddress': walkInClientAddress,
              'currencyCode': currencyCode,
              'exchangeRate': exchangeRate,
              'clientPoNumber': clientPoNumber,
              'documentType': documentType,
              'items': items,
              'notes': notes,
              if (dueDate != null) 'dueDate': dueDate.toUtc().toIso8601String(),
              'saveAsDraft': saveAsDraft,
              if (parentInvoiceId != null) 'parentInvoiceId': parentInvoiceId,
            }),
          ).timeout(const Duration(seconds: 8)));

      if (response.statusCode == 200 || response.statusCode == 201) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>?> updateInvoice({
    required String invoiceId,
    String? notes,
    String? clientPoNumber,
    DateTime? dueDate,
    List<Map<String, dynamic>>? items,
    bool publishDraft = false,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.put(
            Uri.parse('$baseUrl/api/v1/invoices/$invoiceId'),
            headers: _headers(),
            body: jsonEncode({
              'notes': notes,
              'clientPoNumber': clientPoNumber,
              'dueDate': dueDate?.toUtc().toIso8601String(),
              'items': items,
              'publishDraft': publishDraft,
            }),
          ).timeout(const Duration(seconds: 8)));

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<bool> voidInvoice({
    required String invoiceId,
    String? reason,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/invoices/$invoiceId/void'),
            headers: _headers(),
            body: jsonEncode({
              'reason': reason,
            }),
          ).timeout(const Duration(seconds: 8)));

      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// Records a live payment against an invoice on the backend database (POST /api/v1/invoices/{id}/payments).
  static Future<Map<String, dynamic>> registerInvoicePayment({
    required String invoiceId,
    required double amountTzs,
    required String paymentMethod,
    String? referenceNote,
    String? pin,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/invoices/$invoiceId/payments'),
            headers: _headers(),
            body: jsonEncode({
              'amountTzs': amountTzs,
              'paymentMethod': paymentMethod,
              'referenceNote': referenceNote,
              if (pin != null) 'pin': pin.trim(),
            }),
          ).timeout(const Duration(seconds: 8)));

      if (response.statusCode == 200) {
        return {'success': true};
      }
      return {'success': false, 'error': _extractError(response, 'Payment registration failed')};
    } catch (_) {
      return {'success': false, 'error': 'Network error while registering payment.'};
    }
  }

  /// Converts a pro-forma invoice to a commercial tax invoice (POST /api/v1/invoices/{id}/convert).
  static Future<Map<String, dynamic>> convertProFormaToTaxInvoice({
    required String invoiceId,
    String? pin,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/invoices/$invoiceId/convert'),
            headers: _headers(),
            body: jsonEncode({
              if (pin != null) 'pin': pin.trim(),
            }),
          ).timeout(const Duration(seconds: 8)));

      if (response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {'success': false, 'error': _extractError(response, 'Invoice conversion failed')};
    } catch (_) {
      return {'success': false, 'error': 'Network error while converting invoice.'};
    }
  }

  // --- Bar Inventory & Drink Recipes Endpoints ---

  static Future<Map<String, dynamic>> setBarProductPosVisibility(
    String productId, {
    required bool isActive,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.patch(
            Uri.parse('$baseUrl/api/v1/bar/products/$productId/pos-visibility'),
            headers: _headers(),
            body: jsonEncode({'isActive': isActive}),
          ).timeout(const Duration(seconds: 12)));
      if (response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {'success': false, 'error': _extractError(response, 'Failed to update product POS visibility')};
    } catch (e) {
      return {'success': false, 'error': 'Network error: $e'};
    }
  }

  static Future<List<Map<String, dynamic>>> fetchHiddenBarProducts({String? businessUnitId}) async {
    try {
      final query = (businessUnitId != null && businessUnitId.isNotEmpty) ? '?businessUnitId=$businessUnitId' : '';
      final response = await _authenticatedRequest(() => http
          .get(Uri.parse('$baseUrl/api/v1/bar/products/hidden$query'), headers: _headers())
          .timeout(const Duration(seconds: 10)));
      if (response.statusCode == 200) {
        return (jsonDecode(response.body) as List<dynamic>).cast<Map<String, dynamic>>();
      }
      return const [];
    } catch (_) {
      return const [];
    }
  }

  /// Atomically claims a short-lived (90s) lease on a table so two waiters cannot open the same table simultaneously.
  static Future<Map<String, dynamic>> claimBarTable(String tableId) async {
    final till = BarOfflineTill.instance;
    if (till.floorCode != null && !await till.ownsTable(tableId)) {
      return {'success': false, 'error': 'Meza hii imepangiwa POS nyingine. / This table belongs to another POS.'};
    }
    if (BarOfflineTill.instance.localMode || !hasActiveSession) {
      return {'success': await BarOfflineTill.instance.ownsTable(tableId),
        'error': 'Meza hii haijapangiwa POS hii. / Table unavailable on this POS.'};
    }
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/bar/tables/$tableId/claim'),
            headers: _headers(),
          ).timeout(const Duration(seconds: 8)));
      if (response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {
        'success': false,
        'conflict': response.statusCode == 409,
        'error': _extractError(response, 'Table is currently being served by another waiter.'),
      };
    } catch (e) {
      return {'success': false, 'networkError': true, 'error': 'Network error: $e'};
    }
  }

  /// Releases the current waiter's claim lease on a table when backing out without placing an order.
  static Future<void> releaseBarTableClaim(String tableId) async {
    if (BarOfflineTill.instance.localMode) return;
    try {
      await _authenticatedRequest(() => http.delete(
            Uri.parse('$baseUrl/api/v1/bar/tables/$tableId/claim'),
            headers: _headers(),
          ).timeout(const Duration(seconds: 6)));
    } catch (_) {}
  }

  /// Sets the default bar counter for a VenueZone (Zone -> Counter routing, e.g. VIP Zone -> VIP Bar).
  static Future<Map<String, dynamic>> setBarZoneDefaultStation(
    String zoneId,
    String? defaultBarStationId,
  ) async {
    try {
      final response = await _authenticatedRequest(() => http.patch(
            Uri.parse('$baseUrl/api/v1/bar/zones/$zoneId/default-station'),
            headers: _headers(),
            body: jsonEncode({'defaultBarStationId': defaultBarStationId}),
          ).timeout(const Duration(seconds: 10)));
      if (response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {'success': false, 'error': _extractError(response, 'Failed to update zone counter')};
    } catch (e) {
      return {'success': false, 'error': 'Network error: $e'};
    }
  }

  static Future<List<Map<String, dynamic>>?> fetchBarProducts({String? businessUnitId}) async {
    try {
      final query = businessUnitId != null ? '?businessUnitId=$businessUnitId' : '';
      final response = await _authenticatedRequest(() => http
          .get(Uri.parse('$baseUrl/api/v1/bar/products$query'), headers: _headers())
          .timeout(const Duration(seconds: 6)));
      if (response.statusCode == 200) {
        return (jsonDecode(response.body) as List<dynamic>).cast<Map<String, dynamic>>();
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<List<Map<String, dynamic>>?> fetchDrinkRecipes({String? businessUnitId}) async {
    try {
      final query = businessUnitId != null ? '?businessUnitId=$businessUnitId' : '';
      final response = await _authenticatedRequest(() => http
          .get(Uri.parse('$baseUrl/api/v1/bar/recipes$query'), headers: _headers())
          .timeout(const Duration(seconds: 6)));
      if (response.statusCode == 200) {
        return (jsonDecode(response.body) as List<dynamic>).cast<Map<String, dynamic>>();
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>> dispenseRecipe({
    required String drinkRecipeId,
    int quantity = 1,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/bar/dispense'),
            headers: _headers(),
            body: jsonEncode({'drinkRecipeId': drinkRecipeId, 'quantity': quantity}),
          ).timeout(const Duration(seconds: 6)));
      if (response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {'success': false, 'error': _extractError(response, 'Failed to dispense recipe')};
    } catch (_) {
      return {'success': false, 'error': 'Network error while dispensing drink order.'};
    }
  }

  /// Transfers units from Main Store to Front Bar on the database (POST /api/v1/bar/products/{id}/transfer).
  static Future<bool> transferBarStock({
    required String barProductId,
    required int units,
    String? pin,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/bar/products/$barProductId/transfer'),
            headers: _headers(),
            body: jsonEncode({'units': units, if (pin != null) 'pin': pin.trim()}),
          ).timeout(const Duration(seconds: 6)));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// Receives GRN stock into Main Store with 4-digit Security PIN (POST /api/v1/bar/products/{id}/receive).
  static Future<Map<String, dynamic>> receiveBarStock({
    required String barProductId,
    required int units,
    String? grnReference,
    String? pin,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/bar/products/$barProductId/receive'),
            headers: _headers(),
            body: jsonEncode({
              'units': units,
              'grnReference': grnReference,
              if (pin != null) 'pin': pin.trim(),
            }),
          ).timeout(const Duration(seconds: 6)));
      if (response.statusCode == 200) {
        return {'success': true};
      }
      return {'success': false, 'error': _extractError(response, 'GRN stock receive failed')};
    } catch (_) {
      return {'success': false, 'error': 'Network error while receiving stock.'};
    }
  }

  /// Submits a blind shift audit count to compute variance on the database (POST /api/v1/bar/blind-audit).
  static Future<Map<String, dynamic>?> submitBlindBarAudit({
    required String barProductId,
    required int physicalCountUnits,
    String? pin,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/bar/blind-audit'),
            headers: _headers(),
            body: jsonEncode({
              'barProductId': barProductId,
              'physicalCountUnits': physicalCountUnits,
              if (pin != null) 'pin': pin.trim(),
            }),
          ).timeout(const Duration(seconds: 6)));
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // --- Multi-Counter Bar Hospitality OS Endpoints ---

  static Future<String?> importBottles(String unit, String station, List<Map<String,dynamic>> items, String pin) async {
    try {
      final res=await _authenticatedRequest(()=>http.post(Uri.parse('$baseUrl/api/v1/bar/products/bulk'),
        headers:_headers(),body:jsonEncode({'businessUnitId':unit,'stationId':station,'items':items,'pin':pin}))
        .timeout(const Duration(seconds:60)));
      return res.statusCode==200 ? null : _extractError(res,'Check PIN and permissions');
    } catch (_) {
      return 'Hakiki orodha kabla ya kurudia. Refresh the list before retrying.';
    }
  }

  static Future<Map<String, dynamic>> createBarProduct({
    required String businessUnitId,
    required String code,
    required String name,
    required String category,
    required String unitType,
    required int volumeMl,
    required double priceTzs,
    double costPriceTzs = 0,
    double totSellingPriceTzs = 0,
    int initialMainStoreUnits = 0,
    int initialFrontBarUnits = 0,
    int minReorderPoint = 12,
    String? defaultStationId,
    String trackingMode = 'CrateAndUnit',
    int unitsPerCrate = 24,
    int totsPerBottle = 25,
    bool allowWholeBottleSale = true,
    bool allowTotSale = false,
    bool requiresEmptyBottleReturn = true,
    String? imageUrl,
    String? allergenTags,
    bool isPopularQuickPick = false,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/bar/products'),
            headers: _headers(),
            body: jsonEncode({
              'businessUnitId': businessUnitId,
              'code': code.trim(),
              'name': name.trim(),
              'category': category.trim(),
              'unitType': unitType.trim(),
              'volumeMl': volumeMl,
              'priceTzs': priceTzs,
              'costPriceTzs': costPriceTzs,
              'totSellingPriceTzs': totSellingPriceTzs,
              'initialMainStoreUnits': initialMainStoreUnits,
              'initialFrontBarUnits': initialFrontBarUnits,
              'minReorderPoint': minReorderPoint,
              if (defaultStationId != null && defaultStationId.isNotEmpty) 'defaultStationId': defaultStationId,
              'trackingMode': trackingMode,
              'unitsPerCrate': unitsPerCrate,
              'totsPerBottle': totsPerBottle,
              'allowWholeBottleSale': allowWholeBottleSale,
              'allowTotSale': allowTotSale,
              'requiresEmptyBottleReturn': requiresEmptyBottleReturn,
              if (imageUrl != null && imageUrl.trim().isNotEmpty) 'imageUrl': imageUrl.trim(),
              if (allergenTags != null && allergenTags.trim().isNotEmpty) 'allergenTags': allergenTags.trim(),
              'isPopularQuickPick': isPopularQuickPick,
            }),
          ).timeout(const Duration(seconds: 8)));
      if (response.statusCode == 201 || response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {'success': false, 'error': _extractError(response, 'Failed to create bar item')};
    } catch (_) {
      return {'success': false, 'error': 'Network error creating bar item.'};
    }
  }

  static Future<Map<String, dynamic>> createBarStation({
    required String businessUnitId,
    required String code,
    required String name,
    String stationType = 'LocalBeerAndSoda',
    String defaultPaymentMode = 'OpenTab',
    bool isIndependentSettlement = false,
    String? operatorOrVendorName,
    bool tracksStock = true,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/bar/stations'),
            headers: _headers(),
            body: jsonEncode({
              'businessUnitId': businessUnitId,
              'code': code.trim(),
              'name': name.trim(),
              'stationType': stationType,
              'defaultPaymentMode': defaultPaymentMode,
              'isIndependentSettlement': isIndependentSettlement,
              if (operatorOrVendorName != null && operatorOrVendorName.trim().isNotEmpty)
                'operatorOrVendorName': operatorOrVendorName.trim(),
              'tracksStock': tracksStock,
            }),
          ).timeout(const Duration(seconds: 8)));
      if (response.statusCode == 201 || response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {'success': false, 'error': _extractError(response, 'Failed to create counter station')};
    } catch (_) {
      return {'success': false, 'error': 'Network error creating counter station.'};
    }
  }

  static Future<Map<String, dynamic>> createBarZone({
    required String businessUnitId,
    required String code,
    required String name,
    String paymentMode = 'OpenTab',
    double? maxTabLimitTzs,
    int tableCount = 4,
    String? tablePrefix,
    String zoneMode = 'TableTracked',
    bool allowGuestSelfOrder = false,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/bar/zones'),
            headers: _headers(),
            body: jsonEncode({
              'businessUnitId': businessUnitId,
              'code': code.trim(),
              'name': name.trim(),
              'paymentMode': paymentMode,
              if (maxTabLimitTzs != null) 'maxTabLimitTzs': maxTabLimitTzs,
              'tableCount': tableCount,
              if (tablePrefix != null && tablePrefix.trim().isNotEmpty) 'tablePrefix': tablePrefix.trim(),
              'zoneMode': zoneMode,
              'allowGuestSelfOrder': allowGuestSelfOrder,
            }),
          ).timeout(const Duration(seconds: 8)));
      if (response.statusCode == 201 || response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {'success': false, 'error': _extractError(response, 'Failed to create venue zone')};
    } catch (_) {
      return {'success': false, 'error': 'Network error creating venue zone.'};
    }
  }

  /// Turns QR guest self-ordering ON/OFF for an entire venue zone.
  static Future<Map<String, dynamic>> updateBarZoneGuestOrdering({
    required String zoneId,
    required bool allowGuestSelfOrder,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http
          .patch(
            Uri.parse('$baseUrl/api/v1/bar/zones/$zoneId'),
            headers: _headers(),
            body: jsonEncode({'allowGuestSelfOrder': allowGuestSelfOrder}),
          )
          .timeout(const Duration(seconds: 8)));
      if (response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {'success': false, 'error': _extractError(response, 'Failed to update QR ordering')};
    } catch (_) {
      return {'success': false, 'error': 'Network error updating QR ordering.'};
    }
  }

  static Future<Map<String, dynamic>> addSingleBarTable({
    int? number,
    required String venueZoneId,
    String? label,
    int capacity = 4,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse(number == null ? '$baseUrl/api/v1/bar/tables' : '$baseUrl/api/v1/bar/zones/$venueZoneId/number/$number'),
            headers: _headers(),
            body: jsonEncode({
              'venueZoneId': venueZoneId,
              if (label != null && label.trim().isNotEmpty) 'label': label.trim(),
              'capacity': capacity,
            }),
          ).timeout(const Duration(seconds: 8)));
      if (response.statusCode == 201 || response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {'success': false, 'error': _extractError(response, 'Failed to add table')};
    } catch (_) {
      return {'success': false, 'error': 'Network error adding table.'};
    }
  }

  static Future<Map<String, dynamic>> addBarTables({
    required String venueZoneId, required int count, String? prefix, int capacity = 4,
  }) async {
    if (count < 1) return {'success': false, 'error': 'Enter a positive table count.'};
    var completed = 0;
    while (completed < count) {
      final result = await _addBarTablesBatch(venueZoneId: venueZoneId,
        count: (count - completed).clamp(1, 250), prefix: prefix, capacity: capacity);
      if (result['success'] != true) {
        return {'success': false, 'completed': completed,
          'error': 'Added $completed confirmed tables. Refresh before retrying the remaining batch. ${result['error'] ?? ''}'};
      }
      completed += (result['data'] as List).length;
      if ((result['data'] as List).isEmpty) break;
    }
    return {'success': completed == count, 'completed': completed};
  }

  static Future<Map<String, dynamic>> _addBarTablesBatch({
    required String venueZoneId,
    required int count,
    String? prefix,
    int capacity = 4,
  }) async {
    try {
      final cleanPrefix = prefix?.trim() ?? '';
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/bar/tables/batch'),
            headers: _headers(),
            body: jsonEncode({
              'venueZoneId': venueZoneId,
              'count': count,
              if (cleanPrefix.isNotEmpty) 'prefix': cleanPrefix,
              'capacity': capacity,
            }),
            ).timeout(const Duration(seconds: 60)));
      if (response.statusCode == 201 || response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {
        'success': false,
        'error': _extractError(response, 'Failed to add tables to this zone')
      };
    } catch (_) {
      return {'success': false, 'error': 'Network error adding tables.'};
    }
  }

  static Future<Map<String, dynamic>> reduceBarTables({
    required String venueZoneId,
    int? removeCount,
    List<String>? tableIds,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/bar/tables/reduce'),
            headers: _headers(),
            body: jsonEncode({
              'venueZoneId': venueZoneId,
              if (removeCount != null) 'removeCount': removeCount,
              if (tableIds != null && tableIds.isNotEmpty) 'tableIds': tableIds,
            }),
          ).timeout(const Duration(seconds: 12)));
      if (response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {
        'success': false,
        'error': _extractError(response, 'Failed to reduce tables in this zone')
      };
    } catch (_) {
      return {'success': false, 'error': 'Network error reducing tables.'};
    }
  }

  static Future<Map<String, dynamic>> updateBarTable({
    required String tableId,
    String? label,
    int? capacity,
    bool? isActive,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.patch(
            Uri.parse('$baseUrl/api/v1/bar/tables/$tableId'),
            headers: _headers(),
            body: jsonEncode({
              if (label != null) 'label': label.trim(),
              if (capacity != null) 'capacity': capacity,
              if (isActive != null) 'isActive': isActive,
            }),
          ).timeout(const Duration(seconds: 8)));
      if (response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {'success': false, 'error': _extractError(response, 'Failed to update table')};
    } catch (_) {
      return {'success': false, 'error': 'Network error updating table.'};
    }
  }

  static Future<Map<String, dynamic>> clearBarTableStatus({
    required String tableId,
    String action = 'MarkClean',
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/bar/tables/$tableId/clear-status'),
            headers: _headers(),
            body: jsonEncode({'action': action}),
          ).timeout(const Duration(seconds: 8)));
      if (response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {'success': false, 'error': _extractError(response, 'Failed to update floor status')};
    } catch (_) {
      return {'success': false, 'error': 'Network error updating table status.'};
    }
  }

  static Future<Map<String, dynamic>> moveBarOrderTable({
    required String orderId,
    String? targetVenueTableId,
    String? targetTabLabel,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/bar/orders/$orderId/move-table'),
            headers: _headers(),
            body: jsonEncode({
              if (targetVenueTableId != null) 'targetVenueTableId': targetVenueTableId,
              if (targetTabLabel != null) 'targetTabLabel': targetTabLabel.trim(),
            }),
          ).timeout(const Duration(seconds: 8)));
      if (response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {'success': false, 'error': _extractError(response, 'Failed to move tab')};
    } catch (_) {
      return {'success': false, 'error': 'Network error moving tab.'};
    }
  }

  static Future<Map<String, dynamic>?> fetchBarWorkspace({String? businessUnitId}) async {
    final key = _workspaceKey(businessUnitId);
    final existing = _workspaceRequests[key];
    if (existing != null) return existing;
    final request = _fetchBarWorkspace(businessUnitId, key);
    _workspaceRequests[key] = request;
    try { return await request; } finally {
      if (identical(_workspaceRequests[key], request)) _workspaceRequests.remove(key);
    }
  }

  static Future<Map<String, dynamic>?> _fetchBarWorkspace(String? businessUnitId, String key) async {
    try {
      final query = businessUnitId != null ? '?businessUnitId=$businessUnitId' : '';
      final response = await _authenticatedRequest(() => _client
          .get(Uri.parse('$baseUrl/api/v1/bar/workspace$query'), headers: _headers()));
      if (response.statusCode == 200) {
        _workspaceFailures.remove(key);
        final body = response.body;
        final data = body.length > 128 * 1024
            ? await compute(_decodeWorkspace, body) : _decodeWorkspace(body);
        final user = _currentUserId;
        if (user != null && key == _workspaceKey(businessUnitId)) {
          _workspaceCache[key] = data;
        }
        return data;
      }
      _workspaceFailures[key] = response.statusCode == 401 ? 'session' :
          response.statusCode == 403 ? 'permission' : 'server';
      return null;
    } on TimeoutException {
      _workspaceFailures[key] = await apiReachable() ? 'timeout' : 'unreachable';
      return null;
    } on FormatException {
      _workspaceFailures[key] = 'server';
      return null;
    } catch (_) {
      _workspaceFailures[key] = await apiReachable() ? 'server' : 'unreachable';
      return null;
    }
  }

  static Future<Map<String, dynamic>> submitBarGrnBatch(List<Map<String, dynamic>> lines) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
        Uri.parse('$baseUrl/api/v1/bar/grn/batch'), headers: _headers(), body: jsonEncode(lines),
      ).timeout(const Duration(seconds: 60)));
      return response.statusCode == 200 ? {'success': true} :
        {'error': _extractError(response, 'Stock receipt failed')};
    } catch (_) {
      return {'error': 'Check stock history before retrying.'};
    }
  }

  static Future<Map<String, dynamic>> submitBarGrn({
    required String barProductId,
    required String supplierName,
    String? supplierInvoiceRef,
    required int cratesReceived,
    required int looseUnitsReceived,
    double unitCostTzs = 0,
    String? notes,
    String? invoiceAttachmentName,
    String? invoiceAttachmentDataUrl,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/bar/grn'),
            headers: _headers(),
            body: jsonEncode({
              'barProductId': barProductId,
              'supplierName': supplierName,
              'supplierInvoiceRef': supplierInvoiceRef,
              'cratesReceived': cratesReceived,
              'looseUnitsReceived': looseUnitsReceived,
              'unitCostTzs': unitCostTzs,
              'notes': notes,
              if (invoiceAttachmentName != null) 'invoiceAttachmentName': invoiceAttachmentName,
              if (invoiceAttachmentDataUrl != null) 'invoiceAttachmentDataUrl': invoiceAttachmentDataUrl,
            }),
          ).timeout(const Duration(seconds: 8)));
      if (response.statusCode == 201 || response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {'success': false, 'error': _extractError(response, 'Failed to submit GRN')};
    } catch (_) {
      return {'success': false, 'error': 'Network error submitting GRN.'};
    }
  }

  static Future<Map<String, dynamic>> reviewBarGrn({
    required String grnId,
    required bool approve,
    String? pin,
    double? unitCostTzs,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/bar/grn/$grnId/review'),
            headers: _headers(),
            body: jsonEncode({'approve': approve, if (pin != null) 'pin': pin.trim(),
              if (unitCostTzs != null) 'unitCostTzs': unitCostTzs}),
          ).timeout(const Duration(seconds: 8)));
      if (response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {'success': false, 'error': _extractError(response, 'Failed to review GRN')};
    } catch (_) {
      return {'success': false, 'error': 'Network error reviewing GRN.'};
    }
  }

  static Future<Map<String,dynamic>> stockSheet(String unit, {String action='', Map<String,dynamic>? body, Map<String,String>? queryParams}) async {
    try {
      final url = Uri.parse('$baseUrl/api/v1/bar/stock-sheet$action');
      final response = await _authenticatedRequest(() => (body == null
        ? http.get(url.replace(queryParameters:{'businessUnitId':unit, ...?queryParams}), headers:_headers())
        : http.post(url, headers:_headers(), body:jsonEncode({...body,'businessUnitId':unit})))
        .timeout(const Duration(seconds:30)));
      if(response.statusCode == 200) return jsonDecode(response.body);
      return {'error':_extractError(response,'Could not update stock. Refresh and try again.')};
    } catch (_) {
      return {'error':'Connection interrupted. Refresh and check stock before retrying.'};
    }
  }

  static Future<Map<String,dynamic>> barCatalog(String unit,{String action='',Map<String,dynamic>? body}) async {
    if(usingLocalBarWorkspace)return {'error':'Connect to the server to manage products and stock.'};
    try {
      final url=Uri.parse('$baseUrl/api/v1/bar/catalog/$unit$action');
      final r=await _authenticatedRequest(()=>(body==null?http.get(url,headers:_headers()):http.post(url,headers:_headers(),body:jsonEncode(body))).timeout(const Duration(seconds:30)));
      if(r.statusCode==200)return jsonDecode(r.body);
      return {'error':_extractError(r, body == null ? 'Could not load catalog.' : 'Could not save catalog.')};
    }catch(_){return {'error':'Connection interrupted. Refresh and check before retrying.'};}
  }

  static Future<Map<String, dynamic>> issueBarStockBatch(Map<String, dynamic> input) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
        Uri.parse('$baseUrl/api/v1/bar/stock-issue/batch'), headers: _headers(),
        body: jsonEncode(input)).timeout(const Duration(seconds: 45)));
      if (response.statusCode == 200) return jsonDecode(response.body);
      return {'success': false, 'error': _extractError(response, 'Stock transfer failed')};
    } catch (_) {
      return {'success': false, 'error': 'Check connection and retry the same transfer.'};
    }
  }

  static Future<Map<String, dynamic>> createBarRestockRequest({
    required String barStationId,
    required String barProductId,
    required int requestedUnits,
    String? notes,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/bar/restock-requests'),
            headers: _headers(),
            body: jsonEncode({
              'barStationId': barStationId,
              'barProductId': barProductId,
              'requestedUnits': requestedUnits,
              'notes': notes,
            }),
          ).timeout(const Duration(seconds: 8)));
      if (response.statusCode == 201 || response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {'success': false, 'error': _extractError(response, 'Failed to create restock request')};
    } catch (_) {
      return {'success': false, 'error': 'Network error creating restock request.'};
    }
  }

  static Future<Map<String, dynamic>> fulfillBarRestock({
    required String transferId,
    required int issuedUnits,
    int emptyBottlesReturned = 0,
    String? pin,
    String? receiverPin,
    String? allocationDeviceId,
    int allocationUnits = 0,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/bar/restock-requests/$transferId/fulfill'),
            headers: _headers(),
            body: jsonEncode({
              'issuedUnits': issuedUnits,
              if (allocationDeviceId != null) 'allocationDeviceId': allocationDeviceId,
              'allocationUnits': allocationUnits,
              'emptyBottlesReturned': emptyBottlesReturned,
              if (pin != null) 'pin': pin.trim(),
              if (receiverPin != null) 'receiverPin': receiverPin.trim(),
            }),
          ).timeout(const Duration(seconds: 8)));
      if (response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {'success': false, 'error': _extractError(response, 'Failed to fulfill restock')};
    } catch (_) {
      return {'success': false, 'error': 'Network error fulfilling restock.'};
    }
  }

  /// Bartender confirms counter receipt of an in-transit (`Dispatched`) restock delivery with their own PIN.
  static Future<Map<String, dynamic>> confirmBarRestockReceipt({
    required String transferId,
    String? pin,
    String? notes,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/bar/restock-requests/$transferId/receive'),
            headers: _headers(),
            body: jsonEncode({
              if (pin != null) 'pin': pin.trim(),
              if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
            }),
          ).timeout(const Duration(seconds: 8)));
      if (response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {'success': false, 'error': _extractError(response, 'Failed to confirm counter receipt')};
    } catch (_) {
      return {'success': false, 'error': 'Network error confirming counter receipt.'};
    }
  }

  /// Walk-in Counter Sale (Pay & Dispense in 1 Atomic Step).
  static Future<Map<String, dynamic>> quickBarCounterSale({
    required String barStationId,
    String? venueTableId,
    String? tableOrTabLabel,
    required List<Map<String, dynamic>> items,
    String paymentMethod = 'Cash',
    String? referenceCode,
    String? barGuestProfileId,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/bar/orders/quick-sale'),
            headers: _headers(),
            body: jsonEncode({
              'barStationId': barStationId,
              if (venueTableId != null) 'venueTableId': venueTableId,
              if (tableOrTabLabel != null) 'tableOrTabLabel': tableOrTabLabel,
              'items': items,
              'paymentMethod': paymentMethod,
              if (referenceCode != null) 'referenceCode': referenceCode.trim(),
              if (barGuestProfileId != null) 'barGuestProfileId': barGuestProfileId,
            }),
          ).timeout(const Duration(seconds: 8)));
      if (response.statusCode == 200 || response.statusCode == 201) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {'success': false, 'error': _extractError(response, 'Failed quick counter sale')};
    } catch (_) {
      return {'success': false, 'error': 'Network error processing quick counter sale.'};
    }
  }

  /// Shift Opening Entry (Opening Cash Float + Physical Stock Count + Overnight Leakage Detection).
  static Future<Map<String, dynamic>> openBarShift({
    required String barStationId,
    required double openingCashFloatTzs,
    required List<Map<String, dynamic>> lines,
    String? notes,
    String? pin,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/bar/shifts/open'),
            headers: _headers(),
            body: jsonEncode({
              'barStationId': barStationId,
              'openingCashFloatTzs': openingCashFloatTzs,
              'lines': lines,
              if (notes != null) 'notes': notes.trim(),
              if (pin != null) 'pin': pin.trim(),
            }),
          ).timeout(const Duration(seconds: 8)));
      if (response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {'success': false, 'error': _extractError(response, 'Failed to open bar shift')};
    } catch (_) {
      return {'success': false, 'error': 'Network error opening bar shift.'};
    }
  }

  static Future<Map<String, dynamic>> measuredStock(String unit, Map<String, dynamic> body) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
        Uri.parse('$baseUrl/api/v1/bar/measured-stock/$unit'), headers: _headers(), body: jsonEncode(body)));
      if (response.statusCode == 200) return {'success': true};
      return {'success': false, 'error': _extractError(response, 'Stock update failed.')};
    } catch (_) { return {'success': false, 'error': 'Connection required.'}; }
  }

  static Future<Map<String, dynamic>> setBarStockEmergency(String unit, bool enabled, String pin) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
        Uri.parse('$baseUrl/api/v1/bar/stock-emergency/$unit'),
        headers: _headers(), body: jsonEncode({'enabled': enabled, 'pin': pin}),
      ));
      if (response.statusCode == 200) return {'success': true, 'data': jsonDecode(response.body)};
      return {'success': false, 'error': _extractError(response, 'Could not change emergency mode.')};
    } catch (_) { return {'success': false, 'error': 'Connection required.'}; }
  }

  static Future<Map<String, dynamic>> createBarOrder({
    String? businessUnitId,
    String? venueTableId,
    String? tableOrTabLabel,
    String? paymentModeOverride,
    required List<Map<String, dynamic>> items,
    String? activeOrderId,
    String? barGuestProfileId,
  }) async {
    final allocationUnit = businessUnitId ?? BarOfflineTill.instance.localUnit ?? '';
    final till = BarOfflineTill.instance;
    final hasOfflineGrant = await till.hasValidOfflineSession(allocationUnit);
    final useLocalOrder = till.localMode
        ? !(hasActiveSession && (isOfficeLanMode || !hasOfflineGrant))
        : (!isOfficeLanMode &&
            await () async {
              final cached = await till.cachedWorkspace(allocationUnit);
              final emergencyUntil = DateTime.tryParse(cached?['stockOverrideUntilUtc']?.toString() ?? '');
              final onlineEmergency = emergencyUntil?.isAfter(DateTime.now().toUtc()) ?? false;
              return !onlineEmergency && hasOfflineGrant && await till.hasStockAllocation(allocationUnit);
            }());
    if (useLocalOrder) {
      try {
        final data = await till.localOrder(
          unit: allocationUnit,
          tableId: venueTableId, label: tableOrTabLabel, mode: paymentModeOverride,
          items: items, activeOrderId: activeOrderId);
        till.localMode = true;
        unawaited(till.sync().catchError((Object _) => 0));
        return {'success': true, 'data': data};
      } catch (e) { return {'success': false, 'error': e.toString()}; }
    }
    try {
      final response = await _authenticatedRequest(() => _client.post(
            Uri.parse('$baseUrl/api/v1/bar/orders'),
            headers: _headers(),
            body: jsonEncode({
              if (businessUnitId != null) 'businessUnitId': businessUnitId,
              if (venueTableId != null) 'venueTableId': venueTableId,
              'tableOrTabLabel': tableOrTabLabel,
              if (paymentModeOverride != null) 'paymentModeOverride': paymentModeOverride,
              'items': items,
              if (activeOrderId != null) 'activeOrderId': activeOrderId,
              if (barGuestProfileId != null) 'barGuestProfileId': barGuestProfileId,
            }),
          ).timeout(const Duration(seconds: 8)));
      if (response.statusCode == 201 || response.statusCode == 200) {
        till.localMode = false;
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {'success': false, 'error': _extractError(response, 'Failed to submit order')};
    } catch (_) {
      return {
        'success': false,
        'error': isOfficeLanMode
            ? 'Server ya ofisi haifikiki kwa sasa. Hakikisha mtandao wa LAN na server vinafanya kazi kisha jaribu tena.'
            : 'Network error submitting order.',
      };
    }
  }

  static Future<Map<String, dynamic>> barControls(String venue, {String? action, Map<String,dynamic>? body}) async {
    if (BarOfflineTill.instance.localMode && action != null && action.startsWith('till/')) {
      try { return await BarOfflineTill.instance.localCounter(venue, action, body ?? {}); }
      catch (e) { return {'error': e.toString()}; }
    }
    if (usingLocalBarWorkspace && action == 'role-summary') {
      final ws = await BarOfflineTill.instance.cachedWorkspace(venue);
      final own = ((ws?['activeOrders'] as List?) ?? []).where((o) => o['waiterUserId'] == currentUserId).toList();
      return {'offline':true,'name':BarOfflineTill.instance.waiterName ?? 'Staff','orders':[
        for(final o in own) {'id':o['id'],'number':o['orderNumber'],'detail':o['tableOrTabLabel'],'amount':o['totalAmountTzs']??0,'paid':o['paidAmountTzs']??0,'status':o['paymentStatus']??'Unpaid'}
      ],'payments':[],'outstanding':[for(final o in own)if((o['balanceDueTzs'] as num? ??0)>0){'number':o['orderNumber'],'amount':o['balanceDueTzs']} ]};
    }
    if (usingLocalBarWorkspace) return {'error': 'This action requires a connection.'};
    final url = Uri.parse('$baseUrl/api/v1/bar/controls/$venue${action == null ? '' : '/$action'}');
    try {
      final result = await _authenticatedRequest(() => (action == null
          ? http.get(url, headers: _headers())
          : http.post(url, headers: _headers(), body: jsonEncode(body)))
          .timeout(const Duration(seconds: 12)));
      if (result.statusCode == 200) return jsonDecode(result.body) as Map<String,dynamic>;
      return {
        'error': _extractError(
          result,
          action == null
              ? 'Could not load duty information. Check venue access or sign in again.'
              : 'Could not save the duty change. Check manager PIN and permissions.',
        ),
      };
    } catch (_) {
      return {'error': 'Angalia mtandao na pakia tena. Refresh before retrying.'};
    }
  }

  static Future<Map<String, dynamic>> recordBarOrderPayment({
    required String orderId,
    required String pin,
    String? clientRequestId,
    required double amountTzs,
    required String paymentMethod,
    String? referenceCode,
  }) async {
    final till = BarOfflineTill.instance;
    final useLocalPayment = till.localMode &&
        !(hasActiveSession && (isOfficeLanMode || !(await till.hasValidOfflineSession(till.localUnit ?? ''))));
    if (useLocalPayment) {
      try {
        final data = await till.localPayment(
          till.localUnit ?? '', orderId, pin, amountTzs, paymentMethod);
        return {'success': true, 'data': data};
      } catch (e) { return {'success': false, 'error': e.toString()}; }
    }
    try {
      final response = await _authenticatedRequest(() => _client.post(
            Uri.parse('$baseUrl/api/v1/bar/orders/$orderId/payments'),
            headers: _headers(),
            body: jsonEncode({
              'pin': pin,
              if (clientRequestId != null) 'clientRequestId': clientRequestId,
              'amountTzs': amountTzs,
              'paymentMethod': paymentMethod,
              'referenceCode': referenceCode,
            }),
          ).timeout(const Duration(seconds: 8)));
      if (response.statusCode == 200) {
        till.localMode = false;
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {'success': false, 'error': _extractError(response, 'Payment confirmation failed')};
    } catch (_) {
      return {'success': false, 'error': 'Network error confirming payment.'};
    }
  }

  static Future<Map<String, dynamic>> voidBarOrderItem({
    required String orderId,
    required String itemId,
    required String reason,
    String? managerPin,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/bar/orders/$orderId/items/$itemId/void'),
            headers: _headers(),
            body: jsonEncode({
              'reason': reason,
              if (managerPin != null) 'managerPin': managerPin.trim(),
            }),
          ).timeout(const Duration(seconds: 8)));
      if (response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {'success': false, 'error': _extractError(response, 'Void failed')};
    } catch (_) {
      return {'success': false, 'error': 'Network error voiding item.'};
    }
  }

  static Future<Map<String, dynamic>> replaceBarOrderItem({
    required String orderId,
    required String itemId,
    required String replacementProductId,
    required String saleMode,
    required int quantity,
    required String reason,
    required String managerPin,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/bar/orders/$orderId/items/$itemId/replace'),
            headers: _headers(),
            body: jsonEncode({
              'replacement': {
                'barProductId': replacementProductId,
                'saleMode': saleMode,
                'quantity': quantity,
              },
              'reason': reason.trim(),
              'managerPin': managerPin.trim(),
            }),
          ).timeout(const Duration(seconds: 8)));
      if (response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {'success': false, 'error': _extractError(response, 'Item change failed')};
    } catch (_) {
      return {'success': false, 'error': 'Network error changing order item.'};
    }
  }

  static Future<Map<String, dynamic>> issueBarStationTicket({required String pin, required String ticketId}) async {
    final till = BarOfflineTill.instance;
    final useLocalIssue = till.localMode &&
        !(hasActiveSession && (isOfficeLanMode || !(await till.hasValidOfflineSession(till.localUnit ?? ''))));
    if (useLocalIssue) {
      try {
        await till.localIssue(till.localUnit ?? '', ticketId, pin);
        return {'success': true};
      } catch (e) { return {'success': false, 'error': e.toString()}; }
    }
    try {
      final response = await _authenticatedRequest(() => _client.post(
            Uri.parse('$baseUrl/api/v1/bar/tickets/$ticketId/issue'),
            headers: _headers(),
            body: jsonEncode({'pin': pin}),
          ).timeout(const Duration(seconds: 8)));
      if (response.statusCode == 200) {
        till.localMode = false;
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {'success': false, 'error': _extractError(response, 'Cannot issue ticket')};
    } catch (_) {
      return {'success': false, 'error': 'Network error issuing ticket.'};
    }
  }

  static Future<Map<String, dynamic>> reportBarBreakage({
    required String barStationId,
    required String barProductId,
    required int quantity,
    required String reason,
    String? photoUrl,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/bar/breakages'),
            headers: _headers(),
            body: jsonEncode({
              'barStationId': barStationId,
              'barProductId': barProductId,
              'quantity': quantity,
              'reason': reason,
              'photoUrl': photoUrl,
            }),
          ).timeout(const Duration(seconds: 8)));
      if (response.statusCode == 201 || response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {'success': false, 'error': _extractError(response, 'Failed to log breakage')};
    } catch (_) {
      return {'success': false, 'error': 'Network error logging breakage.'};
    }
  }

  static Future<Map<String, dynamic>> reviewBarBreakage({
    required String breakageId,
    required bool approve,
    String? pin,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/bar/breakages/$breakageId/review'),
            headers: _headers(),
            body: jsonEncode({'approve': approve, if (pin != null) 'pin': pin.trim()}),
          ).timeout(const Duration(seconds: 8)));
      if (response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {'success': false, 'error': _extractError(response, 'Failed to review breakage')};
    } catch (_) {
      return {'success': false, 'error': 'Network error reviewing breakage.'};
    }
  }

  static Future<List<Map<String, dynamic>>?> fetchBlindShiftSheet({required String stationId}) async {
    try {
      final response = await _authenticatedRequest(() => http
          .get(Uri.parse('$baseUrl/api/v1/bar/stations/$stationId/blind-sheet'), headers: _headers())
          .timeout(const Duration(seconds: 8)));
      if (response.statusCode == 200) {
        return (jsonDecode(response.body) as List<dynamic>).cast<Map<String, dynamic>>();
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>> completeBarShiftHandover({
    required String barStationId,
    required List<Map<String, dynamic>> lines,
    String? incomingStaffName,
    String? pin,
    String? notes,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/bar/shifts/handover'),
            headers: _headers(),
            body: jsonEncode({
              'barStationId': barStationId,
              'lines': lines,
              'incomingStaffName': incomingStaffName,
              if (pin != null) 'pin': pin.trim(),
              'notes': notes,
            }),
          ).timeout(const Duration(seconds: 8)));
      if (response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {'success': false, 'error': _extractError(response, 'Shift handover failed')};
    } catch (_) {
      return {'success': false, 'error': 'Network error completing shift handover.'};
    }
  }

  static Future<Map<String, dynamic>?> fetchBarReports({
    String? businessUnitId,
    DateTime? fromUtc,
    DateTime? toUtc,
  }) async {
    try {
      final queryParameters = <String, String>{
        if (businessUnitId != null && businessUnitId.isNotEmpty)
          'businessUnitId': businessUnitId,
        if (fromUtc != null) 'fromUtc': fromUtc.toUtc().toIso8601String(),
        if (toUtc != null) 'toUtc': toUtc.toUtc().toIso8601String(),
      };
      final uri = Uri.parse('$baseUrl/api/v1/bar/reports')
          .replace(queryParameters: queryParameters);
      final response = await _authenticatedRequest(() => http
          .get(uri, headers: _headers())
          .timeout(const Duration(seconds: 8)));
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // --- Standalone Bar Guest CRM, Offers & Public QR Hub Endpoints ---

  static Future<Map<String, dynamic>?> fetchBarGuestConfig(String businessUnitId) async {
    try {
      final response = await _authenticatedRequest(() => http
          .get(Uri.parse('$baseUrl/api/v1/bar/guest-config?businessUnitId=$businessUnitId'), headers: _headers())
          .timeout(const Duration(seconds: 8)));
      if (response.statusCode == 200) return jsonDecode(response.body) as Map<String, dynamic>;
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>> upsertBarGuestConfig({
    required String businessUnitId,
    required String venueDisplayName,
    String? wifiSsid,
    String? wifiPassword,
    String? lipaNambaCode,
    String? lipaNambaName,
    String? googleReviewUrl,
    int loyaltyTargetStamps = 9,
    String loyaltyRewardTitle = 'Free House Drink',
    bool allowGuestOrdering = false,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.put(
            Uri.parse('$baseUrl/api/v1/bar/guest-config'),
            headers: _headers(),
            body: jsonEncode({
              'businessUnitId': businessUnitId,
              'venueDisplayName': venueDisplayName.trim(),
              'wifiSsid': wifiSsid,
              'wifiPassword': wifiPassword,
              'lipaNambaCode': lipaNambaCode,
              'lipaNambaName': lipaNambaName,
              'googleReviewUrl': googleReviewUrl,
              'loyaltyTargetStamps': loyaltyTargetStamps,
              'loyaltyRewardTitle': loyaltyRewardTitle.trim(),
              'allowGuestOrdering': allowGuestOrdering,
            }),
          ).timeout(const Duration(seconds: 8)));
      if (response.statusCode == 200) return {'success': true, 'data': jsonDecode(response.body)};
      return {'success': false, 'error': _extractError(response, 'Failed to save guest config')};
    } catch (_) {
      return {'success': false, 'error': 'Network error saving guest config.'};
    }
  }

  static Future<List<Map<String, dynamic>>?> fetchBarGuests({
    required String businessUnitId,
    String? search,
    int? birthdayMonth,
    int? inactiveDays,
    String? favoriteCategory,
    bool optInOnly = false,
  }) async {
    try {
      final params = <String, String>{'businessUnitId': businessUnitId};
      if (search != null && search.trim().isNotEmpty) params['search'] = search.trim();
      if (birthdayMonth != null) params['birthdayMonth'] = '$birthdayMonth';
      if (inactiveDays != null) params['inactiveDays'] = '$inactiveDays';
      if (favoriteCategory != null && favoriteCategory.isNotEmpty) params['favoriteCategory'] = favoriteCategory;
      if (optInOnly) params['optInOnly'] = 'true';
      final uri = Uri.parse('$baseUrl/api/v1/bar/guests').replace(queryParameters: params);
      final response = await _authenticatedRequest(() => http.get(uri, headers: _headers()).timeout(const Duration(seconds: 8)));
      if (response.statusCode == 200) {
        return (jsonDecode(response.body) as List<dynamic>).cast<Map<String, dynamic>>();
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>> upsertBarGuest({
    required String businessUnitId,
    required String fullName,
    required String phoneNumber,
    String? email,
    int? birthdayMonth,
    int? birthdayDay,
    bool marketingOptIn = true,
    String? notes,
    String? attachToOrderId,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/bar/guests'),
            headers: _headers(),
            body: jsonEncode({
              'businessUnitId': businessUnitId,
              'fullName': fullName.trim(),
              'phoneNumber': phoneNumber.trim(),
              if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
              if (birthdayMonth != null) 'birthdayMonth': birthdayMonth,
              if (birthdayDay != null) 'birthdayDay': birthdayDay,
              'marketingOptIn': marketingOptIn,
              if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
              if (attachToOrderId != null) 'attachToOrderId': attachToOrderId,
            }),
          ).timeout(const Duration(seconds: 8)));
      if (response.statusCode == 200) return {'success': true, 'data': jsonDecode(response.body)};
      return {'success': false, 'error': _extractError(response, 'Failed to save guest')};
    } catch (_) {
      return {'success': false, 'error': 'Network error saving guest.'};
    }
  }

  static Future<List<Map<String, dynamic>>?> fetchBarVouchers(String businessUnitId) async {
    try {
      final response = await _authenticatedRequest(() => http
          .get(Uri.parse('$baseUrl/api/v1/bar/vouchers?businessUnitId=$businessUnitId'), headers: _headers())
          .timeout(const Duration(seconds: 8)));
      if (response.statusCode == 200) {
        return (jsonDecode(response.body) as List<dynamic>).cast<Map<String, dynamic>>();
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>> createBarVoucher({
    required String businessUnitId,
    String? barGuestProfileId,
    String? voucherCode,
    required String title,
    String discountType = 'FixedTzs',
    double discountValue = 0,
    int validDays = 30,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/bar/vouchers'),
            headers: _headers(),
            body: jsonEncode({
              'businessUnitId': businessUnitId,
              if (barGuestProfileId != null) 'barGuestProfileId': barGuestProfileId,
              if (voucherCode != null && voucherCode.trim().isNotEmpty) 'voucherCode': voucherCode.trim(),
              'title': title.trim(),
              'discountType': discountType,
              'discountValue': discountValue,
              'validDays': validDays,
            }),
          ).timeout(const Duration(seconds: 8)));
      if (response.statusCode == 201 || response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {'success': false, 'error': _extractError(response, 'Failed to create voucher')};
    } catch (_) {
      return {'success': false, 'error': 'Network error creating voucher.'};
    }
  }

  static Future<Map<String, dynamic>> redeemBarVoucher({
    required String orderId,
    required String voucherCode,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/bar/orders/$orderId/redeem-voucher'),
            headers: _headers(),
            body: jsonEncode({'voucherCode': voucherCode.trim()}),
          ).timeout(const Duration(seconds: 8)));
      if (response.statusCode == 200) return {'success': true, 'data': jsonDecode(response.body)};
      return {'success': false, 'error': _extractError(response, 'Failed to redeem voucher')};
    } catch (_) {
      return {'success': false, 'error': 'Network error redeeming voucher.'};
    }
  }

  static Future<bool> acknowledgeBarFeedback(String feedbackId) async {
    try {
      final response = await _authenticatedRequest(() => http
          .post(Uri.parse('$baseUrl/api/v1/bar/feedback/$feedbackId/acknowledge'), headers: _headers())
          .timeout(const Duration(seconds: 8)));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  // --- Public Guest QR / NFC Hub Endpoints (No Staff Auth) ---

  static Future<Map<String, dynamic>?> fetchPublicGuestHub(String qrToken) async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/api/v1/bar/guest/$qrToken/hub'), headers: {'Content-Type': 'application/json'})
          .timeout(const Duration(seconds: 8));
      if (response.statusCode == 200) return jsonDecode(response.body) as Map<String, dynamic>;
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<List<Map<String, dynamic>>> lookupPublicGuestBill(String qrToken, String query) async {
    try {
      final uri = Uri.parse('$baseUrl/api/v1/bar/guest/$qrToken/bill/lookup').replace(queryParameters: {'query': query.trim()});
      final response = await http.get(uri, headers: {'Content-Type': 'application/json'}).timeout(const Duration(seconds: 8));
      if (response.statusCode == 200) {
        return (jsonDecode(response.body) as List<dynamic>).cast<Map<String, dynamic>>();
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  static Future<bool> sendPublicGuestPing(String qrToken, {String pingType = 'CallWaiter', String? orderId}) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/api/v1/bar/guest/$qrToken/ping'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'pingType': pingType, if (orderId != null) 'orderId': orderId}),
          )
          .timeout(const Duration(seconds: 8));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> submitPublicGuestFeedback(String qrToken, {required int rating, String? comment, String? orderNumber}) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/api/v1/bar/guest/$qrToken/feedback'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'rating': rating, if (comment != null) 'comment': comment, if (orderNumber != null) 'orderNumber': orderNumber}),
          )
          .timeout(const Duration(seconds: 8));
      return response.statusCode == 201 || response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<Map<String, dynamic>> joinPublicGuestLoyalty(
    String qrToken, {
    required String fullName,
    required String phoneNumber,
    String? email,
    int? birthdayMonth,
    int? birthdayDay,
    bool marketingOptIn = true,
  }) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/api/v1/bar/guest/$qrToken/loyalty'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'fullName': fullName.trim(),
              'phoneNumber': phoneNumber.trim(),
              if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
              if (birthdayMonth != null) 'birthdayMonth': birthdayMonth,
              if (birthdayDay != null) 'birthdayDay': birthdayDay,
              'marketingOptIn': marketingOptIn,
            }),
          )
          .timeout(const Duration(seconds: 8));
      if (response.statusCode == 200) return {'success': true, 'data': jsonDecode(response.body)};
      return {'success': false, 'error': _extractError(response, 'Could not join rewards')};
    } catch (_) {
      return {'success': false, 'error': 'Network error joining rewards.'};
    }
  }

  static Future<Map<String, dynamic>> submitPublicGuestOrder(
    String qrToken, {
    String? activeOrderId,
    String? guestTabLabel,
    required List<Map<String, dynamic>> items,
  }) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/api/v1/bar/guest/$qrToken/orders'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              if (activeOrderId != null) 'activeOrderId': activeOrderId,
              if (guestTabLabel != null && guestTabLabel.trim().isNotEmpty) 'guestTabLabel': guestTabLabel.trim(),
              'items': items,
            }),
          )
          .timeout(const Duration(seconds: 8));
      if (response.statusCode == 201 || response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {'success': false, 'error': _extractError(response, 'Could not submit order')};
    } catch (_) {
      return {'success': false, 'error': 'Network error submitting guest order.'};
    }
  }

  // --- Real-Time Notifications & Device Push Registry Endpoints ---

  static Future<Map<String, dynamic>?> fetchNotifications({
    bool unreadOnly = false,
    int limit = 30,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/api/v1/notifications?unreadOnly=$unreadOnly&limit=$limit');
      final response = await _authenticatedRequest(() => http
          .get(uri, headers: _headers())
          .timeout(const Duration(seconds: 15)));
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<bool> markNotificationRead(String notificationId) async {
    try {
      final response = await _authenticatedRequest(() => http
          .post(Uri.parse('$baseUrl/api/v1/notifications/$notificationId/read'), headers: _headers())
          .timeout(const Duration(seconds: 6)));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> markAllNotificationsRead() async {
    try {
      final response = await _authenticatedRequest(() => http
          .post(Uri.parse('$baseUrl/api/v1/notifications/read-all'), headers: _headers())
          .timeout(const Duration(seconds: 6)));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> registerDeviceToken({
    required String token,
    required String platform,
    String? deviceName,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/notifications/devices'),
            headers: _headers(),
            body: jsonEncode({
              'token': token,
              'platform': platform,
              'deviceName': deviceName,
            }),
          ).timeout(const Duration(seconds: 6)));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> unregisterDeviceToken(String token) async {
    try {
      final encoded = Uri.encodeComponent(token);
      final response = await _authenticatedRequest(() => http
          .delete(Uri.parse('$baseUrl/api/v1/notifications/devices/$encoded'), headers: _headers())
          .timeout(const Duration(seconds: 6)));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  // --- Enterprise Settings, Hardware Registry, Locations & Health Endpoints ---

  static Future<Map<String, dynamic>?> fetchEnterpriseSettings() async {
    try {
      final response = await _authenticatedRequest(() => http
          .get(Uri.parse('$baseUrl/api/v1/settings'), headers: _headers())
          .timeout(const Duration(seconds: 6)));
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>> updateOrganizationSettings({
    required String holdingName,
    required String hqAddress,
    required String tinNumber,
    required String vrnNumber,
    required String contactEmail,
    required String contactPhone,
    required String defaultCurrency,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.put(
            Uri.parse('$baseUrl/api/v1/settings/organization'),
            headers: _headers(),
            body: jsonEncode({
              'holdingName': holdingName,
              'hqAddress': hqAddress,
              'tinNumber': tinNumber,
              'vrnNumber': vrnNumber,
              'contactEmail': contactEmail,
              'contactPhone': contactPhone,
              'defaultCurrency': defaultCurrency,
            }),
          ).timeout(const Duration(seconds: 8)));
      if (response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {'success': false, 'error': _extractError(response, 'Failed to save organization profile')};
    } catch (_) {
      return {'success': false, 'error': 'Network error while saving organization profile.'};
    }
  }

  static Future<Map<String, dynamic>> updatePolicySettings({
    required String adminPin,
    required bool requireDualPinCheckout,
    required bool forceFirstLoginPinRotation,
    required int maxLoginAttempts,
    required int maxPinAttempts,
    required bool barAutoRestockAlerts,
    required bool barMandatoryBlindAudit,
    required bool enforceCreditLimitHold,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.put(
            Uri.parse('$baseUrl/api/v1/settings/policies'),
            headers: _headers(),
            body: jsonEncode({
              'adminPin': adminPin,
              'requireDualPinCheckout': requireDualPinCheckout,
              'forceFirstLoginPinRotation': forceFirstLoginPinRotation,
              'maxLoginAttempts': maxLoginAttempts,
              'maxPinAttempts': maxPinAttempts,
              'barAutoRestockAlerts': barAutoRestockAlerts,
              'barMandatoryBlindAudit': barMandatoryBlindAudit,
              'enforceCreditLimitHold': enforceCreditLimitHold,
            }),
          ).timeout(const Duration(seconds: 8)));
      if (response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {'success': false, 'error': _extractError(response, 'Policy update rejected')};
    } catch (_) {
      return {'success': false, 'error': 'Network error while saving security policies.'};
    }
  }

  static Future<Map<String, dynamic>> updateFinanceSettings({
    required String adminPin,
    required double defaultVatPercent,
    required int defaultPaymentTermsDays,
    required String baseCurrency,
    required bool traEfdEnabled,
    required String invoiceFooterNote,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.put(
            Uri.parse('$baseUrl/api/v1/settings/finance'),
            headers: _headers(),
            body: jsonEncode({
              'adminPin': adminPin,
              'defaultVatPercent': defaultVatPercent,
              'defaultPaymentTermsDays': defaultPaymentTermsDays,
              'baseCurrency': baseCurrency,
              'traEfdEnabled': traEfdEnabled,
              'invoiceFooterNote': invoiceFooterNote,
            }),
          ).timeout(const Duration(seconds: 8)));
      if (response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {'success': false, 'error': _extractError(response, 'Finance update rejected')};
    } catch (_) {
      return {'success': false, 'error': 'Network error while saving finance settings.'};
    }
  }

  static Future<Map<String, dynamic>> updateNotificationSettings({
    required bool sseEnabled,
    required bool emailEnabled,
    required bool webhookEnabled,
    String? webhookUrl,
    required String smtpHost,
    required String smtpFrom,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.put(
            Uri.parse('$baseUrl/api/v1/settings/notifications'),
            headers: _headers(),
            body: jsonEncode({
              'sseEnabled': sseEnabled,
              'emailEnabled': emailEnabled,
              'webhookEnabled': webhookEnabled,
              if (webhookUrl != null && webhookUrl.trim().isNotEmpty) 'webhookUrl': webhookUrl.trim(),
              'smtpHost': smtpHost,
              'smtpFrom': smtpFrom,
            }),
          ).timeout(const Duration(seconds: 8)));
      if (response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {'success': false, 'error': _extractError(response, 'Notification settings update failed')};
    } catch (_) {
      return {'success': false, 'error': 'Network error while saving notification channels.'};
    }
  }

  static Future<Map<String, dynamic>> sendTestNotification() async {
    try {
      final response = await _authenticatedRequest(() => http
          .post(Uri.parse('$baseUrl/api/v1/settings/notifications/test'), headers: _headers())
          .timeout(const Duration(seconds: 6)));
      if (response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {'success': false, 'error': _extractError(response, 'Failed to send test alert')};
    } catch (_) {
      return {'success': false, 'error': 'Network error while sending test alert.'};
    }
  }

  static Future<List<Map<String, dynamic>>?> fetchHardwareDevices({String? businessUnitId}) async {
    try {
      final q = (businessUnitId != null && businessUnitId.isNotEmpty) ? '?businessUnitId=$businessUnitId' : '';
      final response = await _authenticatedRequest(() => http
          .get(Uri.parse('$baseUrl/api/v1/settings/hardware$q'), headers: _headers())
          .timeout(const Duration(seconds: 6)));
      if (response.statusCode == 200) {
        return (jsonDecode(response.body) as List<dynamic>).cast<Map<String, dynamic>>();
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>> upsertHardwareDevice({
    String? id,
    required String businessUnitId,
    String? locationId,
    required String name,
    required String deviceType,
    required String connectionType,
    required String connectionTarget,
    int? port,
    int? paperWidthMm,
    int? labelHeightMm,
    required String protocol,
    bool autoCut = true,
    bool openCashDrawerOnCash = false,
    bool isDefaultForLocation = false,
    bool isActive = true,
    String? notes,
  }) async {
    final payload = jsonEncode({
      'businessUnitId': businessUnitId,
      'locationId': locationId,
      'name': name,
      'deviceType': deviceType,
      'connectionType': connectionType,
      'connectionTarget': connectionTarget,
      'port': port,
      'paperWidthMm': paperWidthMm,
      'labelHeightMm': labelHeightMm,
      'protocol': protocol,
      'autoCut': autoCut,
      'openCashDrawerOnCash': openCashDrawerOnCash,
      'isDefaultForLocation': isDefaultForLocation,
      'isActive': isActive,
      'notes': notes,
    });
    try {
      final uri = id == null
          ? Uri.parse('$baseUrl/api/v1/settings/hardware')
          : Uri.parse('$baseUrl/api/v1/settings/hardware/$id');
      final response = await _authenticatedRequest(() => (id == null
              ? http.post(uri, headers: _headers(), body: payload)
              : http.put(uri, headers: _headers(), body: payload))
          .timeout(const Duration(seconds: 8)));
      if (response.statusCode == 200 || response.statusCode == 201) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {'success': false, 'error': _extractError(response, 'Failed to save hardware device')};
    } catch (_) {
      return {'success': false, 'error': 'Network error while saving hardware device.'};
    }
  }

  static Future<Map<String, dynamic>> deleteHardwareDevice(String id, {String? pin}) async {
    try {
      final uri = Uri.parse('$baseUrl/api/v1/settings/hardware/$id${pin != null ? '?pin=${Uri.encodeComponent(pin.trim())}' : ''}');
      final response = await _authenticatedRequest(() => http
          .delete(uri, headers: _headers())
          .timeout(const Duration(seconds: 6)));
      if (response.statusCode == 200) {
        return {'success': true};
      }
      return {'success': false, 'error': _extractError(response, 'Failed to remove device')};
    } catch (_) {
      return {'success': false, 'error': 'Network error while deleting device.'};
    }
  }

  static Future<bool> claimStationPrint(String ticketId) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
        Uri.parse('$baseUrl/api/v1/station-print/$ticketId/claim'),
        headers: _headers()).timeout(const Duration(seconds: 8)));
      return response.statusCode == 200 && (jsonDecode(response.body)['claimed'] == true);
    } catch (_) { return false; }
  }

  static Future<Map<String, dynamic>> printerTestRequest(String path,
      {bool get = false, Map<String, dynamic>? body}) async {
    try {
      final uri = Uri.parse('$baseUrl/api/v1/printer-tests/$path');
      final response = await _authenticatedRequest(() => (get
          ? http.get(uri, headers: _headers())
          : http.post(uri, headers: _headers(), body: jsonEncode(body ?? {})))
          .timeout(const Duration(seconds: 8)));
      if (response.statusCode == 204) return {};
      if (response.statusCode != 200) return {'error': 'Request failed (${response.statusCode})'};
      return jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      return {'error': 'Network unavailable'};
    }
  }

  static Future<void> recordHardwareTestResult({
    required String deviceId,
    required bool isSuccess,
    required String statusMessage,
  }) async {
    try {
      await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/settings/hardware/$deviceId/test-result'),
            headers: _headers(),
            body: jsonEncode({'isSuccess': isSuccess, 'statusMessage': statusMessage}),
          ).timeout(const Duration(seconds: 5)));
    } catch (_) {}
  }

  static Future<Map<String, dynamic>?> fetchSystemHealth() async {
    try {
      final response = await _authenticatedRequest(() => http
          .get(Uri.parse('$baseUrl/api/v1/settings/health'), headers: _headers())
          .timeout(const Duration(seconds: 6)));
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<String> companyAction(String id,String action,String pin) async {
    final response = await _authenticatedRequest(()=>http.post(
      Uri.parse('$baseUrl/api/v1/business-units/$id/lifecycle'),headers:_headers(),
      body:jsonEncode({'action':action,'pin':pin})).timeout(const Duration(seconds:25)));
    if(response.statusCode!=200) throw Exception(_extractError(response,'Check PIN and permissions'));
    return jsonDecode(response.body)['action'] as String;
  }

  static Future<Map<String, dynamic>> updateBusinessUnit({
    required String id,
    required String name,
    required String businessType,
    required String officeLocation,
    String? taxIdentificationNumber,
    String? vrnNumber,
    String currency = 'TZS',
    bool isActive = true,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.put(
            Uri.parse('$baseUrl/api/v1/business-units/$id'),
            headers: _headers(),
            body: jsonEncode({
              'name': name,
              'businessType': businessType,
              'officeLocation': officeLocation,
              'taxIdentificationNumber': taxIdentificationNumber,
              'vrnNumber': vrnNumber,
              'currency': currency,
              'isActive': isActive,
            }),
          ).timeout(const Duration(seconds: 8)));
      if (response.statusCode == 200) {
        return {'success': true};
      }
      return {'success': false, 'error': _extractError(response, 'Failed to update company')};
    } catch (_) {
      return {'success': false, 'error': 'Network error while updating company.'};
    }
  }

  static Future<List<Map<String, dynamic>>?> fetchLocationsByCompany(String businessUnitId) async {
    try {
      final response = await _authenticatedRequest(() => http
          .get(Uri.parse('$baseUrl/api/v1/business-units/$businessUnitId/locations'), headers: _headers())
          .timeout(const Duration(seconds: 6)));
      if (response.statusCode == 200) {
        return (jsonDecode(response.body) as List<dynamic>).cast<Map<String, dynamic>>();
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>> createLocation({
    required String businessUnitId,
    required String code,
    required String name,
    String locationType = 'Branch',
    String address = '',
    bool isPrimary = false,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/business-units/$businessUnitId/locations'),
            headers: _headers(),
            body: jsonEncode({
              'code': code,
              'name': name,
              'locationType': locationType,
              'address': address,
              'isPrimary': isPrimary,
            }),
          ).timeout(const Duration(seconds: 8)));
      if (response.statusCode == 200 || response.statusCode == 201) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {'success': false, 'error': _extractError(response, 'Failed to add location')};
    } catch (_) {
      return {'success': false, 'error': 'Network error while adding location.'};
    }
  }

  static Future<List<Map<String, dynamic>>?> fetchDepartmentsByCompany(String businessUnitId) async {
    try {
      final response = await _authenticatedRequest(() => http
          .get(Uri.parse('$baseUrl/api/v1/business-units/$businessUnitId/departments'), headers: _headers())
          .timeout(const Duration(seconds: 6)));
      if (response.statusCode == 200) {
        return (jsonDecode(response.body) as List<dynamic>).cast<Map<String, dynamic>>();
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>> createDepartment({
    required String businessUnitId,
    required String code,
    required String name,
    String? description,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/business-units/$businessUnitId/departments'),
            headers: _headers(),
            body: jsonEncode({
              'code': code,
              'name': name,
              'description': description,
            }),
          ).timeout(const Duration(seconds: 8)));
      if (response.statusCode == 200 || response.statusCode == 201) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {'success': false, 'error': _extractError(response, 'Failed to add department')};
    } catch (_) {
      return {'success': false, 'error': 'Network error while adding department.'};
    }
  }

  // --- External Client Portal Endpoints (`/api/v1/client-portal/*`) ---

  static Future<Map<String, dynamic>> enableClientPortalAccess({
    required String clientId,
    required String email,
    required String fullName,
    required String password,
    String? adminPin,
  }) async {
    try {
      final response = await _authenticatedRequest(() => http.post(
            Uri.parse('$baseUrl/api/v1/clients/$clientId/portal-access'),
            headers: _headers(),
            body: jsonEncode({
              'email': email,
              'fullName': fullName,
              'password': password,
              if (adminPin != null && adminPin.isNotEmpty) 'adminPin': adminPin,
            }),
          ).timeout(const Duration(seconds: 10)));
      if (response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {'success': false, 'error': _extractError(response, 'Failed to enable Client Portal access')};
    } catch (_) {
      return {'success': false, 'error': 'Network error while enabling Client Portal access.'};
    }
  }

  static Future<Map<String, dynamic>?> fetchClientPortalProfile() async {
    try {
      final response = await _authenticatedRequest(() => http
          .get(Uri.parse('$baseUrl/api/v1/client-portal/profile'), headers: _headers())
          .timeout(const Duration(seconds: 8)));
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<List<Map<String, dynamic>>?> fetchClientPortalInvoices() async {
    try {
      final response = await _authenticatedRequest(() => http
          .get(Uri.parse('$baseUrl/api/v1/client-portal/invoices'), headers: _headers())
          .timeout(const Duration(seconds: 8)));
      if (response.statusCode == 200) {
        return (jsonDecode(response.body) as List<dynamic>).cast<Map<String, dynamic>>();
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>?> fetchClientPortalStatement({
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    try {
      final params = <String, String>{};
      if (startDate != null) params['startDate'] = startDate.toIso8601String();
      if (endDate != null) params['endDate'] = endDate.toIso8601String();
      final query = params.isEmpty
          ? ''
          : '?${params.entries.map((e) => '${e.key}=${Uri.encodeComponent(e.value)}').join('&')}';
      final response = await _authenticatedRequest(() => http
          .get(Uri.parse('$baseUrl/api/v1/client-portal/statement$query'), headers: _headers())
          .timeout(const Duration(seconds: 8)));
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // --- Server-Side Pagination Endpoints ---

  static Future<Map<String, dynamic>?> _fetchPagedMap(
    String path,
    Map<String, String?> queryParams, {
    Duration timeout = const Duration(seconds: 8),
  }) async {
    try {
      final clean = <String, String>{};
      for (final entry in queryParams.entries) {
        final v = entry.value;
        if (v != null && v.isNotEmpty) {
          clean[entry.key] = v;
        }
      }
      final uri = Uri.parse('$baseUrl$path').replace(
        queryParameters: clean.isEmpty ? null : clean,
      );
      final response = await _authenticatedRequest(() => http
          .get(uri, headers: _headers())
          .timeout(timeout));
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>?> fetchPagedAssets({
    int page = 1,
    int pageSize = 20,
    String? businessUnitId,
    String? category,
    String? status,
    String? search,
    String? sortBy,
    String sortDir = 'asc',
  }) =>
      _fetchPagedMap('/api/v1/assets/paged', {
        'page': '$page',
        'pageSize': '$pageSize',
        'businessUnitId': businessUnitId,
        'category': category,
        'status': status,
        'search': search,
        'sortBy': sortBy,
        'sortDir': sortDir,
      });

  static Future<Map<String, dynamic>?> fetchPagedInvoices({
    int page = 1,
    int pageSize = 20,
    String? businessUnitId,
    String? status,
    String? documentType,
    String? search,
    String? sortBy,
    String sortDir = 'desc',
  }) =>
      _fetchPagedMap('/api/v1/invoices/paged', {
        'page': '$page',
        'pageSize': '$pageSize',
        'businessUnitId': businessUnitId,
        'status': status,
        'documentType': documentType,
        'search': search,
        'sortBy': sortBy,
        'sortDir': sortDir,
      });

  static Future<Map<String, dynamic>?> fetchPagedClients({
    int page = 1,
    int pageSize = 20,
    String? search,
    String? sortBy,
    String sortDir = 'asc',
  }) =>
      _fetchPagedMap('/api/v1/clients/paged', {
        'page': '$page',
        'pageSize': '$pageSize',
        'search': search,
        'sortBy': sortBy,
        'sortDir': sortDir,
      });

  static Future<Map<String, dynamic>?> fetchPagedAuditLogs({
    int page = 1,
    int pageSize = 20,
    String? category,
    String? action,
    String? businessUnitId,
    bool? isSuccess,
    String? search,
  }) =>
      _fetchPagedMap('/api/v1/audit/paged', {
        'page': '$page',
        'pageSize': '$pageSize',
        'category': category,
        'action': action,
        'businessUnitId': businessUnitId,
        'isSuccess': isSuccess?.toString(),
        'search': search,
      });

  static Future<Map<String, dynamic>?> fetchPagedEntityChanges({
    int page = 1,
    int pageSize = 25,
    String? module,
    String? operation,
    String? businessUnitId,
    String? search,
  }) =>
      _fetchPagedMap('/api/v1/audit/changes/paged', {
        'page': '$page',
        'pageSize': '$pageSize',
        'module': module,
        'operation': operation,
        'businessUnitId': businessUnitId,
        'search': search,
      });

  static Future<Map<String, dynamic>?> verifyAuditIntegrity() =>
      fetchFinanceJson('/api/v1/audit/verify-integrity');

  static Future<Map<String, dynamic>?> fetchPagedClientPortalInvoices({
    int page = 1,
    int pageSize = 20,
    String? documentType,
    String? status,
    String? search,
    String? sortBy,
    String sortDir = 'desc',
  }) =>
      _fetchPagedMap('/api/v1/client-portal/invoices/paged', {
        'page': '$page',
        'pageSize': '$pageSize',
        'documentType': documentType,
        'status': status,
        'search': search,
        'sortBy': sortBy,
        'sortDir': sortDir,
      });

  // ── Finance, General Ledger & Staff Vouchers ─────────────────────────────

  static Future<List<Map<String, dynamic>>> fetchFinanceRequests({
    String? businessUnitId,
    int? status,
    bool ownOnly = false,
  }) async {
    final params = <String, String>{};
    if (businessUnitId != null && businessUnitId.isNotEmpty) params['businessUnitId'] = businessUnitId;
    if (status != null) params['status'] = '$status';
    if (ownOnly) params['ownOnly'] = 'true';
    final uri = Uri.parse('$baseUrl/api/v1/finance/requests').replace(queryParameters: params.isEmpty ? null : params);
    final res = await _authenticatedRequest(() => http.get(uri, headers: _headers()).timeout(const Duration(seconds: 10)));
    if (res.statusCode == 200) {
      final list = jsonDecode(res.body);
      if (list is List) return list.whereType<Map<String, dynamic>>().toList();
    }
    return [];
  }

  static Future<Map<String, dynamic>> submitFinanceRequest({
    required String businessUnitId,
    required int requestType,
    required String title,
    required String plainCategory,
    required double amountTzs,
    String? description,
    String? payeeName,
  }) async {
    final res = await _authenticatedRequest(() => http.post(
      Uri.parse('$baseUrl/api/v1/finance/requests'),
      headers: _headers(),
      body: jsonEncode({
        'businessUnitId': businessUnitId,
        'requestType': requestType,
        'title': title,
        'plainCategory': plainCategory,
        'amountTzs': amountTzs,
        'description': description,
        'payeeName': payeeName,
      }),
    ).timeout(const Duration(seconds: 10)));
    if (res.statusCode == 200 || res.statusCode == 201) {
      return {'success': true, ...jsonDecode(res.body) as Map<String, dynamic>};
    }
    return {'success': false, 'error': _extractError(res, 'Failed to submit request')};
  }

  static Future<Map<String, dynamic>> postFinanceAction(
    String path,
    Map<String, dynamic> body,
  ) async {
    final res = await _authenticatedRequest(() => http.post(
      Uri.parse('$baseUrl$path'),
      headers: _headers(),
      body: jsonEncode(body),
    ).timeout(const Duration(seconds: 10)));
    if (res.statusCode == 200) {
      return {'success': true, ...jsonDecode(res.body) as Map<String, dynamic>};
    }
    return {'success': false, 'error': _extractError(res, 'Action failed')};
  }

  static Future<Map<String, dynamic>?> fetchFinanceJson(String path, {Map<String, String>? params}) async {
    final uri = Uri.parse('$baseUrl$path').replace(queryParameters: params?.isEmpty == true ? null : params);
    final res = await _authenticatedRequest(() => http.get(uri, headers: _headers()).timeout(const Duration(seconds: 10)));
    if (res.statusCode == 200) {
      final decoded = jsonDecode(res.body);
      if (decoded is Map<String, dynamic>) return decoded;
    }
    return null;
  }

  static Future<List<Map<String, dynamic>>> fetchFinanceList(String path, {Map<String, String>? params}) async {
    final uri = Uri.parse('$baseUrl$path').replace(queryParameters: params?.isEmpty == true ? null : params);
    final res = await _authenticatedRequest(() => http.get(uri, headers: _headers()).timeout(const Duration(seconds: 10)));
    if (res.statusCode == 200) {
      final decoded = jsonDecode(res.body);
      if (decoded is List) return decoded.whereType<Map<String, dynamic>>().toList();
    }
    return [];
  }

  /// Fetches registered Suppliers/Vendors from the Finance module (`finance.vendors`),
  /// always guaranteeing a universal "Msambazaji wa Jumla (General Supplier)" option.
  static Future<List<Map<String, dynamic>>> fetchFinanceVendors({
    String? businessUnitId,
    String? category,
  }) async {
    const fallbackGeneral = <String, dynamic>{
      'id': 'general-supplier',
      'vendorCode': 'VND-GENERAL',
      'name': 'Msambazaji wa Jumla (General Supplier)',
      'category': 'BeverageSupplier',
      'isGeneralDefault': true,
    };
    try {
      final params = <String, String>{};
      if (businessUnitId != null && businessUnitId.isNotEmpty) {
        params['businessUnitId'] = businessUnitId;
      }
      if (category != null && category.isNotEmpty) {
        params['category'] = category;
      }
      final rows = await fetchFinanceList('/api/v1/finance/vendors', params: params);
      if (rows.isNotEmpty) return rows;
    } catch (_) {}
    return [fallbackGeneral];
  }

  static Future<Map<String, dynamic>> createFinanceVendor({
    required String name,
    String category = 'BeverageSupplier',
    String? phone,
    String? contactPerson,
    String? tinNumber,
    String? vrnNumber,
    String? email,
    String? address,
    String? businessUnitId,
  }) async {
    try {
      final res = await _authenticatedRequest(() => http
          .post(
            Uri.parse('$baseUrl/api/v1/finance/vendors'),
            headers: _headers(),
            body: jsonEncode({
              'name': name,
              'category': category,
              'phone': phone,
              'contactPerson': contactPerson,
              'tinNumber': tinNumber,
              'vrnNumber': vrnNumber,
              'email': email,
              'address': address,
              'businessUnitId': businessUnitId,
            }),
          )
          .timeout(const Duration(seconds: 10)));
      if (res.statusCode == 200 || res.statusCode == 201) {
        final decoded = jsonDecode(res.body);
        return {'success': true, 'data': decoded};
      }
      String msg = 'Failed to save supplier';
      try {
        final decoded = jsonDecode(res.body);
        if (decoded is Map && decoded['error'] != null) {
          msg = decoded['error'].toString();
        } else if (decoded is Map && decoded['message'] != null) {
          msg = decoded['message'].toString();
        }
      } catch (_) {}
      return {'success': false, 'error': msg};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  // --- Enterprise Bar Revenue Protection, Trends, Executive Overview & Offline Sync ---

  static Future<Map<String, dynamic>> getBarRevenueProtection(String unitId) async {
    try {
      final res = await _authenticatedRequest(() => http
          .get(Uri.parse('$baseUrl/api/v1/bar/revenue-protection/$unitId'), headers: _headers())
          .timeout(const Duration(seconds: 10)));
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
      return {'error': _extractError(res, 'Failed to load revenue protection')};
    } catch (_) {
      return {'error': 'Network error loading revenue protection.'};
    }
  }

  static Future<Map<String, dynamic>> runBarRevenueProtectionScan(String unitId) async {
    try {
      final res = await _authenticatedRequest(() => http
          .post(Uri.parse('$baseUrl/api/v1/bar/revenue-protection/$unitId/scan'), headers: _headers())
          .timeout(const Duration(seconds: 10)));
      if (res.statusCode == 200) return {'success': true, ...jsonDecode(res.body) as Map<String, dynamic>};
      return {'success': false, 'error': _extractError(res, 'Scan failed')};
    } catch (_) {
      return {'success': false, 'error': 'Network error running scan.'};
    }
  }

  static Future<Map<String, dynamic>> resolveBarInvestigation(
    String investigationId, {
    required String pin,
    String? notes,
    bool dismiss = false,
  }) async {
    try {
      final res = await _authenticatedRequest(() => http
          .post(
            Uri.parse('$baseUrl/api/v1/bar/revenue-protection/investigations/$investigationId/resolve'),
            headers: _headers(),
            body: jsonEncode({'pin': pin, 'notes': notes, 'dismiss': dismiss}),
          )
          .timeout(const Duration(seconds: 10)));
      if (res.statusCode == 200) return {'success': true, 'data': jsonDecode(res.body)};
      return {'success': false, 'error': _extractError(res, 'Could not resolve investigation')};
    } catch (_) {
      return {'success': false, 'error': 'Network error resolving investigation.'};
    }
  }

  static Future<List<Map<String, dynamic>>> getBarProductTrends(String unitId) async {
    try {
      final res = await _authenticatedRequest(() => http
          .get(Uri.parse('$baseUrl/api/v1/bar/analytics/trends/$unitId'), headers: _headers())
          .timeout(const Duration(seconds: 10)));
      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        if (decoded is List) return decoded.cast<Map<String, dynamic>>();
      }
    } catch (_) {}
    return [];
  }

  static Future<Map<String, dynamic>> getHospitalityExecutiveOverview({DateTime? reportDateUtc}) async {
    try {
      final qs = reportDateUtc != null ? '?reportDateUtc=${Uri.encodeComponent(reportDateUtc.toUtc().toIso8601String())}' : '';
      final res = await _authenticatedRequest(() => http
          .get(Uri.parse('$baseUrl/api/v1/bar/executive-overview$qs'), headers: _headers())
          .timeout(const Duration(seconds: 12)));
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
      return {'error': _extractError(res, 'Failed to load executive overview')};
    } catch (_) {
      return {'error': 'Network error loading executive overview.'};
    }
  }

  static Future<Map<String, dynamic>> signOffDailyBarReport(
    String unitId, {
    required String pin,
    DateTime? reportDateUtc,
    String? notes,
  }) async {
    try {
      final res = await _authenticatedRequest(() => http
          .post(
            Uri.parse('$baseUrl/api/v1/bar/daily-signoff/$unitId'),
            headers: _headers(),
            body: jsonEncode({
              'pin': pin,
              if (reportDateUtc != null) 'reportDateUtc': reportDateUtc.toUtc().toIso8601String(),
              if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
            }),
          )
          .timeout(const Duration(seconds: 10)));
      if (res.statusCode == 201 || res.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(res.body)};
      }
      return {'success': false, 'error': _extractError(res, 'Could not sign off daily report')};
    } catch (_) {
      return {'success': false, 'error': 'Network error signing off daily report.'};
    }
  }

  static Future<Map<String, dynamic>> syncOfflineBarTransactions(
    String unitId,
    List<Map<String, dynamic>> transactions,
  ) async {
    try {
      final res = await _authenticatedRequest(() => http
          .post(
            Uri.parse('$baseUrl/api/v1/bar/offline-sync/$unitId'),
            headers: _headers(),
            body: jsonEncode({'transactions': transactions}),
          )
          .timeout(const Duration(seconds: 15)));
      if (res.statusCode == 200) {
        return {'success': true, ...jsonDecode(res.body) as Map<String, dynamic>};
      }
      return {'success': false, 'error': _extractError(res, 'Offline sync failed')};
    } catch (_) {
      return {'success': false, 'error': 'Network error syncing offline bar transactions.'};
    }
  }

  /// Fetches the direct APK release catalog for the connected environment (Staging or Production).
  /// Falls back cleanly to deterministic endpoint URLs when offline or unreachable.
  static Future<AppReleasesCatalog> fetchMobileAppReleases() async {
    try {
      final response = await http
          .get(
            Uri.parse('$baseUrl/api/v1/downloads/apps'),
            headers: _headers(requiresAuth: false),
          )
          .timeout(const Duration(seconds: 6));

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          return AppReleasesCatalog.fromJson(decoded);
        }
      }
    } catch (_) {
      // Fall back gracefully below so QR download links still resolve to API baseUrl.
    }
    return AppReleasesCatalog.fallbackForBaseUrl(baseUrl);
  }

  // ─── Server-to-Server Sync Status & Control ────────────────────────────────

  static Future<Map<String, dynamic>?> fetchSyncStatus() async {
    try {
      final res = await _authenticatedRequest(() => http
          .get(Uri.parse('$baseUrl/api/v1/sync/status'), headers: _headers())
          .timeout(const Duration(seconds: 8)));
      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        if (decoded is Map<String, dynamic>) return decoded;
      }
    } catch (_) {}
    return null;
  }

  static Future<Map<String, dynamic>?> fetchSyncFailures() async {
    try {
      final res = await _authenticatedRequest(() => http
          .get(Uri.parse('$baseUrl/api/v1/sync/failures'), headers: _headers())
          .timeout(const Duration(seconds: 10)));
      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        if (decoded is Map<String, dynamic>) return decoded;
      }
    } catch (_) {}
    return null;
  }

  static Future<Map<String, dynamic>> retrySyncFailures() async {
    try {
      final res = await _authenticatedRequest(() => http
          .post(Uri.parse('$baseUrl/api/v1/sync/retry'), headers: _headers())
          .timeout(const Duration(seconds: 10)));
      if (res.statusCode == 200) {
        return {'success': true, ...jsonDecode(res.body) as Map<String, dynamic>};
      }
      return {'success': false, 'error': _extractError(res, 'Could not retry failed sync events.')};
    } catch (_) {
      return {'success': false, 'error': 'Network error retrying sync events.'};
    }
  }

  static Future<Map<String, dynamic>> triggerSyncNow() async {
    try {
      final res = await _authenticatedRequest(() => http
          .post(Uri.parse('$baseUrl/api/v1/sync/trigger'), headers: _headers())
          .timeout(const Duration(seconds: 25)));
      if (res.statusCode == 200) {
        return {'success': true, ...jsonDecode(res.body) as Map<String, dynamic>};
      }
      return {'success': false, 'error': _extractError(res, 'Sync trigger failed.')};
    } catch (_) {
      return {'success': false, 'error': 'Network error triggering sync.'};
    }
  }

  static Future<List<Map<String, dynamic>>> fetchSyncNodes() async {
    try {
      final res = await _authenticatedRequest(() => http
          .get(Uri.parse('$baseUrl/api/v1/sync/nodes'), headers: _headers())
          .timeout(const Duration(seconds: 10)));
      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        if (decoded is List) {
          return decoded.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList();
        }
      }
    } catch (_) {}
    return const [];
  }

  static Future<Map<String, dynamic>> registerSyncNode({
    required String nodeId,
    required String displayName,
    List<String>? allowedBusinessUnitIds,
  }) async {
    try {
      final res = await _authenticatedRequest(() => http
          .post(
            Uri.parse('$baseUrl/api/v1/sync/nodes'),
            headers: _headers(),
            body: jsonEncode({
              'nodeId': nodeId,
              'displayName': displayName,
              'allowedBusinessUnitIds': allowedBusinessUnitIds ?? const [],
            }),
          )
          .timeout(const Duration(seconds: 10)));
      if (res.statusCode == 201 || res.statusCode == 200) {
        return {'success': true, ...jsonDecode(res.body) as Map<String, dynamic>};
      }
      return {'success': false, 'error': _extractError(res, 'Could not register sync node.')};
    } catch (_) {
      return {'success': false, 'error': 'Network error registering sync node.'};
    }
  }

  static Future<bool> revokeSyncNode(String nodeId) async {
    try {
      final res = await _authenticatedRequest(() => http
          .post(Uri.parse('$baseUrl/api/v1/sync/nodes/$nodeId/revoke'), headers: _headers())
          .timeout(const Duration(seconds: 10)));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  // ===========================================================================
  // Phase 3: Cashier Desk, Prepaids, Sales Swap, Close Shift & Reports Center
  // ===========================================================================
  static Future<Map<String, dynamic>> applyBarOrderDiscount({
    required String orderId,
    double? amountTzs,
    double? percent,
    String? itemId,
    required String reason,
    required String pin,
  }) async {
    try {
      final res = await _authenticatedRequest(() => http
          .post(
            Uri.parse('$baseUrl/api/v1/bar/orders/$orderId/discount'),
            headers: _headers(),
            body: jsonEncode({
              if (amountTzs != null) 'amountTzs': amountTzs,
              if (percent != null) 'percent': percent,
              if (itemId != null) 'itemId': itemId,
              'reason': reason.trim(),
              'pin': pin.trim(),
            }),
          )
          .timeout(const Duration(seconds: 15)));
      if (res.statusCode == 200) {
        return {'success': true, ...jsonDecode(res.body) as Map<String, dynamic>};
      }
      return {'success': false, 'error': _extractError(res, 'Could not apply discount.')};
    } catch (_) {
      return {'success': false, 'error': 'Network error applying discount.'};
    }
  }

  static Future<Map<String, dynamic>> receiveSignedBarBill({
    required String businessUnitId,
    required String orderId,
    required double amountTzs,
    required String paymentMethod,
    String? referenceCode,
    required String pin,
    String? requestId,
  }) async {
    try {
      final res = await _authenticatedRequest(() => http
          .post(
            Uri.parse('$baseUrl/api/v1/bar/controls/$businessUnitId/signed-bills/$orderId/receive'),
            headers: _headers(),
            body: jsonEncode({
              'amountTzs': amountTzs,
              'paymentMethod': paymentMethod,
              if (referenceCode != null && referenceCode.trim().isNotEmpty) 'referenceCode': referenceCode.trim(),
              'pin': pin.trim(),
              if (requestId != null) 'requestId': requestId,
            }),
          )
          .timeout(const Duration(seconds: 20)));
      if (res.statusCode == 200) {
        return {'success': true, ...jsonDecode(res.body) as Map<String, dynamic>};
      }
      return {'success': false, 'error': _extractError(res, 'Could not settle signed bill.')};
    } catch (_) {
      return {'success': false, 'error': 'Network error settling signed bill.'};
    }
  }

  static Future<Map<String, dynamic>> getBarPrepaids(String businessUnitId) async {
    try {
      final res = await _authenticatedRequest(() => http
          .get(Uri.parse('$baseUrl/api/v1/bar/prepaids/$businessUnitId'), headers: _headers())
          .timeout(const Duration(seconds: 15)));
      if (res.statusCode == 200) {
        return jsonDecode(res.body) as Map<String, dynamic>;
      }
      return {'error': _extractError(res, 'Could not load prepaid accounts.')};
    } catch (_) {
      return {'error': 'Network error loading prepaids.'};
    }
  }

  static Future<Map<String, dynamic>> createBarPrepaidCustomer({
    required String businessUnitId,
    required String fullName,
    String? phoneNumber,
    double initialDepositTzs = 0,
    String paymentMethod = 'Cash',
    String? memo,
    String? pin,
  }) async {
    try {
      final res = await _authenticatedRequest(() => http
          .post(
            Uri.parse('$baseUrl/api/v1/bar/prepaids/$businessUnitId/customer'),
            headers: _headers(),
            body: jsonEncode({
              'fullName': fullName.trim(),
              if (phoneNumber != null && phoneNumber.trim().isNotEmpty) 'phoneNumber': phoneNumber.trim(),
              'initialDepositTzs': initialDepositTzs,
              'paymentMethod': paymentMethod,
              if (memo != null && memo.trim().isNotEmpty) 'memo': memo.trim(),
              if (pin != null && pin.trim().isNotEmpty) 'pin': pin.trim(),
            }),
          )
          .timeout(const Duration(seconds: 15)));
      if (res.statusCode == 200) {
        return {'success': true, ...jsonDecode(res.body) as Map<String, dynamic>};
      }
      return {'success': false, 'error': _extractError(res, 'Could not create prepaid customer.')};
    } catch (_) {
      return {'success': false, 'error': 'Network error creating prepaid customer.'};
    }
  }

  static Future<Map<String, dynamic>> postBarPrepaidTransaction({
    required String businessUnitId,
    required String accountId,
    required String type,
    required double amountTzs,
    required String paymentMethod,
    String? memo,
    String? orderId,
    required String pin,
  }) async {
    try {
      final res = await _authenticatedRequest(() => http
          .post(
            Uri.parse('$baseUrl/api/v1/bar/prepaids/$businessUnitId/transaction'),
            headers: _headers(),
            body: jsonEncode({
              'accountId': accountId,
              'type': type,
              'amountTzs': amountTzs,
              'paymentMethod': paymentMethod,
              if (memo != null && memo.trim().isNotEmpty) 'memo': memo.trim(),
              if (orderId != null) 'orderId': orderId,
              'pin': pin.trim(),
            }),
          )
          .timeout(const Duration(seconds: 15)));
      if (res.statusCode == 200) {
        return {'success': true, ...jsonDecode(res.body) as Map<String, dynamic>};
      }
      return {'success': false, 'error': _extractError(res, 'Prepaid transaction failed.')};
    } catch (_) {
      return {'success': false, 'error': 'Network error posting prepaid transaction.'};
    }
  }

  static Future<Map<String, dynamic>> getSalesSwapCandidates({
    required String businessUnitId,
    String? stationId,
    DateTime? fromUtc,
    DateTime? toUtc,
    String? fromProductId,
  }) async {
    try {
      final q = <String, String>{
        'businessUnitId': businessUnitId,
        if (stationId != null && stationId.isNotEmpty) 'stationId': stationId,
        if (fromUtc != null) 'fromUtc': fromUtc.toUtc().toIso8601String(),
        if (toUtc != null) 'toUtc': toUtc.toUtc().toIso8601String(),
        if (fromProductId != null && fromProductId.isNotEmpty) 'fromProductId': fromProductId,
      };
      final uri = Uri.parse('$baseUrl/api/v1/bar/stock-sheet/sales-swap-candidates').replace(queryParameters: q);
      final res = await _authenticatedRequest(() => http.get(uri, headers: _headers()).timeout(const Duration(seconds: 20)));
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
      return {'error': _extractError(res, 'Could not load sales for swap.')};
    } catch (_) {
      return {'error': 'Network error loading sales swap candidates.'};
    }
  }

  static Future<Map<String, dynamic>> executeSalesSwap({
    required String businessUnitId,
    String? stationId,
    required List<String> orderItemIds,
    required String fromProductId,
    required String toProductId,
    required String reason,
    required String pin,
  }) async {
    try {
      final res = await _authenticatedRequest(() => http
          .post(
            Uri.parse('$baseUrl/api/v1/bar/stock-sheet/sales-swap'),
            headers: _headers(),
            body: jsonEncode({
              'businessUnitId': businessUnitId,
              if (stationId != null && stationId.isNotEmpty) 'stationId': stationId,
              'orderItemIds': orderItemIds,
              'fromProductId': fromProductId,
              'toProductId': toProductId,
              'reason': reason.trim(),
              'pin': pin.trim(),
            }),
          )
          .timeout(const Duration(seconds: 25)));
      if (res.statusCode == 200) {
        return {'success': true, ...jsonDecode(res.body) as Map<String, dynamic>};
      }
      return {'success': false, 'error': _extractError(res, 'Sales swap failed.')};
    } catch (_) {
      return {'success': false, 'error': 'Network error executing sales swap.'};
    }
  }

  static Future<Map<String, dynamic>> getCashierShiftReconciliation({
    required String businessUnitId,
    DateTime? fromUtc,
    DateTime? toUtc,
  }) async {
    try {
      final q = <String, String>{
        if (fromUtc != null) 'fromUtc': fromUtc.toUtc().toIso8601String(),
        if (toUtc != null) 'toUtc': toUtc.toUtc().toIso8601String(),
      };
      final uri = Uri.parse('$baseUrl/api/v1/bar/controls/$businessUnitId/shift-reconciliation').replace(queryParameters: q.isEmpty ? null : q);
      final res = await _authenticatedRequest(() => http.get(uri, headers: _headers()).timeout(const Duration(seconds: 15)));
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
      return {'error': _extractError(res, 'Could not load shift reconciliation.')};
    } catch (_) {
      return {'error': 'Network error loading shift reconciliation.'};
    }
  }

  static Future<Map<String, dynamic>> closeCashierShift({
    required String businessUnitId,
    required double physicalCashTzs,
    required double cashExpensesTzs,
    String? notes,
    required String pin,
  }) async {
    try {
      final res = await _authenticatedRequest(() => http
          .post(
            Uri.parse('$baseUrl/api/v1/bar/controls/$businessUnitId/close-cashier-shift'),
            headers: _headers(),
            body: jsonEncode({
              'physicalCashTzs': physicalCashTzs,
              'cashExpensesTzs': cashExpensesTzs,
              if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
              'pin': pin.trim(),
            }),
          )
          .timeout(const Duration(seconds: 20)));
      if (res.statusCode == 200) {
        return {'success': true, ...jsonDecode(res.body) as Map<String, dynamic>};
      }
      return {'success': false, 'error': _extractError(res, 'Could not close shift.')};
    } catch (_) {
      return {'success': false, 'error': 'Network error closing shift.'};
    }
  }

  static Future<Map<String, dynamic>> getBarReportsCenter({
    required String businessUnitId,
    DateTime? fromUtc,
    DateTime? toUtc,
    String? stationId,
  }) async {
    try {
      final q = <String, String>{
        if (fromUtc != null) 'fromUtc': fromUtc.toUtc().toIso8601String(),
        if (toUtc != null) 'toUtc': toUtc.toUtc().toIso8601String(),
        if (stationId != null && stationId.isNotEmpty) 'stationId': stationId,
      };
      final uri = Uri.parse('$baseUrl/api/v1/bar/reports-center/$businessUnitId').replace(queryParameters: q.isEmpty ? null : q);
      final res = await _authenticatedRequest(() => http.get(uri, headers: _headers()).timeout(const Duration(seconds: 25)));
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
      return {'error': _extractError(res, 'Could not load reports center.')};
    } catch (_) {
      return {'error': 'Network error loading reports center.'};
    }
  }
}
