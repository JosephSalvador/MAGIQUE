import 'dart:convert';
import 'package:http/http.dart' as http;

class ApiService {
  // Configurable Backend API Base URL
  // Override at build time: flutter build web --dart-define=API_URL=https://magique-api.joberthix.xyz
  // Local dev default: http://localhost:5206 (Android Emulator: http://10.0.2.2:5206)
  static String baseUrl = const String.fromEnvironment(
    'API_URL',
    defaultValue: 'http://localhost:5206',
  );

  static String? _authToken;

  static void setAuthToken(String token) {
    _authToken = token;
  }

  static void clearAuthToken() {
    _authToken = null;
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

  // --- Auth & IAM Endpoints ---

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
      ).timeout(const Duration(seconds: 8));

      final data = jsonDecode(response.body);
      if (response.statusCode == 200) {
        final token = data['token'] ?? data['accessToken'];
        if (token != null) {
          setAuthToken(token.toString());
        }
        return {'success': true, 'data': data};
      } else {
        final msg = data['message'] ?? 'Authentication failed (${response.statusCode})';
        return {'success': false, 'error': msg};
      }
    } catch (e) {
      return {'success': false, 'error': 'Could not connect to authentication server. Verify backend is running on $baseUrl.'};
    }
  }

  static Future<Map<String, dynamic>> register({
    required String fullName,
    required String email,
    String? phoneNumber,
    required String desiredDepartment,
    required String desiredBusinessUnitId,
    required String password,
    required String pin,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/v1/auth/register'),
        headers: _headers(requiresAuth: false),
        body: jsonEncode({
          'fullName': fullName.trim(),
          'email': email.trim(),
          'phoneNumber': phoneNumber?.trim(),
          'desiredDepartment': desiredDepartment.trim(),
          'desiredBusinessUnitId': desiredBusinessUnitId,
          'password': password,
          'pin': pin.trim(),
        }),
      ).timeout(const Duration(seconds: 8));

      final data = jsonDecode(response.body);
      if (response.statusCode == 201 || response.statusCode == 200) {
        return {'success': true, 'data': data};
      } else {
        final msg = data['message'] ?? 'Registration failed (${response.statusCode})';
        return {'success': false, 'error': msg};
      }
    } catch (e) {
      return {'success': false, 'error': 'Could not connect to authentication server. Verify backend is running on $baseUrl.'};
    }
  }

  static Future<List<Map<String, dynamic>>?> fetchUsers({String? status}) async {
    try {
      final queryParam = status != null ? '?status=$status' : '';
      final response = await http.get(
        Uri.parse('$baseUrl/api/v1/users$queryParam'),
        headers: _headers(),
      ).timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final List<dynamic> list = jsonDecode(response.body);
        return list.cast<Map<String, dynamic>>();
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<bool> activateUser({
    required String userId,
    required String officialEmployeeCode,
    required String assignedRole,
    required String department,
    required String businessUnitId,
    required String scope,
    required String officeLocation,
    required String adminPin,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/v1/users/$userId/activate'),
        headers: _headers(),
        body: jsonEncode({
          'officialEmployeeCode': officialEmployeeCode,
          'assignedRole': assignedRole,
          'department': department,
          'businessUnitId': businessUnitId,
          'scope': scope,
          'officeLocation': officeLocation,
          'adminPin': adminPin,
        }),
      ).timeout(const Duration(seconds: 5));

      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> rejectUser({
    required String userId,
    required String reason,
    required String adminPin,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/v1/users/$userId/reject'),
        headers: _headers(),
        body: jsonEncode({
          'reason': reason,
          'adminPin': adminPin,
        }),
      ).timeout(const Duration(seconds: 5));

      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> unlockUser({
    required String userId,
    required String adminPin,
    required String reason,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/v1/users/$userId/unlock'),
        headers: _headers(),
        body: jsonEncode({
          'adminPin': adminPin,
          'reason': reason,
        }),
      ).timeout(const Duration(seconds: 5));

      return response.statusCode == 200;
    } catch (_) {
      return false;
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

      final response = await http.get(uri, headers: _headers())
          .timeout(const Duration(seconds: 5));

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
    required String trackingType, // "Serialized" or "BulkQuantity"
    int assetClass = 0,
    double salvageValueTzs = 0.0,
    int usefulLifeMonths = 36,
    int depreciationMethod = 1,
    Map<String, dynamic> classAttributes = const {},
    int totalQuantity = 1,
    String? storageLocationNote,
    String? customShortTag,
    String? conditionNotes,
  }) async {
    try {
      final response = await http.post(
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
          'assetClass': assetClass,
          'salvageValueTzs': salvageValueTzs,
          'usefulLifeMonths': usefulLifeMonths,
          'depreciationMethod': depreciationMethod,
          'classAttributesJson': jsonEncode(classAttributes),
          'totalQuantity': totalQuantity,
          'storageLocationNote': storageLocationNote,
          'customShortTag': customShortTag,
          'conditionNotes': conditionNotes,
        }),
      ).timeout(const Duration(seconds: 5));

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
    required int purpose, // 0 = GigOrProject, 1 = PersonalWorkTool, 2 = FacilityArea
    String? projectName,
    int quantity = 1,
    String? dispatchNotes,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/v1/assets/dispatch'),
        headers: _headers(),
        body: jsonEncode({
          'assetTagOrCode': assetTagOrCode,
          'custodianUserId': custodianUserId,
          'purpose': purpose,
          'projectName': projectName,
          'quantity': quantity,
          'dispatchNotes': dispatchNotes,
        }),
      ).timeout(const Duration(seconds: 5));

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
      final response = await http.post(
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
      ).timeout(const Duration(seconds: 5));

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
      final response = await http.post(
        Uri.parse('$baseUrl/api/v1/assets/$tagOrCode/settle-repair'),
        headers: _headers(),
        body: jsonEncode({
          'actualRepairCostTzs': actualRepairCostTzs,
          'invoiceRef': invoiceRef,
          'notes': notes,
        }),
      ).timeout(const Duration(seconds: 5));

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
      final response = await http.get(
        Uri.parse('$baseUrl/api/v1/assets/lookup/$query'),
        headers: _headers(),
      ).timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      }
      return null;
    } catch (_) {
      return null;
    }
  }
}
