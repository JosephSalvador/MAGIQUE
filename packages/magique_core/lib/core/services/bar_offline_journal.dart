import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Encrypted device-local storage. The platform keychain protects the journal
/// at rest. This class does not authorize sales or release tickets.
abstract interface class BarJournalStorage {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
}

class SecureBarJournalStorage implements BarJournalStorage {
  final FlutterSecureStorage storage;
  const SecureBarJournalStorage([this.storage = const FlutterSecureStorage()]);
  @override
  Future<String?> read(String key) => storage.read(key: key);
  @override
  Future<void> write(String key, String value) => storage.write(key: key, value: value);
}

class BarJournalEntry {
  final String id;
  final String grant;
  final String operation;
  final DateTime occurredUtc;
  final Map<String, dynamic> payload;
  final bool acknowledged;
  const BarJournalEntry({
    required this.id,
    required this.grant,
    required this.operation,
    required this.occurredUtc,
    required this.payload,
    this.acknowledged = false,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'grant': grant,
    'operation': operation,
    'occurredUtc': occurredUtc.toIso8601String(),
    'payload': payload,
    'acknowledged': acknowledged,
  };

  factory BarJournalEntry.fromJson(Map<String, dynamic> json) => BarJournalEntry(
    id: json['id'] as String,
    grant: json['grant'] as String,
    operation: json['operation'] as String,
    occurredUtc: DateTime.parse(json['occurredUtc'] as String).toUtc(),
    payload: Map<String, dynamic>.from(json['payload'] as Map),
    acknowledged: json['acknowledged'] == true,
  );
}

/// Serializes writes within a single till process. Entries are retained after
/// acknowledgement for local recovery. A corrupt journal fails closed.
class BarOfflineJournal {
  final BarJournalStorage storage;
  final String tillId;
  Future<void> _tail = Future.value();

  BarOfflineJournal(this.storage, this.tillId) {
    if (tillId.isEmpty || !RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(tillId)) {
      throw ArgumentError('Invalid till identifier');
    }
  }

  String get _key => 'bar_journal_v1_$tillId';

  Future<T> _exclusive<T>(Future<T> Function() action) {
    final result = _tail.then((_) => action());
    _tail = result.then((_) {}, onError: (Object _) {});
    return result;
  }

  Future<List<BarJournalEntry>> _read() async {
    final raw = await storage.read(_key);
    if (raw == null) return [];
    final envelope = jsonDecode(raw) as Map<String, dynamic>;
    final body = envelope['body'] as String;
    if (sha256.convert(utf8.encode(body)).toString() != envelope['checksum']) {
      throw StateError('Journal integrity check failed. Contact a manager.');
    }
    return (jsonDecode(body) as List)
        .map((e) => BarJournalEntry.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<void> _write(List<BarJournalEntry> entries) async {
    final body = jsonEncode(entries.map((e) => e.toJson()).toList());
    final value = jsonEncode({'body': body, 'checksum': sha256.convert(utf8.encode(body)).toString()});
    await storage.write(_key, value);
    if (await storage.read(_key) != value) {
      throw StateError('Journal write could not be verified.');
    }
  }

  Future<List<BarJournalEntry>> pending() => _exclusive(() async =>
      (await _read()).where((e) => !e.acknowledged).toList());

  Future<List<BarJournalEntry>> entries() => _exclusive(_read);

  Future<BarJournalEntry> append({
    required String verifiedGrant,
    required String operation,
    required Map<String, dynamic> payload,
    String? clientId,
  }) => _exclusive(() async {
    if (verifiedGrant.isEmpty || !const {'CashOrder', 'TabOrder', 'OrderPayment', 'TicketPhase', 'CashCollect', 'CashSubmit', 'CashConfirm', 'TicketIssue', 'CashierCommand'}.contains(operation)) {
      throw ArgumentError('A verified grant and supported operation are required.');
    }
    // Reject credentials even in nested data. Grants are short-lived signed
    // authorizations supplied by the server, never employee PINs.
    void check(dynamic value) {
      if (value is Map) {
        for (final entry in value.entries) {
          if (RegExp(r'pin|password|secret', caseSensitive: false).hasMatch(entry.key.toString())) {
            throw ArgumentError('Credentials cannot be journaled.');
          }
          check(entry.value);
        }
      } else if (value is List) {
        for (final child in value) { check(child); }
      }
    }
    check(payload);
    final bytes = List<int>.generate(16, (_) => Random.secure().nextInt(256));
    final id = clientId ?? bytes.map((n) => n.toRadixString(16).padLeft(2, '0')).join();
    if (!RegExp(r'^[a-f0-9]{32}$').hasMatch(id)) throw ArgumentError('Invalid client ID');
    final entry = BarJournalEntry(id: id, grant: verifiedGrant, operation: operation,
        occurredUtc: DateTime.now().toUtc(), payload: Map<String, dynamic>.from(jsonDecode(jsonEncode(payload)) as Map));
    final entries = await _read();
    if (entries.any((e) => e.id == id)) throw StateError('Duplicate client ID');
    entries.add(entry);
    await _write(entries);
    return entry;
  });

  /// Call only after the server acknowledges this exact transaction.
  Future<void> acknowledge(String id) => _exclusive(() async {
    final entries = await _read();
    final index = entries.indexWhere((e) => e.id == id);
    if (index < 0) throw StateError('Unknown journal transaction.');
    final e = entries[index];
    entries[index] = BarJournalEntry(id: e.id, grant: e.grant, operation: e.operation,
        occurredUtc: e.occurredUtc, payload: e.payload, acknowledged: true);
    await _write(entries);
  });
}
