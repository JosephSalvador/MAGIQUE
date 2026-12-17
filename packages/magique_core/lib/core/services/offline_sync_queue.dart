// Magique Local-First Resilient Outbox Sync Queue
// Persistent local buffer on disk for truck dispatches, check-ins, bar orders, & asset requisitions
// Works 100% offline in zero-connectivity environments, syncing automatically once online.

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'api_service.dart';
import 'local_first_storage_service.dart';

enum OfflineActionType {
  dispatch,
  checkin,
  quickRegister,
  transferBarStock,
  createAssetRequest,
  settleRepair,
  barOfflineCashOrder,
  barOfflineCashCollect,
  barOfflineTicketIssue,
}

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

  /// Loads persisted offline outbox from disk and starts periodic sync background timer
  Future<void> initializeAutoSync() async {
    await _loadFromDisk();

    _autoSyncTimer?.cancel();
    _autoSyncTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (_queue.isNotEmpty && !_isSyncing && ApiService.hasActiveSession) {
        processSyncQueue();
      }
    });

    if (_queue.isNotEmpty && ApiService.hasActiveSession) {
      processSyncQueue();
    }
  }

  Future<void> _loadFromDisk() async {
    try {
      final serialized = await LocalFirstStorageService.loadOutboxQueue();
      if (serialized.isNotEmpty) {
        _queue.clear();
        for (final item in serialized) {
          try {
            _queue.add(QueuedOfflineOperation.fromJson(item));
          } catch (_) {}
        }
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> _persistToDisk() async {
    try {
      final serialized = _queue.map((op) => op.toJson()).toList();
      await LocalFirstStorageService.saveOutboxQueue(serialized);
    } catch (_) {}
  }

  /// Buffers an operation to disk. Executes immediately on local state and queues for backend sync.
  void enqueue(OfflineActionType type, Map<String, dynamic> payload) {
    if (type == OfflineActionType.barOfflineCashOrder ||
        type == OfflineActionType.barOfflineCashCollect ||
        type == OfflineActionType.barOfflineTicketIssue) {
      throw StateError('Bar transactions require the secure offline till journal.');
    }
    final op = QueuedOfflineOperation(
      id: 'queue-${DateTime.now().millisecondsSinceEpoch}-${_queue.length}',
      type: type,
      payload: payload,
      timestamp: DateTime.now(),
    );
    _queue.add(op);
    _persistToDisk();
    notifyListeners();

    // If online, attempt immediate sync in the background
    if (ApiService.hasActiveSession && !_isSyncing) {
      processSyncQueue();
    }
  }

  /// Flushes all pending offline transactions to the live PostgreSQL backend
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
              quantity: (op.payload['quantity'] as int?) ?? 1,
              dispatchNotes: op.payload['dispatchNotes'] as String?,
            );
            success = res != null;
            break;

          case OfflineActionType.checkin:
            final res = await ApiService.checkInAsset(
              assetTagOrCode: op.payload['assetTagOrCode'] as String,
              storeKeeperUserId: (op.payload['storeKeeperUserId'] as String?) ?? '11111111-1111-1111-1111-111111111111',
              quantityReturned: (op.payload['quantityReturned'] as int?) ?? 1,
              isDamaged: (op.payload['isDamaged'] as bool?) ?? false,
              damageNotes: op.payload['damageNotes'] as String?,
              estimatedCostTzs: (op.payload['estimatedCostTzs'] as num?)?.toDouble() ?? 0,
            );
            success = res != null;
            break;

          case OfflineActionType.quickRegister:
            final res = await ApiService.quickRegisterAsset(
              businessUnitId: op.payload['businessUnitId']?.toString() ?? '11111111-1111-1111-1111-111111111111',
              name: op.payload['name'] as String,
              serialNumber: op.payload['serialNumber'] as String?,
              category: op.payload['category'] as String,
              valueTzs: (op.payload['valueTzs'] as num?)?.toDouble() ?? 0.0,
              officeLocation: op.payload['officeLocation']?.toString() ?? 'Masaki Creative Hub',
              trackingType: op.payload['trackingType']?.toString() ?? 'serialized',
              storageLocationNote: op.payload['location']?.toString(),
            );
            success = res != null;
            break;

          case OfflineActionType.transferBarStock:
            final res = await ApiService.transferBarStock(
              barProductId: op.payload['barProductId'] as String,
              units: (op.payload['units'] as int?) ?? 1,
              pin: op.payload['pin'] as String?,
            );
            success = res;
            break;

          case OfflineActionType.createAssetRequest:
            final sDate = op.payload['startDate'] != null
                ? DateTime.tryParse(op.payload['startDate'] as String) ?? DateTime.now()
                : DateTime.now();
            final eDate = op.payload['endDate'] != null
                ? DateTime.tryParse(op.payload['endDate'] as String) ?? DateTime.now().add(const Duration(days: 1))
                : DateTime.now().add(const Duration(days: 1));
            final res = await ApiService.createAssetRequest(
              assetId: op.payload['assetId'] as String,
              requesterUserId: op.payload['requesterUserId'] as String?,
              startDate: sDate,
              endDate: eDate,
              businessPurpose: (op.payload['businessPurpose'] as String?) ?? 'Official Requisition',
            );
            success = res != null;
            break;

          case OfflineActionType.settleRepair:
            final res = await ApiService.settleRepairInvoice(
              tagOrCode: op.payload['tagOrCode'] as String,
              actualRepairCostTzs: (op.payload['actualRepairCostTzs'] as num?)?.toDouble() ??
                  (op.payload['settledCostTzs'] as num?)?.toDouble() ??
                  0.0,
              invoiceRef: (op.payload['invoiceRef'] as String?) ?? 'INV-OFFLINE-${op.id}',
              notes: op.payload['notes'] as String?,
            );
            success = res != null;
            break;

          case OfflineActionType.barOfflineCashOrder:
          case OfflineActionType.barOfflineCashCollect:
          case OfflineActionType.barOfflineTicketIssue:
            final unitId = op.payload['businessUnitId'] as String? ?? '';
            if (unitId.isEmpty) {
              success = false;
              break;
            }
            final opName = op.type == OfflineActionType.barOfflineCashOrder
                ? 'CashOrder'
                : op.type == OfflineActionType.barOfflineCashCollect
                    ? 'CashCollect'
                    : 'TicketIssue';
            final syncRes = await ApiService.syncOfflineBarTransactions(unitId, [
              {
                'clientTransactionId': op.payload['clientTransactionId'] ?? op.id,
                'deviceId': op.payload['deviceId'] ?? 'OFFLINE-TILL',
                if (op.payload['stationId'] != null) 'stationId': op.payload['stationId'],
                'operationType': opName,
                'clientTimestampUtc': op.timestamp.toUtc().toIso8601String(),
                if (op.payload['venueTableId'] != null) 'venueTableId': op.payload['venueTableId'],
                if (op.payload['tableOrTabLabel'] != null) 'tableOrTabLabel': op.payload['tableOrTabLabel'],
                if (op.payload['items'] != null) 'items': op.payload['items'],
                if (op.payload['orderId'] != null) 'orderId': op.payload['orderId'],
                if (op.payload['amountTzs'] != null) 'amountTzs': op.payload['amountTzs'],
                if (op.payload['ticketId'] != null) 'ticketId': op.payload['ticketId'],
              }
            ]);
            if (syncRes['success'] == true) {
              final results = (syncRes['results'] as List?) ?? const [];
              final first = results.isNotEmpty ? results.first as Map<String, dynamic> : null;
              final status = first?['status']?.toString();
              success = status == 'Applied' || status == 'AlreadySynced';
              if (!success && first?['errorMessage'] != null) {
                op.lastError = first!['errorMessage'].toString();
              }
            }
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
    await _persistToDisk();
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
