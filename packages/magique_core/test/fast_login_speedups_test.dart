import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_core/core/services/local_first_storage_service.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  HttpOverrides? previousOverrides;

  setUp(() {
    previousOverrides = HttpOverrides.current;
    HttpOverrides.global = null;
    ApiService.clearAuthToken();
    ApiService.resetHttpClient();
  });

  tearDown(() {
    ApiService.baseUrl = ApiService.defaultBaseUrl;
    ApiService.clearAuthToken();
    ApiService.resetHttpClient();
    HttpOverrides.global = previousOverrides;
  });

  test('purgeLegacyWorkspaceBlobs removes only bar_workspace keys', () async {
    SharedPreferences.setMockInitialValues({
      'desktop_821up4l_5443_bar_workspace_abc': '[{"big":true}]',
      'api_magiquegroup_com_bar_workspace_xyz': '[{"big":true}]',
      LocalFirstStorageService.keyPosTerminalConfig: '{"provisioned":true}',
      LocalFirstStorageService.keyPosStaffUsageCounts: '{"u1":5}',
    });
    await LocalFirstStorageService.initialize();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey('desktop_821up4l_5443_bar_workspace_abc'), isFalse);
    expect(prefs.containsKey('api_magiquegroup_com_bar_workspace_xyz'), isFalse);
    expect(prefs.getString(LocalFirstStorageService.keyPosTerminalConfig), '{"provisioned":true}');
    expect(prefs.getString(LocalFirstStorageService.keyPosStaffUsageCounts), '{"u1":5}');
  });

  test('terminalQuickPinLogin handles 200 OK and 409 Conflict cleanly', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    ApiService.baseUrl = 'http://127.0.0.1:${server.port}';
    server.listen((request) async {
      final body = jsonDecode(await utf8.decoder.bind(request).join()) as Map<String, dynamic>;
      request.response.headers.contentType = ContentType.json;
      if (body['pin'] == '1234') {
        request.response.statusCode = 200;
        request.response.write(jsonEncode({
          'token': 'quick-jwt',
          'refreshToken': 'quick-refresh',
          'user': {'id': 'u-1', 'employeeCode': 'EMP-01', 'role': 'WaiterFloorStaff'},
        }));
      } else {
        request.response.statusCode = 409;
        request.response.write(jsonEncode({
          'code': 'AMBIGUOUS_PIN',
          'message': 'PIN inafanana na ya mfanyakazi mwingine. Gusa jina lako kushoto kwanza.',
        }));
      }
      await request.response.close();
    });

    try {
      final ok = await ApiService.terminalQuickPinLogin(
        pin: '1234',
        terminalBusinessUnitId: '11111111-1111-1111-1111-111111111111',
      );
      expect(ok['success'], isTrue);
      expect(ApiService.hasActiveSession, isTrue);

      final dup = await ApiService.terminalQuickPinLogin(
        pin: '5555',
        terminalBusinessUnitId: '11111111-1111-1111-1111-111111111111',
      );
      expect(dup['success'], isFalse);
      expect(dup['ambiguous'], isTrue);
    } finally {
      await server.close(force: true);
    }
  });

  test('AppState in isPosMode skips ERP asset/invoice/audit storm on login', () async {
    final hitPaths = <String>[];
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    ApiService.baseUrl = 'http://127.0.0.1:${server.port}';
    ApiService.setSessionTokens(accessToken: 'pos-jwt', userId: 'u-pos');
    server.listen((request) async {
      hitPaths.add(request.uri.path);
      request.response.statusCode = 200;
      request.response.headers.contentType = ContentType.json;
      request.response.write('[]');
      await request.response.close();
    });

    try {
      SharedPreferences.setMockInitialValues({});
      await LocalFirstStorageService.initialize();
      final state = AppState()..isPosMode = true;
      state.loginWithUserData({
        'id': 'u-pos',
        'role': 'WaiterFloorStaff',
        'fullName': 'QA Waiter',
        'accountStatus': 'Active',
        'authorizedModules': ['BarInventory'],
        'businessUnitId': '11111111-1111-1111-1111-111111111111',
      });
      await Future<void>.delayed(const Duration(milliseconds: 250));
      state.dispose();

      expect(hitPaths, isNot(contains('/api/v1/assets')));
      expect(hitPaths, isNot(contains('/api/v1/invoices')));
      expect(hitPaths, isNot(contains('/api/v1/audit-logs')));
      expect(hitPaths, isNot(contains('/api/v1/asset-requests')));
    } finally {
      await server.close(force: true);
    }
  });
}
