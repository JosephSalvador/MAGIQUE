import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:pointycastle/export.dart' show Argon2BytesGenerator, Argon2Parameters;

import 'api_service.dart';
import 'bar_offline_journal.dart';

// Run the same Argon2id parameters as the server away from the UI thread.
Uint8List deriveBarPinHash(Map<String, String> input) {
  final generator = Argon2BytesGenerator()
    ..init(Argon2Parameters(Argon2Parameters.ARGON2_id,
      Uint8List.fromList(base64Decode(input['salt']!)), desiredKeyLength: 32,
      iterations: 3, memory: 65536, lanes: 1));
  final pin = Uint8List.fromList(utf8.encode(input['pin']!));
  final output = Uint8List(32);
  generator.deriveKey(pin, 0, output, 0);
  pin.fillRange(0, pin.length, 0);
  return output;
}

/// A designated native till. Enrollment requires a live authenticated
/// employee session and a successful server-side PIN check.
class BarOfflineTill {
  final FlutterSecureStorage storage;
  BarOfflineTill({this.storage = const FlutterSecureStorage()});
  static final instance = BarOfflineTill();
  Future<void> _tail = Future.value();
  Future<BarOfflineJournal>? _journal;

  Future<BarOfflineJournal> journal() =>
      _journal ??= deviceId().then((id) => BarOfflineJournal(SecureBarJournalStorage(storage), id));

  Future<T> _serial<T>(Future<T> Function() work) {
    final result = _tail.then((_) => work());
    _tail = result.then((_) {}, onError: (Object _) {});
    return result;
  }

  void _native() {
    if (kIsWeb) throw UnsupportedError('Use a designated native till.');
  }

  String _random() => base64UrlEncode(List<int>.generate(32, (_) => Random.secure().nextInt(256)));

  String _loginKey(String employeeId) => 'bar_login_${sha256.convert(utf8.encode('${ApiService.baseUrl}:$employeeId'))}';

  Future<void> cacheLoginProfile(String employeeId, Map<String, dynamic> user) async {
    if (kIsWeb || user['id'] == null) return;
    const fields = {'id', 'role', 'fullName', 'initials', 'email', 'department',
      'authorizedModules', 'accountStatus', 'scope', 'businessUnitId', 'businessUnitName',
      'officeLocation', 'roleTitle'};
    await storage.write(key: _loginKey(employeeId),
      value: jsonEncode({for (final key in fields) if (user.containsKey(key)) key: user[key]}));
  }

  Future<Map<String, dynamic>?> offlineLogin(String employeeId, String pin) async {
    if (kIsWeb) return null;
    final raw = await storage.read(key: _loginKey(employeeId));
    if (raw == null) return null;
    final user = jsonDecode(raw) as Map<String, dynamic>;
    final userId = user['id'].toString();
    for (final till in await contexts()) {
      final unit = till['unit'] as String, station = till['station'] as String;
      if (!(await staff(unit, station)).contains(userId)) continue;
      await authenticate(unit, station, userId, pin);
      final profile = jsonDecode((await storage.read(key: 'bar_staff_${unit}_${station}_$userId'))!) as Map<String, dynamic>;
      return {...user, 'role': profile['role'], 'businessUnitId': unit, 'scope': 'BusinessUnit',
        'additionalBusinessUnitIds': <String>[], 'pinResetDue': false, 'hasPin': true};
    }
    return null;
  }

  Future<String> deviceId() => _serial(() async {
    _native();
    var id = await storage.read(key: 'bar_till_id');
    if (id == null) {
      id = _random().replaceAll('=', '');
      await storage.write(key: 'bar_till_id', value: id);
    }
    return id;
  });

  String _verifier(String pepper, String user, String pin) =>
      Hmac(sha256, utf8.encode(pepper)).convert(utf8.encode('$user:$pin')).toString();

  Future<Map<String, dynamic>> enroll(String unit, String station, String pin) async {
    _native();
    final device = await deviceId();
    final response = await ApiService.barOfflinePost('offline-grant/$unit',
        {'stationId': station, 'deviceId': device, 'pin': pin});
    if (response['grant'] is! String) throw StateError(response['error']?.toString() ?? 'Enrollment failed.');
    final workspace = await ApiService.fetchBarWorkspace(businessUnitId: unit);
    if (workspace == null) throw StateError('Could not download till catalog.');
    final user = response['userId'] as String;
    await _serial(() async {
      final pepper = _random();
      await storage.write(key: 'bar_staff_${unit}_${station}_$user', value: jsonEncode({
        ...response, 'pepper': pepper, 'verifier': _verifier(pepper, user, pin),
        'failures': 0, 'lockedUntil': 0,
      }));
      await storage.write(key: 'bar_catalog_${unit}_$station', value: jsonEncode(workspace));
    });
    return response;
  }

  Future<List<Map<String, dynamic>>> contexts() async {
    _native();
    final keys = (await storage.readAll()).keys.where((k) => k.startsWith('bar_catalog_'));
    return keys.map((key) {
      final parts = key.substring('bar_catalog_'.length).split('_');
      return <String, dynamic>{'unit': parts[0], 'station': parts[1]};
    }).toList();
  }

  Future<Map<String, dynamic>> catalog(String unit, String station) async =>
      jsonDecode(await storage.read(key: 'bar_catalog_${unit}_$station') ?? '{}') as Map<String, dynamic>;

  final Map<String, String> _catalogHashes = {};

  /// Provision eligible staff together and download the terminal workspace.
  Future<Map<String, dynamic>> prepareOffline(String unit, String pin) async {
    _native();
    if (!ApiService.hasActiveSession) throw StateError('Sign in online first.');
    final workspace = await ApiService.fetchBarWorkspace(businessUnitId: unit);
    if (workspace == null) throw StateError('Could not download the workspace.');
    final device = await deviceId();
    var verifierKey = await storage.read(key: 'bar_pin_verifier_key');
    if (verifierKey == null) {
      verifierKey = base64Encode(List<int>.generate(32, (_) => Random.secure().nextInt(256)));
      await storage.write(key: 'bar_pin_verifier_key', value: verifierKey);
    }
    final response = await ApiService.barOfflinePost('offline-prepare/$unit',
      {'deviceId': device, 'verifierKey': verifierKey, 'pin': pin});
    final station = response['stationId'] as String?;
    final profiles = response['profiles'] as List?;
    if (station == null || profiles == null) {
      throw StateError(response['error']?.toString() ?? 'Offline preparation failed.');
    }
    final users = <String>{};
    final byStation = <String, Set<String>>{station: <String>{}};
    for (final item in profiles) {
      final profile = Map<String, dynamic>.from(item as Map);
      final user = profile['userId'] as String;
      final destination = profile['stationId'] as String;
      users.add(user);
      (byStation[destination] ??= <String>{}).add(user);
      await storage.write(key: 'bar_staff_${unit}_${destination}_$user',
        value: jsonEncode({...profile, 'argon2': true, 'failures': 0, 'lockedUntil': 0}));
      await cacheLoginProfile(user, {
        'id': user, 'role': profile['role'], 'fullName': profile['name'],
        'initials': profile['initials'], 'email': profile['email'],
        'department': profile['department'], 'accountStatus': 'Active',
        'scope': 'BusinessUnit', 'businessUnitId': unit,
      });
    }
    final existing = (await contexts()).where((c) => c['unit'] == unit);
    for (final context in existing) {
      byStation.putIfAbsent(context['station'] as String, () => <String>{});
    }
    for (final entry in byStation.entries) {
      for (final user in await staff(unit, entry.key)) {
        if (entry.value.contains(user)) continue;
        final key = 'bar_staff_${unit}_${entry.key}_$user';
        final raw = await storage.read(key: key);
        if (raw != null && (jsonDecode(raw) as Map)['argon2'] == true) await storage.delete(key: key);
      }
      await storage.write(key: 'bar_catalog_${unit}_${entry.key}', value: jsonEncode(workspace));
    }
    final synced = await sync();
    // Keep a terminal-local copy even before a till has been enrolled.
    await storage.write(key: 'bar_prepared_${await deviceId()}_$unit', value: jsonEncode({
      'savedUtc': DateTime.now().toUtc().toIso8601String(), 'workspace': workspace,
    }));
    await refreshCatalogs(unit, workspace);
    final roster = <String, Map<String, dynamic>>{};
    for (final item in profiles) {
      final p = Map<String, dynamic>.from(item as Map);
      roster[p['userId'] as String] = {
        'id': p['userId'], 'employeeCode': p['employeeCode'], 'fullName': p['name'],
        'roleName': p['role'], 'department': p['department'], 'email': p['email'],
        'businessUnitId': unit, 'accountStatusName': 'Active',
      };
    }
    return {'synced': synced, 'enrolled': users.length, 'tills': byStation.length,
      'roster': roster.values.toList()};
  }

  /// Refresh only tills already enrolled for this business unit.
  Future<void> refreshCatalogs(String unit, Map<String, dynamic> workspace) async {
    if (kIsWeb) return;
    final encoded = jsonEncode(workspace);
    final digest = sha256.convert(utf8.encode(encoded)).toString();
    if (_catalogHashes[unit] == digest) return;
    final tills = await contexts();
    for (final till in tills.where((t) => t['unit'] == unit)) {
      await storage.write(key: 'bar_catalog_${unit}_${till['station']}', value: encoded);
    }
    _catalogHashes[unit] = digest;
  }

  Future<Map<String, String>> profiles(String unit, String station) async {
    final result = <String, String>{};
    for (final user in await staff(unit, station)) {
      final data = jsonDecode((await storage.read(key: 'bar_staff_${unit}_${station}_$user'))!) as Map<String, dynamic>;
      result[user] = '${data['name']} • ${data['role']}';
    }
    return result;
  }

  Future<List<BarJournalEntry>> entries() async => (await journal()).entries();

  Future<List<String>> staff(String unit, String station) async {
    _native();
    final prefix = 'bar_staff_${unit}_${station}_';
    return (await storage.readAll()).keys.where((k) => k.startsWith(prefix))
        .map((k) => k.substring(prefix.length)).toList();
  }

  Future<String> authenticate(String unit, String station, String user, String pin) => _serial(() async {
    _native();
    final key = 'bar_staff_${unit}_${station}_$user';
    final raw = await storage.read(key: key);
    if (raw == null) throw StateError('Staff must enroll online first.');
    final data = jsonDecode(raw) as Map<String, dynamic>;
    final now = DateTime.now().toUtc();
    if (now.millisecondsSinceEpoch < (data['lockedUntil'] as int) ||
        !now.isBefore(DateTime.parse(data['expiresUtc'] as String).toUtc())) {
      throw StateError('Shift authorization expired or PIN entry locked.');
    }
    String calculated;
    if (data['argon2'] == true) {
      final key = await storage.read(key: 'bar_pin_verifier_key');
      if (key == null) throw StateError('Prepare this terminal online again.');
      final hash = await compute(deriveBarPinHash, {'salt': data['salt'] as String, 'pin': pin});
      calculated = base64Encode(Hmac(sha256, base64Decode(key)).convert(hash).bytes);
      hash.fillRange(0, hash.length, 0);
    } else {
      calculated = _verifier(data['pepper'] as String, user, pin);
    }
    final actual = utf8.encode(calculated);
    final expected = utf8.encode(data['verifier'] as String);
    var difference = actual.length ^ expected.length;
    for (var i = 0; i < actual.length && i < expected.length; i++) { difference |= actual[i] ^ expected[i]; }
    if (difference != 0) {
      final failures = (data['failures'] as int) + 1;
      data['failures'] = failures >= 5 ? 0 : failures;
      if (failures >= 5) data['lockedUntil'] = now.add(const Duration(minutes: 15)).millisecondsSinceEpoch;
      await storage.write(key: key, value: jsonEncode(data));
      throw StateError('Incorrect PIN.');
    }
    data['failures'] = 0;
    data['lockedUntil'] = 0;
    await storage.write(key: key, value: jsonEncode(data));
    return data['grant'] as String;
  });

  Future<BarJournalEntry> record(String unit, String station, String user, String pin,
      String operation, Map<String, dynamic> payload) async {
    final grant = await authenticate(unit, station, user, pin);
    final profile = jsonDecode((await storage.read(key: 'bar_staff_${unit}_${station}_$user'))!) as Map<String, dynamic>;
    final allowed = switch (profile['role']) {
      'WaiterFloorStaff' => const {'CashOrder', 'TabOrder', 'CashCollect', 'CashSubmit'},
      'FrontBarBartender' => const {'CashOrder', 'TabOrder', 'CashCollect', 'CashSubmit', 'TicketIssue'},
      'KitchenChef' => const {'TicketIssue'},
      'BarCashier' => const {'CashConfirm'},
      _ => const <String>{},
    };
    if (!allowed.contains(operation)) throw StateError('This role cannot perform that action.');
    final store = await journal();
    return store.append(verifiedGrant: grant, operation: operation, payload: {
      ...payload, 'unit': unit, 'station': station, 'localUser': user,
    });
  }

  Future<int>? _syncInFlight;

  Future<int> sync() {
    final active = _syncInFlight;
    if (active != null) return active;
    final work = _syncJournal();
    _syncInFlight = work;
    return work.whenComplete(() => _syncInFlight = null);
  }

  Future<int> _syncJournal() async {
    final journal = await this.journal();
    var synced = 0;
    for (final entry in await journal.pending()) {
      final payload = Map<String, dynamic>.from(entry.payload);
      final unit = payload.remove('unit') as String;
      payload.remove('station');
      payload.remove('localUser');
      payload.remove('localTotal');
      final result = await ApiService.barOfflinePost('offline-journal/$unit', [{
        ...payload, 'id': entry.id, 'grant': entry.grant, 'operation': entry.operation,
        'occurredUtc': entry.occurredUtc.toIso8601String(),
      }]);
      final rows = result['results'] as List?;
      if (rows == null || rows.length != 1 || rows.first['id'] != entry.id ||
          !const {'Applied', 'AlreadySynced'}.contains(rows.first['status'])) {
        throw StateError(result['error']?.toString() ?? 'Journal requires manager review.');
      }
      await journal.acknowledge(entry.id);
      synced++;
    }
    return synced;
  }
}
