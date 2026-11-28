import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:magique_business_os/core/services/local_first_storage_service.dart';
import 'package:magique_business_os/core/services/offline_sync_queue.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await LocalFirstStorageService.initialize();
  });

  group('LocalFirstStorageService Tests', () {
    test('saveList and loadList correctly persist and retrieve data', () async {
      final sampleAssets = [
        {
          'id': 'asset-001',
          'code': 'MQ-001',
          'name': 'Sony FX6 Cinema Camera',
          'category': 'Camera',
          'status': 'Available',
          'valueTzs': 12500000.0,
        },
        {
          'id': 'asset-002',
          'code': 'MQ-002',
          'name': 'Sennheiser Wireless Mic',
          'category': 'Audio',
          'status': 'In Use',
          'valueTzs': 1800000.0,
        },
      ];

      await LocalFirstStorageService.saveList(LocalFirstStorageService.keyAssets, sampleAssets);
      final loaded = await LocalFirstStorageService.loadList(LocalFirstStorageService.keyAssets);

      expect(loaded, isNotNull);
      expect(loaded!.length, 2);
      expect(loaded[0]['id'], 'asset-001');
      expect(loaded[0]['name'], 'Sony FX6 Cinema Camera');
      expect(loaded[1]['code'], 'MQ-002');
    });

    test('loadList returns null for non-existent key', () async {
      final loaded = await LocalFirstStorageService.loadList('non_existent_key');
      expect(loaded, isNull);
    });

    test('saveAuthSession, loadAuthSession, and clearAuthSession work reliably', () async {
      await LocalFirstStorageService.saveAuthSession(
        accessToken: 'jwt_mock_token_123',
        refreshToken: 'refresh_mock_456',
        userId: 'user-789',
        userProfile: {'name': 'Joseph Mutayoba', 'role': 'ManagingDirector'},
      );

      final session = await LocalFirstStorageService.loadAuthSession();
      expect(session, isNotNull);
      expect(session!['accessToken'], 'jwt_mock_token_123');
      expect(session['userId'], 'user-789');
      expect(session['userProfile']['name'], 'Joseph Mutayoba');

      await LocalFirstStorageService.clearAuthSession();
      final cleared = await LocalFirstStorageService.loadAuthSession();
      expect(cleared, isNull);
    });

    test('saveOutboxQueue and loadOutboxQueue preserve offline operations', () async {
      final sampleQueue = [
        {
          'id': 'op-001',
          'type': 'dispatch',
          'payload': {
            'assetTagOrCode': 'MQ-001',
            'custodianUserId': 'user-123',
            'purpose': 0,
            'quantity': 1,
          },
          'timestamp': DateTime.now().toIso8601String(),
          'retryAttempts': 0,
        },
      ];

      await LocalFirstStorageService.saveOutboxQueue(sampleQueue);
      final retrieved = await LocalFirstStorageService.loadOutboxQueue();

      expect(retrieved.length, 1);
      expect(retrieved[0]['id'], 'op-001');
      expect(retrieved[0]['type'], 'dispatch');
      expect(retrieved[0]['payload']['assetTagOrCode'], 'MQ-001');
    });

    test('saveLastSyncTime persists timestamp', () async {
      final now = DateTime(2026, 11, 28, 18, 0, 0);
      await LocalFirstStorageService.saveLastSyncTime(now);

      final loaded = await LocalFirstStorageService.loadLastSyncTime();
      expect(loaded, isNotNull);
      expect(loaded!.year, 2026);
      expect(loaded.month, 11);
      expect(loaded.day, 28);
    });
  });

  group('OfflineSyncQueue Unit Tests', () {
    test('enqueue creates operation with proper type and payload', () {
      final queue = OfflineSyncQueue();
      final initialCount = queue.pendingCount;

      queue.enqueue(OfflineActionType.dispatch, {
        'assetTagOrCode': 'MQ-CBL-05',
        'custodianUserId': 'cust-01',
        'purpose': 1,
        'quantity': 5,
      });

      expect(queue.pendingCount, initialCount + 1);
      final lastOp = queue.pendingOperations.last;
      expect(lastOp.type, OfflineActionType.dispatch);
      expect(lastOp.payload['assetTagOrCode'], 'MQ-CBL-05');
      expect(lastOp.payload['quantity'], 5);
    });
  });
}
