import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_core/core/services/bar_offline_till.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const unit = '11111111-1111-1111-1111-111111111111';
  const station = '22222222-2222-2222-2222-222222222222';
  const user = 'waiter-1';
  HttpOverrides? previousOverrides;

  setUp(() {
    previousOverrides = HttpOverrides.current;
    HttpOverrides.global = null;
    ApiService.debugOfficeLanModeOverride = null;
    BarOfflineTill.instance.localMode = false;
    BarOfflineTill.instance.currentUser = user;
    BarOfflineTill.instance.localUnit = unit;
  });

  tearDown(() {
    ApiService.debugOfficeLanModeOverride = null;
    ApiService.baseUrl = ApiService.defaultBaseUrl;
    ApiService.clearAuthToken();
    BarOfflineTill.instance.localMode = false;
    BarOfflineTill.instance.currentUser = null;
    BarOfflineTill.instance.localUnit = null;
    HttpOverrides.global = previousOverrides;
  });

  test('hasStockAllocation ignores empty or invalid allocations', () async {
    FlutterSecureStorage.setMockInitialValues({
      'bar_stock_allocation_$unit': jsonEncode({'allocations': []}),
    });
    expect(await BarOfflineTill.instance.hasStockAllocation(unit), isFalse);

    FlutterSecureStorage.setMockInitialValues({
      'bar_stock_allocation_$unit': 'not-json',
    });
    expect(await BarOfflineTill.instance.hasStockAllocation(unit), isFalse);

    FlutterSecureStorage.setMockInitialValues({
      'bar_stock_allocation_$unit': jsonEncode({
        'allocations': [
          {'productId': 'beer', 'stationId': station, 'units': 5},
        ],
      }),
    });
    expect(await BarOfflineTill.instance.hasStockAllocation(unit), isTrue);
  });

  test('refreshPrepared deletes bar_stock_allocation on 401 response', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    ApiService.baseUrl = 'http://127.0.0.1:${server.port}';
    server.listen((request) async {
      request.response.statusCode = 401;
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode({'error': 'Unauthorized'}));
      await request.response.close();
    });

    try {
      FlutterSecureStorage.setMockInitialValues({
        'bar_till_id': 'test-till',
        'bar_pin_verifier_key': base64Encode(List.filled(32, 3)),
        'bar_prepared_unit_$unit': 'true',
        'bar_stock_allocation_$unit': jsonEncode({
          'allocations': [
            {'productId': 'beer', 'stationId': station, 'units': 2},
          ],
        }),
        'bar_catalog_${unit}_$station': jsonEncode({'workspaceRef': unit}),
        'bar_staff_${unit}_${station}_$user': jsonEncode({
          'name': 'QA Waiter',
          'role': 'WaiterFloorStaff',
          'argon2': true,
          'expiresUtc': DateTime.now().toUtc().add(const Duration(hours: 1)).toIso8601String(),
        }),
      });

      final till = BarOfflineTill();
      await till.refreshPrepared(force: true);

      expect(await till.storage.read(key: 'bar_prepared_unit_$unit'), isNull);
      expect(await till.storage.read(key: 'bar_stock_allocation_$unit'), isNull);
      expect(await till.storage.read(key: 'bar_staff_${unit}_${station}_$user'), isNull);
    } finally {
      await server.close(force: true);
    }
  });

  test('live createBarOrder submits directly to server despite stale allocation and expired grant', () async {
    var orderHits = 0;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    ApiService.baseUrl = 'http://127.0.0.1:${server.port}';
    ApiService.setSessionTokens(accessToken: 'live-token', userId: user);
    server.listen((request) async {
      if (request.uri.path == '/api/v1/bar/orders') {
        orderHits++;
        request.response.statusCode = 201;
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode({'id': 'srv-order-1', 'orderNumber': 'ORD-1'}));
      } else {
        request.response.statusCode = 404;
      }
      await request.response.close();
    });

    try {
      FlutterSecureStorage.setMockInitialValues({
        'bar_till_id': 'test-till',
        'bar_catalog_${unit}_$station': jsonEncode({'workspaceRef': unit}),
        'bar_stock_allocation_$unit': jsonEncode({
          'allocations': [
            {'productId': 'beer', 'stationId': station, 'units': 4},
          ],
        }),
        'bar_staff_${unit}_${station}_$user': jsonEncode({
          'name': 'QA Waiter',
          'role': 'WaiterFloorStaff',
          'expiresUtc': DateTime.now().toUtc().subtract(const Duration(hours: 2)).toIso8601String(),
        }),
      });

      final res = await ApiService.createBarOrder(
        businessUnitId: unit,
        tableOrTabLabel: 'TM-47',
        items: [
          {'barProductId': 'beer', 'quantity': 1, 'saleMode': 'WholeUnit'},
        ],
      );

      expect(res['success'], isTrue);
      expect((res['data'] as Map)['id'], 'srv-order-1');
      expect(orderHits, 1);
      expect(BarOfflineTill.instance.localMode, isFalse);
    } finally {
      await server.close(force: true);
    }
  });

  test('Office LAN mode always routes live createBarOrder to server even with active allocation and grant', () async {
    var orderHits = 0;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    ApiService.baseUrl = 'http://127.0.0.1:${server.port}';
    ApiService.debugOfficeLanModeOverride = true;
    ApiService.setSessionTokens(accessToken: 'lan-token', userId: user);
    server.listen((request) async {
      if (request.uri.path == '/api/v1/bar/orders') {
        orderHits++;
        request.response.statusCode = 201;
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode({'id': 'lan-order-1'}));
      } else {
        request.response.statusCode = 404;
      }
      await request.response.close();
    });

    try {
      FlutterSecureStorage.setMockInitialValues({
        'bar_till_id': 'test-till',
        'bar_catalog_${unit}_$station': jsonEncode({'workspaceRef': unit}),
        'bar_stock_allocation_$unit': jsonEncode({
          'allocations': [
            {'productId': 'beer', 'stationId': station, 'units': 10},
          ],
        }),
        'bar_staff_${unit}_${station}_$user': jsonEncode({
          'name': 'QA Waiter',
          'role': 'WaiterFloorStaff',
          'expiresUtc': DateTime.now().toUtc().add(const Duration(hours: 4)).toIso8601String(),
        }),
      });

      final res = await ApiService.createBarOrder(
        businessUnitId: unit,
        tableOrTabLabel: 'TM-47',
        items: [
          {'barProductId': 'beer', 'quantity': 2, 'saleMode': 'WholeUnit'},
        ],
      );

      expect(res['success'], isTrue);
      expect((res['data'] as Map)['id'], 'lan-order-1');
      expect(orderHits, 1);
    } finally {
      await server.close(force: true);
    }
  });

  test('Office LAN mode recovers from localMode=true when server accepts live order', () async {
    var orderHits = 0;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    ApiService.baseUrl = 'http://127.0.0.1:${server.port}';
    ApiService.debugOfficeLanModeOverride = true;
    ApiService.setSessionTokens(accessToken: 'lan-token', userId: user);
    BarOfflineTill.instance.localMode = true;
    server.listen((request) async {
      if (request.uri.path == '/api/v1/bar/orders') {
        orderHits++;
        request.response.statusCode = 201;
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode({'id': 'lan-recovered-1'}));
      } else {
        request.response.statusCode = 404;
      }
      await request.response.close();
    });

    try {
      FlutterSecureStorage.setMockInitialValues({'bar_till_id': 'test-till'});

      final res = await ApiService.createBarOrder(
        businessUnitId: unit,
        tableOrTabLabel: 'TM-47',
        items: [
          {'barProductId': 'beer', 'quantity': 1, 'saleMode': 'WholeUnit'},
        ],
      );

      expect(res['success'], isTrue);
      expect((res['data'] as Map)['id'], 'lan-recovered-1');
      expect(orderHits, 1);
      expect(BarOfflineTill.instance.localMode, isFalse);
    } finally {
      await server.close(force: true);
    }
  });
}
