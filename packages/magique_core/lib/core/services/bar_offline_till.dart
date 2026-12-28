import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:pointycastle/export.dart' show Argon2BytesGenerator, Argon2Parameters;

import 'api_service.dart';
import 'bar_offline_journal.dart';
import 'bar_local_workspace.dart';
import 'bar_table_allocation.dart';
import 'bar_stock_allocation.dart';
import 'bar_local_cashier.dart';
import 'bar_local_storekeeper.dart';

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
  bool localMode = false;
  bool floorBusy = false;
  String? floorEditingTableId;
  String? waiterName;
  final Map<String, Map<String, dynamic>> _floorWorkspaces = {};
  Map<String, dynamic>? instantWorkspace(String unit) {
    final raw = _floorWorkspaces[unit];
    return raw == null ? null : terminalFloor(raw, floorCode, DateTime.now().toUtc(), waiterName);
  }
  String? floorCode;
  String? floorUnit;
  Future<bool> ownsTable(String id) async {
    final unit = floorUnit;
    if (unit == null) return false;
    final ws = await cachedWorkspace(unit);
    return ws != null && ((ws['zones'] as List? ?? const []).any((z) =>
      z is Map && (z['tables'] as List? ?? const []).any((t) => t is Map && t['id'] == id)));
  }
  String? currentUser;
  String? localUnit;
  final Map<String, List<Map<String, dynamic>>> preparedRosters = {};
  int rosterRevision = 0;
  String? _pendingPin, _pendingCode, _pendingUser;
  bool _restoringSession = false;
  String? rejectedOnlineUser;

  void forgetPendingLogin(String? user) {
    if (_pendingUser == user) {
      _pendingPin = null; _pendingCode = null; _pendingUser = null;
    }
  }

  Future<void> restoreOnlineSession(String terminalCode, String? unit) async {
    final user = _pendingUser, code = _pendingCode, pin = _pendingPin;
    if (_restoringSession || user == null || code == null || pin == null || currentUser != user) return;
    _restoringSession = true;
    try {
      final response = await ApiService.terminalPinLogin(employeeCodeOrEmail: code, pin: pin,
        terminalCode: terminalCode, terminalBusinessUnitId: unit, applySession: false);
      if (_pendingUser != user || currentUser != user) return;
      if (response['success'] == true) {
        final data = response['data'] as Map?;
        final token = (data?['token'] ?? data?['accessToken'])?.toString();
        if ((data?['user'] as Map?)?['id'] != user || token == null || token.isEmpty) return;
        ApiService.setSessionTokens(accessToken: token, refreshToken: data?['refreshToken']?.toString(), userId: user);
        forgetPendingLogin(user);
      } else if (response['error']?.toString().startsWith('No internet connection') != true) {
        ApiService.setOfflineIdentity(user);
        rejectedOnlineUser = user;
        forgetPendingLogin(user);
      }
    } finally { _restoringSession = false; }
  }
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

  Future<Map<String, dynamic>?> offlineLogin(String employeeId, String pin, {String? selectedRole}) async {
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
      if (selectedRole != null && selectedRole.replaceAll(RegExp(r'[^a-zA-Z]'), '').toLowerCase() !=
          profile['role'].toString().replaceAll(RegExp(r'[^a-zA-Z]'), '').toLowerCase()) continue;
      ApiService.setOfflineIdentity(userId);
      // Kept only in memory until connectivity returns. Never written to disk.
      _pendingUser = userId;
      rejectedOnlineUser = null;
      _pendingCode = profile['employeeCode']?.toString();
      _pendingPin = pin;
      return {...user, 'role': profile['role'], 'businessUnitId': unit, 'scope': 'BusinessUnit',
        'additionalBusinessUnitIds': <String>[], 'pinResetDue': false, 'hasPin': true};
    }
    return null;
  }

  Future<bool> hasValidOfflineSession(String unit) async {
    if (kIsWeb || unit.isEmpty) return false;
    final user = currentUser;
    if (user == null || user.isEmpty) return false;
    try {
      for (final context in (await contexts()).where((c) => c['unit'] == unit)) {
        final station = context['station'] as String;
        final raw = await storage.read(key: 'bar_staff_${unit}_${station}_$user');
        if (raw == null || raw.isEmpty) continue;
        final profile = jsonDecode(raw);
        if (profile is! Map) continue;
        final expires = DateTime.tryParse(profile['expiresUtc']?.toString() ?? '')?.toUtc();
        if (expires != null && DateTime.now().toUtc().isBefore(expires)) return true;
      }
    } catch (_) {
      return false;
    }
    return false;
  }

  Future<void> clearStaleStockAllocations() async {
    if (kIsWeb) return;
    final all = await storage.readAll();
    for (final key in all.keys.where((k) => k.startsWith('bar_stock_allocation_')).toList()) {
      await storage.delete(key: key);
    }
  }

  Future<Map<String, dynamic>> _sessionProfile(String unit, {String? pin, String? stationId}) async {
    final user = currentUser;
    if (user == null) throw StateError('Sign in to this terminal first.');
    for (final context in (await contexts()).where((c) => c['unit'] == unit)) {
      final station = context['station'] as String;
      if (stationId != null && station != stationId) continue;
      final raw = await storage.read(key: 'bar_staff_${unit}_${station}_$user');
      if (raw == null) continue;
      final profile = jsonDecode(raw) as Map<String, dynamic>;
      if (!DateTime.now().toUtc().isBefore(DateTime.parse(profile['expiresUtc'] as String).toUtc())) continue;
      if (pin != null) await authenticate(unit, station, user, pin);
      return {...profile, 'station': station};
    }
    throw StateError('Offline authorization expired or unavailable. Connect and refresh.');
  }

  Future<Map<String, dynamic>?> cachedWorkspace(String unit) async {
    if (kIsWeb) return null;
    final cached = _floorWorkspaces[unit] ??
        jsonDecode(await storage.read(key: 'bar_workspace_$unit') ?? '{}') as Map<String, dynamic>;
    if (cached.isNotEmpty) {
      _floorWorkspaces[unit] = cached;
      return terminalFloor(BarLocalWorkspace.project(cached, await entries(), unit),
            floorUnit == unit ? floorCode : null, DateTime.now().toUtc(), waiterName);
    }
    final context = (await contexts()).where((c) => c['unit'] == unit).firstOrNull;
    if (context == null) return null;
    final base = await catalog(unit, context['station'] as String);
    if (base.isEmpty) return null;
    _floorWorkspaces[unit] = base;
    final projected = BarLocalWorkspace.project(base, await entries(), unit);
    return terminalFloor(projected, floorUnit == unit ? floorCode : null, DateTime.now().toUtc(), waiterName);
  }

  Future<Map<String, dynamic>> localOrder({
    required String unit, required String? tableId, required String? label,
    required String? mode, required List<Map<String, dynamic>> items, String? activeOrderId,
  }) async {
    await journal();
    return _serial(() => _localOrder(unit: unit, tableId: tableId, label: label,
      mode: mode, items: items, activeOrderId: activeOrderId));
  }

  Future<Map<String, dynamic>> _localOrder({
    required String unit, required String? tableId, required String? label,
    required String? mode, required List<Map<String, dynamic>> items, String? activeOrderId,
  }) async {
    final profile = await _sessionProfile(unit);
    if (profile['role'] != 'WaiterFloorStaff') {
      throw StateError('This role cannot place orders.');
    }
    final workspace = await cachedWorkspace(unit);
    if (workspace == null) throw StateError('No cached workspace.');
    if (tableId != null &&
        (floorUnit != unit || !assignedTables(workspace, floorCode, DateTime.now().toUtc()).contains(tableId))) {
      throw StateError('Meza hii haijapangiwa POS hii. / Table unavailable on this POS.');
    }
    if (activeOrderId != null) {
      final existing = BarLocalWorkspace.rows(workspace['activeOrders'])
          .where((o) => o['id'] == activeOrderId).firstOrNull;
      if (existing == null || existing['waiterUserId'] != currentUser ||
          existing['status'] != 'Open' || existing['paymentStatus'] == 'Paid' || existing['hasSplitBills'] == true) {
        throw StateError('This bill cannot be amended on the cached workspace.');
      }
    }
    final orderId = activeOrderId ?? BarLocalWorkspace.id();
    var paymentMode = mode ?? 'OpenTab';
    final order = BarLocalWorkspace.order(workspace, orderId: orderId, label: label ?? 'Counter',
      waiter: profile['name'].toString(), waiterId: currentUser, mode: paymentMode, items: items, tableId: tableId);
    final rawAllocation = await storage.read(key: 'bar_stock_allocation_$unit');
    final allocation = rawAllocation == null
        ? <String, dynamic>{'allocations': []}
        : jsonDecode(rawAllocation) as Map<String, dynamic>;
    BarStockAllocation.validate(allocation, workspace, await entries(), unit,
        BarLocalWorkspace.rows(order['items']));
    if (BarLocalWorkspace.rows(order['tickets']).every((t) => t['status'] == 'AwaitingPayment')) {
      paymentMode = 'PayFirst';
      order['paymentMode'] = paymentMode;
      for (final ticket in (order['tickets'] as List).whereType<Map>()) { ticket['paymentMode'] = paymentMode; }
    }
    final previous = (await entries()).where((e) =>
      e.payload['unit'] == unit && (e.payload['localOrder'] as Map?)?['id'] == orderId &&
      e.payload['newLocalOrder'] == true).firstOrNull;
    final store = await journal();
    await store.append(verifiedGrant: profile['grant'] as String,
      operation: paymentMode == 'PayFirst' ? 'CashOrder' : 'TabOrder',
      clientId: activeOrderId == null ? orderId.replaceAll('-', '') : null,
      payload: {'unit': unit, 'station': profile['station'], 'localUser': currentUser,
        'items': items, 'venueTableId': tableId, 'label': label, 'localOrder': order,
        'newLocalOrder': activeOrderId == null,
        if (activeOrderId != null && previous == null) 'orderId': activeOrderId,
        if (previous != null) 'orderRef': previous.id});
    return order;
  }

  Future<Map<String, dynamic>> localPayment(String unit, String orderId, String pin,
      double amount, String method) async {
    if (method != 'Cash') throw StateError('Only cash can be confirmed without a connection.');
    final profile = await _sessionProfile(unit, pin: pin);
    if (profile['role'] != 'BarCashier') throw StateError('Cashier authorization required.');
    final workspace = await cachedWorkspace(unit);
    final order = BarLocalWorkspace.rows(workspace?['activeOrders']).where((o) => o['id'] == orderId).firstOrNull;
    if (order == null || order['hasSplitBills'] == true || !amount.isFinite || amount <= 0 || amount > (order['balanceDueTzs'] as num)) {
      throw StateError('Amount exceeds the cached balance.');
    }
    final local = (await entries()).where((e) =>
      e.payload['unit'] == unit && (e.payload['localOrder'] as Map?)?['id'] == orderId &&
      e.payload['newLocalOrder'] == true).firstOrNull;
    await (await journal()).append(verifiedGrant: profile['grant'] as String, operation: 'OrderPayment',
      payload: {'unit': unit, 'station': profile['station'], 'localUser': currentUser,
        'localOrderId': orderId, 'amount': amount, 'paymentMethod': method,
        if (local != null) 'orderRef': local.id else 'orderId': orderId});
    final updated = await cachedWorkspace(unit);
    return BarLocalWorkspace.rows(updated?['activeOrders']).firstWhere((o) => o['id'] == orderId);
  }

  Future<void> localIssue(String unit, String ticketId, String pin) async {
    final workspace = await cachedWorkspace(unit);
    final ticket = BarLocalWorkspace.rows(workspace?['stationTickets']).where((t) => t['id'] == ticketId).firstOrNull;
    if (ticket == null || ticket['status'] != 'Queued') throw StateError('Ticket is unavailable.');
    final station = ticket['barStationId'] as String;
    final profile = await _sessionProfile(unit, pin: pin, stationId: station);
    if (profile['role'] != 'KitchenChef') {
      throw StateError('Station authorization required.');
    }
    final localOrder = (await entries()).where((e) =>
      e.payload['unit'] == unit && (e.payload['localOrder'] as Map?)?['id'] == ticket['barOrderId'] &&
      BarLocalWorkspace.rows((e.payload['localOrder'] as Map?)?['tickets']).any((t) => t['id'] == ticketId)).firstOrNull;
    await (await journal()).append(verifiedGrant: profile['grant'] as String, operation: 'TicketIssue',
      payload: {'unit': unit, 'station': station, 'localUser': currentUser, 'localTicketId': ticketId,
        if (localOrder != null) 'ticketRef': ticketId.replaceAll('-', '') else 'ticketId': ticketId});
  }

  Future<Map<String, dynamic>> localCounter(String unit, String action, Map<String, dynamic> body) async {
    if (action == 'till/receipt') {
      final workspace = await cachedWorkspace(unit);
      final order = BarLocalWorkspace.rows(workspace?['activeOrders'])
          .where((o) => o['id'] == body['ticketId']).firstOrNull;
      if (order == null) return {'error': 'Receipt unavailable.'};
      final receipt = {
        'number': order['orderNumber'], 'table': order['tableOrTabLabel'], 'waiter': order['waiterName'],
        'time': DateTime.now().toUtc().toIso8601String(), 'sequence': 1,
        'paid': order['paymentStatus'] == 'Paid', 'receipt': true, 'total': order['totalAmountTzs'],
        'balance': order['balanceDueTzs'], 'paidAmount': order['paidAmountTzs'],
        'payments': [{'paymentMethod': 'Cash', 'amountTzs': order['paidAmountTzs']}],
        'items': [for (final item in BarLocalWorkspace.rows(order['items']))
          {'qty': item['quantity'], 'name': item['itemName'], 'amount': item['lineTotalTzs']}],
      };
      return {'billSnapshot': jsonEncode(receipt)};
    }
    final station = body['stationId'] as String?;
    if (station == null) return {'error': 'Select a counter.'};
    final workspace = await cachedWorkspace(unit);
    final tickets = BarLocalWorkspace.rows(workspace?['stationTickets'])
        .where((t) => t['barStationId'] == station && t['status'] == 'Queued').toList();
    if (action == 'till/queue') {
      final profile = await _sessionProfile(unit, stationId: station);
      if (profile['role'] != 'KitchenChef') return {'error': 'Station authorization required.'};
      return {'pending': [for (final t in tickets) {
        'id': t['id'], 'prepPhase': t['prepPhase'], 'number': t['orderNumber'],
        'table': t['tableOrTabLabel'], 'waiter': t['waiterName'],
        'items': t['items'] ?? [], 'extra': false,
      }], 'print': false};
    }
    if (action != 'till/accept' && action != 'till/ready') return {'error': 'This action requires a connection.'};
    final ticket = tickets.where((t) => t['id'] == body['ticketId']).firstOrNull;
    if (ticket == null || ticket['prepPhase'] != (action == 'till/accept' ? null : 'Preparing')) {
      return {'error': 'Ticket state has changed.'};
    }
    final profile = await _sessionProfile(unit, stationId: station);
    if (profile['role'] != 'KitchenChef') {
      return {'error': 'Station authorization required.'};
    }
    final local = (await entries()).where((e) => e.payload['unit'] == unit &&
      BarLocalWorkspace.rows((e.payload['localOrder'] as Map?)?['tickets']).any((t) => t['id'] == ticket['id'])).firstOrNull;
    await (await journal()).append(verifiedGrant: profile['grant'] as String, operation: 'TicketPhase',
      payload: {'unit': unit, 'station': station, 'localUser': currentUser, 'localTicketId': ticket['id'],
        'phase': action == 'till/accept' ? 'Preparing' : 'Ready',
        if (local != null) 'ticketRef': (ticket['id'] as String).replaceAll('-', '') else 'ticketId': ticket['id']});
    return {'success': true};
  }

  final Set<String> _cashierRefreshing = {};
  final Map<String,DateTime> _cashierRefreshTimes = {};
  Future<void> _cashierTail = Future.value();
  String _cashierKey(String unit,String user) => 'bar_cashier_v1_${sha256.convert(utf8.encode('${ApiService.baseUrl}|$unit|$user'))}';

  Future<bool> canRunLocalCashier(String unit) async {
    if (kIsWeb) return false;
    final user = ApiService.currentUserId;
    if (user == null) return false;
    const allowed = {
      'BarCashier',
      'BarOperationsManager',
      'BarSupervisor',
      'GroupBarManager',
      'DirectorOfOperations',
    };
    for (final context in (await contexts()).where((c) => c['unit'] == unit)) {
      final raw = await storage.read(key: 'bar_staff_${unit}_${context['station']}_$user');
      if (raw == null) continue;
      final profile = jsonDecode(raw) as Map<String, dynamic>;
      final expires = DateTime.tryParse(profile['expiresUtc']?.toString() ?? '')?.toUtc();
      if (allowed.contains(profile['role']) &&
          expires != null &&
          DateTime.now().toUtc().isBefore(expires)) {
        return true;
      }
    }
    return false;
  }

  Future<void> cacheCashierWorkspace(String unit,Map<String,dynamic> snapshot) async {
    final user=snapshot['actor']?['id']?.toString();
    if(user==null||kIsWeb)return;
    // Do not replace a checkpoint while a command is unacknowledged. The
    // applied-command watermark handles a lost acknowledgement after commit.
    if((await entries()).any((e)=>e.operation=='CashierCommand'&&e.payload['unit']==unit&&
      e.payload['cashierServer']==ApiService.baseUrl&&!e.acknowledged))return;
    await storage.write(key:_cashierKey(unit,user),value:jsonEncode(snapshot));
  }

  Future<Map<String,dynamic>> _cashierView(String unit,String user) async {
    final raw=await storage.read(key:_cashierKey(unit,user));
    if(raw==null)throw StateError('Prepare this terminal online once to download cashier balances and accounts.');
    final base=Map<String,dynamic>.from(jsonDecode(raw)as Map);
    if(base['actor']?['id']!=user)throw StateError('Cashier checkpoint belongs to another account.');
    final journalEntries=await entries();
    final view=BarLocalCashier.project(base,journalEntries,unit,user,ApiService.baseUrl);
    final pending=journalEntries.where((e)=>e.operation=='CashierCommand'&&e.payload['unit']==unit&&
      e.payload['cashierServer']==ApiService.baseUrl&&!e.acknowledged).toList();
    final conflicts=<Map<String,dynamic>>[];
    for(final e in pending){final error=await storage.read(key:'bar_cashier_conflict_${e.id}');if(error!=null)conflicts.add({'id':e.id,'error':error});}
    view['localSync']={'localFirst':true,'pendingCount':pending.length,'conflicts':conflicts,
      'state':conflicts.isNotEmpty?'review':pending.isNotEmpty?'pending':'checkpoint','snapshotAt':base['snapshotAt']};
    return view;
  }

  Future<void> _refreshCashier(String unit,String user,{bool force=false}) async {
    final cache=_cashierKey(unit,user);
    if(_cashierRefreshing.contains(cache)||(!force&&DateTime.now().difference(_cashierRefreshTimes[cache]??DateTime(2000)).inSeconds<20))return;
    _cashierRefreshing.add(cache);_cashierRefreshTimes[cache]=DateTime.now();
    try {
      await syncAutomatically();
      if(ApiService.currentUserId!=user)return;
      if(ApiService.hasActiveSession){
        final fresh=await ApiService.cashierRemote(unit,'cashier/workspace',{});
        if(fresh['actor']?['id']==user)await cacheCashierWorkspace(unit,fresh);
      }else{await refreshPrepared(force:true);}
    }catch(_){/* The durable checkpoint and journal remain usable. */}
    finally{_cashierRefreshing.remove(cache);}
  }

  Future<Map<String,dynamic>> cashierControl(String unit,String action,Map<String,dynamic> body) async {
    _native();
    final user=ApiService.currentUserId;
    if(user==null)throw StateError('Sign in to the terminal first.');
    currentUser=user;
    final profile=await _sessionProfile(unit,pin:action=='cashier/command'&&body['operation']=='Decide'?body['pin']?.toString():null);
    const managers={'BarOperationsManager','BarSupervisor','GroupBarManager','DirectorOfOperations'};
    if(profile['role']!='BarCashier'&&!managers.contains(profile['role']))throw StateError('Cashier or manager authorization required.');
    if(action=='cashier/workspace'){
      if(await storage.read(key:_cashierKey(unit,user))==null){
        if(ApiService.hasActiveSession){final fresh=await ApiService.cashierRemote(unit,action,{});if(fresh['error']!=null)return fresh;await cacheCashierWorkspace(unit,fresh);}
        else{await refreshPrepared(force:true);}
      }
      final local=await _cashierView(unit,user);
      unawaited(_refreshCashier(unit,user));return local;
    }
    if(action=='cashier/bill'){
      final view=await _cashierView(unit,user);
      final bill=BarLocalCashier.rows(view['bills']).where((b)=>b['id']==body['resourceId']).firstOrNull;
      if(bill==null)throw StateError('Bill is not present in this terminal checkpoint.');
      return {...bill,'paidAmountTzs':BarLocalCashier.amount(bill['total'])-BarLocalCashier.amount(bill['remaining'])};
    }
    if(action!='cashier/command')throw StateError('Unsupported cashier action.');
    final work=_cashierTail.then((_)async{
      if(ApiService.currentUserId!=user)throw StateError('Cashier account changed.');
      final view=await _cashierView(unit,user), command=Map<String,dynamic>.from(body)..remove('pin');
      if((view['localSync']as Map)['conflicts']is List&&((view['localSync']as Map)['conflicts']as List).isNotEmpty)
        throw StateError('A saved command needs manager reconciliation. Its records have been retained.');
      final id=BarLocalCashier.key(command['requestId']);
      if(!RegExp(r'^[a-f0-9]{32}$').hasMatch(id))throw StateError('Invalid cashier request identifier.');
      final prior=(await entries()).where((e)=>e.id==id).firstOrNull;
      if(prior!=null){
        if(prior.operation!='CashierCommand'||prior.payload['localUser']!=user||prior.payload['unit']!=unit)
          throw StateError('Request identifier belongs to another operation.');
        return {'success':true,'savedLocally':true,'alreadyRecorded':true};
      }
      final waiter=BarLocalCashier.rows(view['waiters']).where((w)=>w['id']==command['waiterId']).firstOrNull;
      if(command['operation']=='AddPayment')command['expectedWaiterBalance']=BarLocalCashier.amount(waiter?['remaining']);
      if(command['operation']=='PayDebt'){
        final account=BarLocalCashier.rows(view['accounts']).where((a)=>a['id']==command['accountId']).firstOrNull;
        command['expectedAccountBalance']=BarLocalCashier.amount(account?['total']);
      }
      if(command['operation']=='Decide'){
        if(!managers.contains(profile['role'])||'${body['pin']??''}'.isEmpty)throw StateError('Verify the manager PIN before deciding.');
      }
      final result=BarLocalCashier.apply(view,command,user,'${profile['name']}',DateTime.now().toUtc());
      if(result['requiresReason']==true)return result;
      await (await journal()).append(verifiedGrant:profile['grant']as String,operation:'CashierCommand',clientId:id,
        payload:{'unit':unit,'station':profile['station'],'localUser':user,'actorName':profile['name'],
          'actorRole':profile['role'],'cashierServer':ApiService.baseUrl,'command':command});
      unawaited(_refreshCashier(unit,user,force:true));
      return result;
    });
    _cashierTail=work.then((_) {},onError:(Object _){});return work;
  }

  final Set<String> _storeRefreshing = {};
  final Map<String, DateTime> _storeRefreshTimes = {};
  Future<void> _storeTail = Future.value();
  String _storeKey(String unit, String user) =>
      'bar_storekeeper_v1_${sha256.convert(utf8.encode('${ApiService.baseUrl}|$unit|$user'))}';

  Future<bool> canRunLocalStorekeeper(String unit) async {
    if (kIsWeb) return false;
    final user = ApiService.currentUserId;
    if (user == null) return false;
    const allowed = {
      'MainStoreManager',
      'BarOperationsManager',
      'BarSupervisor',
      'GroupBarManager',
      'DirectorOfOperations',
    };
    for (final context in (await contexts()).where((c) => c['unit'] == unit)) {
      final raw = await storage.read(key: 'bar_staff_${unit}_${context['station']}_$user');
      if (raw == null) continue;
      final profile = jsonDecode(raw) as Map<String, dynamic>;
      if (!allowed.contains(profile['role'])) continue;
      if (DateTime.now().toUtc().isBefore(DateTime.parse(profile['expiresUtc'] as String).toUtc())) {
        return true;
      }
    }
    return false;
  }

  Future<void> cacheStorekeeperWorkspace(String unit, Map<String, dynamic> snapshot) async {
    final user = snapshot['actor']?['id']?.toString();
    if (user == null || kIsWeb) return;
    if ((await entries()).any((e) =>
        e.operation == 'StorekeeperCommand' &&
        e.payload['unit'] == unit &&
        e.payload['storekeeperServer'] == ApiService.baseUrl &&
        !e.acknowledged)) return;
    await storage.write(key: _storeKey(unit, user), value: jsonEncode(snapshot));
  }

  Future<Map<String, dynamic>> _storekeeperView(String unit, String user) async {
    final raw = await storage.read(key: _storeKey(unit, user));
    if (raw == null) {
      throw StateError('Prepare this terminal online once to download storekeeper stock and records.');
    }
    final base = Map<String, dynamic>.from(jsonDecode(raw) as Map);
    if (base['actor']?['id'] != user) {
      throw StateError('Storekeeper checkpoint belongs to another account.');
    }
    final journalEntries = await entries();
    final view = BarLocalStorekeeper.project(base, journalEntries, unit, user, ApiService.baseUrl);
    final pending = journalEntries
        .where((e) =>
            e.operation == 'StorekeeperCommand' &&
            e.payload['unit'] == unit &&
            e.payload['storekeeperServer'] == ApiService.baseUrl &&
            !e.acknowledged)
        .toList();
    final conflicts = <Map<String, dynamic>>[];
    for (final e in pending) {
      final error = await storage.read(key: 'bar_storekeeper_conflict_${e.id}');
      if (error != null) conflicts.add({'id': e.id, 'error': error});
    }
    view['localSync'] = {
      'localFirst': true,
      'pendingCount': pending.length,
      'conflicts': conflicts,
      'state': conflicts.isNotEmpty ? 'review' : pending.isNotEmpty ? 'pending' : 'checkpoint',
      'snapshotAt': base['snapshotAt'],
    };
    return view;
  }

  Future<void> _refreshStorekeeper(String unit, String user, {bool force = false}) async {
    final cache = _storeKey(unit, user);
    if (_storeRefreshing.contains(cache) ||
        (!force && DateTime.now().difference(_storeRefreshTimes[cache] ?? DateTime(2000)).inSeconds < 20)) return;
    _storeRefreshing.add(cache);
    _storeRefreshTimes[cache] = DateTime.now();
    try {
      await syncAutomatically();
      if (ApiService.currentUserId != user) return;
      if (ApiService.hasActiveSession) {
        final fresh = await ApiService.cashierRemote(unit, 'storekeeper/workspace', {});
        if (fresh['actor']?['id'] == user) await cacheStorekeeperWorkspace(unit, fresh);
      } else {
        await refreshPrepared(force: true);
      }
    } catch (_) {
      // Keep local checkpoint and journal usable offline.
    } finally {
      _storeRefreshing.remove(cache);
    }
  }

  Future<Map<String, dynamic>> storekeeperControl(
    String unit,
    String action,
    Map<String, dynamic> body,
  ) async {
    _native();
    final user = ApiService.currentUserId;
    if (user == null) throw StateError('Sign in to the terminal first.');
    currentUser = user;
    final profile = await _sessionProfile(
      unit,
      pin: action == 'storekeeper/command' && body['operation'] == 'Decide'
          ? body['pin']?.toString()
          : null,
    );
    const managers = {'BarOperationsManager', 'BarSupervisor', 'GroupBarManager', 'DirectorOfOperations'};
    if (profile['role'] != 'MainStoreManager' && !managers.contains(profile['role'])) {
      throw StateError('Storekeeper or manager authorization required.');
    }
    if (action == 'storekeeper/workspace') {
      if (await storage.read(key: _storeKey(unit, user)) == null) {
        if (ApiService.hasActiveSession) {
          final fresh = await ApiService.cashierRemote(unit, action, {});
          if (fresh['error'] != null) return fresh;
          await cacheStorekeeperWorkspace(unit, fresh);
        } else {
          await refreshPrepared(force: true);
        }
      }
      final local = await _storekeeperView(unit, user);
      unawaited(_refreshStorekeeper(unit, user));
      return local;
    }
    if (action != 'storekeeper/command') throw StateError('Unsupported storekeeper action.');
    final work = _storeTail.then((_) async {
      if (ApiService.currentUserId != user) throw StateError('Storekeeper account changed.');
      final view = await _storekeeperView(unit, user);
      final command = Map<String, dynamic>.from(body)..remove('pin');
      if ((view['localSync'] as Map)['conflicts'] is List &&
          ((view['localSync'] as Map)['conflicts'] as List).isNotEmpty) {
        throw StateError('A saved storekeeper command needs reconciliation. Your records are preserved.');
      }
      final id = BarLocalStorekeeper.key(command['requestId']);
      if (!RegExp(r'^[a-f0-9]{32}$').hasMatch(id)) throw StateError('Invalid storekeeper request identifier.');
      final prior = (await entries()).where((e) => e.id == id).firstOrNull;
      if (prior != null) {
        if (prior.operation != 'StorekeeperCommand' ||
            prior.payload['localUser'] != user ||
            prior.payload['unit'] != unit) {
          throw StateError('Request identifier belongs to another operation.');
        }
        return {'success': true, 'savedLocally': true, 'alreadyRecorded': true};
      }
      if (command['operation'] == 'Decide') {
        if (!managers.contains(profile['role']) || '${body['pin'] ?? ''}'.isEmpty) {
          throw StateError('Verify the manager PIN before deciding.');
        }
      }
      final result = BarLocalStorekeeper.apply(
        view,
        command,
        user,
        '${profile['name']}',
        DateTime.now().toUtc(),
        managerAuthorized: managers.contains(profile['role']),
      );
      await (await journal()).append(
        verifiedGrant: profile['grant'] as String,
        operation: 'StorekeeperCommand',
        clientId: id,
        payload: {
          'unit': unit,
          'station': profile['station'],
          'localUser': user,
          'actorName': profile['name'],
          'actorRole': profile['role'],
          'storekeeperServer': ApiService.baseUrl,
          'command': command,
        },
      );
      unawaited(_refreshStorekeeper(unit, user, force: true));
      return result;
    });
    _storeTail = work.then((_) {}, onError: (Object _) {});
    return work;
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

  Future<Map<String, dynamic>> catalog(String unit, String station) async {
    final memory = _floorWorkspaces[unit];
    if (memory != null) return memory;
    final raw = jsonDecode(await storage.read(key: 'bar_catalog_${unit}_$station') ?? '{}') as Map<String, dynamic>;
    if (raw['workspaceRef'] != unit) return raw;
    return jsonDecode(await storage.read(key: 'bar_workspace_$unit') ?? '{}') as Map<String, dynamic>;
  }

  final Map<String, String> _catalogHashes = {};
  Future<bool> hasStockAllocation(String unit) async {
    if (kIsWeb || unit.isEmpty) return false;
    final raw = await storage.read(key: 'bar_stock_allocation_$unit');
    if (raw == null || raw.isEmpty) return false;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map && decoded['allocations'] is List && (decoded['allocations'] as List).isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<void> allocateStock(String unit, String pin, List<Map<String, dynamic>> items, {bool release = false}) async {
    final device = await deviceId();
    await journal();
    await sync();
    await _serial(() async {
      if ((await entries()).any((e) => !e.acknowledged && e.payload['unit'] == unit)) {
        throw StateError('Sync all pending sales before changing the allocation.');
      }
      final key = 'bar_stock_request_$unit';
      final previous = await storage.read(key: key);
      final request = previous == null ? <String, dynamic>{
        'deviceId': device, 'requestId': BarLocalWorkspace.id().replaceAll('-', ''), 'items': items, 'release': release,
      } : jsonDecode(previous) as Map<String, dynamic>;
      // Retain an uncertain request so a timeout can never allocate twice.
      await storage.write(key: key, value: jsonEncode(request));
      final response = await ApiService.barOfflinePost('offline-stock/$unit', {...request, 'pin': pin,
        'verifierKey': await storage.read(key: 'bar_pin_verifier_key')});
      if (response['allocations'] is! List) {
        if (response['statusCode'] == 400 || response['statusCode'] == 409 || response['statusCode'] == 403) {
          await storage.delete(key: key);
        }
        throw StateError(response['error']?.toString() ?? 'Allocation was not confirmed. Retry while online.');
      }
      final allocations = response['allocations'] as List;
      if (release || allocations.isEmpty) {
        await storage.delete(key: 'bar_stock_allocation_$unit');
      } else {
        await storage.write(key: 'bar_stock_allocation_$unit', value: jsonEncode(response));
      }
      await storage.delete(key: key);
    });
  }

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
    if (response['profiles'] is! List || response['stationId'] is! String) {
      throw StateError(response['error']?.toString() ?? 'Offline preparation failed.');
    }
    final assigned = await acceptFloor(unit, workspace);
    final result = await _saveProfiles(unit, assigned, response);
    await storage.write(key: 'bar_prepared_unit_$unit', value: 'true');
    return result;
  }

  Future<Map<String, dynamic>> _saveProfiles(String unit, Map<String, dynamic> workspace,
      Map<String, dynamic> response) async {
    if (response['stockAllocation'] is Map) {
      await _serial(() => storage.write(key: 'bar_stock_allocation_$unit', value: jsonEncode(response['stockAllocation'])));
    }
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
      final profileKey = 'bar_staff_${unit}_${destination}_$user';
      final oldRaw = await storage.read(key: profileKey);
      final old = oldRaw == null ? null : jsonDecode(oldRaw) as Map<String, dynamic>;
      final samePin = old?['salt'] == profile['salt'] && old?['verifier'] == profile['verifier'];
      await storage.write(key: profileKey,
        value: jsonEncode({...profile, 'argon2': true, 'failures': samePin ? (old!['failures'] ?? 0) : 0,
          'lockedUntil': samePin ? (old!['lockedUntil'] ?? 0) : 0}));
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
      await storage.write(key: 'bar_catalog_${unit}_${entry.key}', value: jsonEncode({'workspaceRef': unit}));
    }
    // Keep a terminal-local copy even before a till has been enrolled.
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
    final list = roster.values.toList();
    preparedRosters[unit] = list;
    rosterRevision++;
    final cashierWorkspaces=response['cashierWorkspaces'];
    if(cashierWorkspaces is Map){
      for(final snapshot in cashierWorkspaces.values.whereType<Map>()){
        await cacheCashierWorkspace(unit,Map<String,dynamic>.from(snapshot));
      }
    }
    final storekeeperWorkspaces = response['storekeeperWorkspaces'];
    if (storekeeperWorkspaces is Map) {
      for (final snapshot in storekeeperWorkspaces.values.whereType<Map>()) {
        await cacheStorekeeperWorkspace(unit, Map<String, dynamic>.from(snapshot));
      }
    }
    return {'enrolled': users.length, 'tills': byStation.length, 'roster': list};
  }

  Future<void> refreshPrepared({bool force = false}) async {
    if (kIsWeb || (!force && DateTime.now().difference(_lastRefresh) < _refreshDelay)) return;
    if ((floorBusy && floorEditingTableId == null) || (await entries()).any((e) => !e.acknowledged)) return;
    _lastRefresh = DateTime.now();
    _refreshDelay = const Duration(seconds: 30);
    var success = true;
    final keys = (await storage.readAll()).keys.where((k) => k.startsWith('bar_prepared_unit_')).toList();
    for (final key in keys) {
      final unit = key.substring('bar_prepared_unit_'.length);
      final verifierKey = await storage.read(key: 'bar_pin_verifier_key');
      if (verifierKey == null) continue;
      final response = await ApiService.barOfflinePost('offline-refresh/$unit',
        {'deviceId': await deviceId(), 'verifierKey': verifierKey});
      if (response['statusCode'] == 401 || response['statusCode'] == 403) {
        for (final context in (await contexts()).where((c) => c['unit'] == unit)) {
          final station = context['station'] as String;
          for (final user in await staff(unit, station)) {
            final profileKey = 'bar_staff_${unit}_${station}_$user';
            final raw = await storage.read(key: profileKey);
            if (raw != null && (jsonDecode(raw) as Map)['argon2'] == true) {
              await storage.delete(key: profileKey);
            }
          }
        }
        await storage.delete(key: key);
        await storage.delete(key: 'bar_stock_allocation_$unit');
        if (localMode) rejectedOnlineUser = currentUser;
        continue;
      }
      final workspace = response['workspace'];
      if (response['profiles'] is! List || workspace is! Map) { success = false; continue; }
      final safeWorkspace = _protectEditingTable(unit, Map<String, dynamic>.from(workspace));
      await _saveProfiles(unit, safeWorkspace, response);
      await _releasePreparedFloor(unit, safeWorkspace, verifierKey);
    }
    if (success) _refreshDelay = const Duration(seconds: 20);
  }
  DateTime _lastRefresh = DateTime.fromMillisecondsSinceEpoch(0);
  Duration _refreshDelay = Duration.zero;
  final Set<String> _boundFloors = {};

  Map<String,dynamic> _protectEditingTable(String unit, Map<String,dynamic> workspace) {
    final id = floorBusy && floorUnit == unit ? floorEditingTableId : null;
    final plan = workspace['tablePlan'];
    if (id == null || plan is! Map || plan['pending'] is! Map) return workspace;
    final previous = _floorWorkspaces[unit];
    final oldTable = BarLocalWorkspace.rows(previous?['zones']).expand((z) => BarLocalWorkspace.rows(z['tables']))
        .where((t) => t['id'] == id).firstOrNull;
    return {...workspace, 'tablePlan': {...plan, 'pending': {...plan['pending'] as Map}..remove(id)},
      if (oldTable != null) 'zones': [for(final zone in BarLocalWorkspace.rows(workspace['zones']))
        {...zone, 'tables':[for(final t in BarLocalWorkspace.rows(zone['tables'])) t['id']==id?oldTable:t]}]};
  }

  Future<void> _bindPreparedFloor(String unit) async {
    if (kIsWeb || floorCode == null || floorUnit != unit || !ApiService.hasActiveSession) return;
    final binding = '$unit/$floorCode';
    if (_boundFloors.contains(binding)) return;
    final verifier = await storage.read(key: 'bar_pin_verifier_key');
    if (verifier == null || await storage.read(key: 'bar_prepared_unit_$unit') == null) return;
    final result = await ApiService.barOfflinePost('floor/$unit/bind-device', {
      'deviceId': await deviceId(), 'verifierKey': verifier, 'terminalCode': floorCode,
    });
    if (result['success'] == true) _boundFloors.add(binding);
  }

  Future<void> _releasePreparedFloor(String unit, Map<String,dynamic> workspace, String verifier) async {
    final device = await deviceId();
    await _serial(() async {
      if ((floorBusy && floorEditingTableId == null) || floorUnit != unit || floorCode == null ||
          (await entries()).any((e) => !e.acknowledged && e.payload['unit'] == unit)) return;
      final plan = workspace['tablePlan'];
      final owned = plan is Map && plan['assignments'] is Map ? plan['assignments'][floorCode] : null;
      final pending = plan is Map ? plan['pending'] : null;
      final releases = owned is List && pending is Map
          ? owned.whereType<String>().where(pending.containsKey).take(10000).toList() : <String>[];
      if (releases.isEmpty) return;
      // _saveProfiles persisted the pending plan, so these free tables are already hidden locally.
      final next = await ApiService.barOfflinePost('floor/$unit/device-release', {
        'deviceId': device, 'verifierKey': verifier,
        'revision': plan['revision'], 'tableIds': releases,
      });
      if (next['assignments'] is Map) await refreshCatalogs(unit, _protectEditingTable(unit, {...workspace, 'tablePlan': next}));
    });
  }

  /// Refresh only tills already enrolled for this business unit.
  Future<Map<String,dynamic>> acceptFloor(String unit, Map<String,dynamic> workspace) async {
    await journal();
    await _bindPreparedFloor(unit);
    return _serial(() async {
      // Preserve a table being edited and any unsynchronized sale on this device.
      if ((floorBusy && floorEditingTableId == null) || (await entries()).any((e) => !e.acknowledged && e.payload['unit'] == unit)) {
        final old = _floorWorkspaces[unit];
        return terminalFloor(old ?? workspace, floorCode, DateTime.now().toUtc(), waiterName);
      }
      workspace = _protectEditingTable(unit, workspace);
      await refreshCatalogs(unit, workspace);
      final plan = workspace['tablePlan'];
      final owned = plan is Map && plan['assignments'] is Map ? plan['assignments'][floorCode] : null;
      final pending = plan is Map ? plan['pending'] : null;
      final releases = owned is List && pending is Map
          ? owned.whereType<String>().where(pending.containsKey).toList() : <String>[];
      if (releases.isNotEmpty && floorCode != null) {
        final next = await ApiService.releaseFloorTables(unit, floorCode!,
            (plan['revision'] as num).toInt(), releases);
        if (next != null) {
          workspace = _protectEditingTable(unit, {...workspace, 'tablePlan': next});
          await refreshCatalogs(unit, workspace);
        }
      }
      return terminalFloor(workspace, floorCode, DateTime.now().toUtc(), waiterName);
    });
  }

  Future<void> refreshCatalogs(String unit, Map<String, dynamic> workspace) async {
    if (kIsWeb) return;
    final encoded = jsonEncode(workspace);
    _floorWorkspaces[unit] = workspace;
    final digest = sha256.convert(utf8.encode(encoded)).toString();
    if (_catalogHashes[unit] == digest) return;
    await storage.write(key: 'bar_workspace_$unit', value: encoded);
    final tills = await contexts();
    for (final till in tills.where((t) => t['unit'] == unit)) {
      await storage.write(key: 'bar_catalog_${unit}_${till['station']}', value: jsonEncode({'workspaceRef': unit}));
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
      'WaiterFloorStaff' => const {'CashOrder', 'TabOrder'},
      'FrontBarBartender' => const <String>{},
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
  DateTime? _nextSyncAttempt;
  int _syncFailures = 0;
  final syncStatus = ValueNotifier<String>('idle');

  Future<void> syncAutomatically() async {
    if (_nextSyncAttempt != null && DateTime.now().isBefore(_nextSyncAttempt!)) return;
    if (!(await entries()).any((e) => !e.acknowledged)) return;
    syncStatus.value = 'pending';
    try {
      await sync();
      _syncFailures = 0;
      _nextSyncAttempt = null;
      syncStatus.value = 'synced';
    } catch (error) {
      final message = error.toString();
      if (message.contains('requires manager review') || message.contains('Forbidden')) {
        syncStatus.value = 'review';
        _nextSyncAttempt = DateTime.now().add(const Duration(minutes: 5));
      } else {
        syncStatus.value = 'pending';
        _syncFailures = min(_syncFailures + 1, 6);
        _nextSyncAttempt = DateTime.now().add(Duration(seconds: min(300, 5 * (1 << (_syncFailures - 1)))));
      }
    }
  }

  Future<int> sync() {
    final active = _syncInFlight;
    if (active != null) return active;
    final work = () async {
      final count = await _syncJournal();
      if (count > 0) {
        try { await refreshPrepared(force: true); } catch (_) {}
      }
      return count;
    }();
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
      final localOrder = payload['localOrder'] as Map?;
      if (localOrder != null) {
        payload['localTickets'] = [for (final ticket in BarLocalWorkspace.rows(localOrder['tickets']))
          {'id': (ticket['id'] as String).replaceAll('-', ''), 'stationId': ticket['barStationId']}];
      }
      payload.remove('localOrder');
      payload.remove('newLocalOrder');
      payload.remove('localOrderId');
      payload.remove('localTicketId');
      if(entry.operation=='CashierCommand'){
        if(payload.remove('cashierServer')!=ApiService.baseUrl)throw StateError('Cashier journal belongs to another office server.');
        payload.remove('actorName');payload.remove('actorRole');
        final command=Map<String,dynamic>.from(payload['command']as Map);
        final references=<String,String>{};
        final ids=[...(command['orderIds']as List? ?? []),if(command['resourceId']!=null)command['resourceId']];
        for(final id in ids){
          final origin=(await journal.entries()).where((e)=>e.payload['unit']==unit&&e.payload['newLocalOrder']==true&&
            (e.payload['localOrder']as Map?)?['id']==id).firstOrNull;
          if(origin!=null)references['$id']=origin.id;
        }
        payload['localOrderRefs']=references;
      }
      if (entry.operation == 'StorekeeperCommand') {
        if (payload.remove('storekeeperServer') != ApiService.baseUrl) {
          throw StateError('Storekeeper journal belongs to another office server.');
        }
        payload.remove('actorName');
        payload.remove('actorRole');
        payload['storekeeperCommand'] = payload.remove('command');
      }
      final result = await ApiService.barOfflinePost('offline-journal/$unit', [{
        ...payload, 'id': entry.id, 'grant': entry.grant, 'operation': entry.operation,
        'occurredUtc': entry.occurredUtc.toIso8601String(),
      }]);
      final rows = result['results'] as List?;
      if (rows == null || rows.length != 1 || rows.first['id'] != entry.id ||
          !const {'Applied', 'AlreadySynced'}.contains(rows.first['status'])) {
        final status = result['statusCode'] as int?;
        if (status == 403 || status == 409 || status == 400) {
          if(entry.operation=='CashierCommand')await storage.write(key:'bar_cashier_conflict_${entry.id}',value:result['error']?.toString()??'Manager reconciliation required.');
          if(entry.operation=='StorekeeperCommand')await storage.write(key:'bar_storekeeper_conflict_${entry.id}',value:result['error']?.toString()??'Manager reconciliation required.');
          throw StateError('Journal requires manager review.');
        }
        if (status == 401) throw StateError('Session authorization expired.');
        throw StateError(result['error']?.toString() ?? 'Sync temporarily unavailable.');
      }
      await journal.acknowledge(entry.id);
      if(entry.operation=='CashierCommand')await storage.delete(key:'bar_cashier_conflict_${entry.id}');
      if(entry.operation=='StorekeeperCommand')await storage.delete(key:'bar_storekeeper_conflict_${entry.id}');
      synced++;
    }
    return synced;
  }
}
