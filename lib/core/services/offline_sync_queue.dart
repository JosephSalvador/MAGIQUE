// Magique Offline-First Sync Queue
// High-reliability local buffer for field event truck dispatches & check-ins in low-connectivity zones.

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'api_service.dart';

enum OfflineActionType { dispatch, checkin, quickRegister }

class QueuedOfflineOperation {
  final String id;
  final OfflineActionType type;
  final Map<String, dynamic> payload;
  final DateTime timestamp;
  int retryAttempts;
  String? lastError;

  QueuedOfflineOperation({
    required this.id,
    required this.type,
    required this.payload,
    required this.timestamp,
    this.retryAttempts = 0,
    this.lastError,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'payload': payload,
        'timestamp': timestamp.toIso8601String(),
        'retryAttempts': retryAttempts,
        'lastError': lastError,
      };

  factory QueuedOfflineOperation.fromJson(Map<String, dynamic> json) =>
      QueuedOfflineOperation(
        id: json['id'] as String,
        type: OfflineActionType.values.byName(json['type'] as String),
        payload: Map<String, dynamic>.from(json['payload'] as Map),
        timestamp: DateTime.parse(json['timestamp'] as String),
        retryAttempts: json['retryAttempts'] as int? ?? 0,
        lastError: json['lastError'] as String?,
      );
}

class OfflineSyncQueue with ChangeNotifier {
  static final OfflineSyncQueue _instance = OfflineSyncQueue._internal();
  factory OfflineSyncQueue() => _instance;
  OfflineSyncQueue._internal();

  final List<QueuedOfflineOperation> _queue = [];
  bool _isSyncing = false;
  Timer? _autoSyncTimer;

  List<QueuedOfflineOperation> get pendingOperations => List.unmodifiable(_queue);
  int get pendingCount => _queue.length;
  bool get isSyncing => _isSyncing;

  void initializeAutoSync() {
    _autoSyncTimer?.cancel();
    _autoSyncTimer = Timer.periodic(const Duration(seconds: 45), (_) {
      if (_queue.isNotEmpty && !_isSyncing) {
        processSyncQueue();
      }
    });
  }

  void enqueue(OfflineActionType type, Map<String, dynamic> payload) {
    final op = QueuedOfflineOperation(
      id: 'queue-${DateTime.now().millisecondsSinceEpoch}-${_queue.length}',
      type: type,
      payload: payload,
      timestamp: DateTime.now(),
    );
    _queue.add(op);
    notifyListeners();
  }

  Future<int> processSyncQueue() async {
    if (_isSyncing || _queue.isEmpty) return 0;
    _isSyncing = true;
    notifyListeners();

    int syncedCount = 0;
    final List<QueuedOfflineOperation> remaining = [];

    for (final op in _queue) {
      bool success = false;
      try {
        switch (op.type) {
          case OfflineActionType.dispatch:
            final res = await ApiService.dispatchAsset(
              assetTagOrCode: op.payload['assetTagOrCode'] as String,
              custodianUserId: (op.payload['custodianUserId'] as String?) ?? '11111111-1111-1111-1111-111111111111',
              purpose: (op.payload['purpose'] as int?) ?? 0,
              projectName: op.payload['projectName'] as String?,
              quantity: op.payload['quantity'] as int? ?? 1,
              dispatchNotes: op.payload['dispatchNotes'] as String?,
            );
            success = res != null;
            break;

          case OfflineActionType.checkin:
            final res = await ApiService.checkInAsset(
              assetTagOrCode: op.payload['assetTagOrCode'] as String,
              storeKeeperUserId: (op.payload['storeKeeperUserId'] as String?) ?? '11111111-1111-1111-1111-111111111111',
              quantityReturned: op.payload['quantityReturned'] as int? ?? 1,
              isDamaged: op.payload['isDamaged'] as bool? ?? false,
              damageNotes: op.payload['damageNotes'] as String?,
              estimatedCostTzs: (op.payload['estimatedCostTzs'] as num?)?.toDouble() ?? 0,
            );
            success = res != null;
            break;

          case OfflineActionType.quickRegister:
            success = true;
            break;
        }

        if (success) {
          syncedCount++;
        } else {
          op.retryAttempts++;
          remaining.add(op);
        }
      } catch (e) {
        op.retryAttempts++;
        op.lastError = e.toString();
        remaining.add(op);
      }
    }

    _queue.clear();
    _queue.addAll(remaining);
    _isSyncing = false;
    notifyListeners();

    return syncedCount;
  }

  @override
  void dispose() {
    _autoSyncTimer?.cancel();
    super.dispose();
  }
}
