import 'dart:convert';
import 'dart:io';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_core/core/services/bar_offline_till.dart';
import 'package:magique_core/core/services/bar_table_allocation.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const unit = '11111111-1111-1111-1111-111111111111';
  const station = '22222222-2222-2222-2222-222222222222';
  Map<String,dynamic> workspace({bool pending = false, bool released = false}) => {
    'businessUnitId': unit, 'activeOrders': [], 'stationTickets': [], 'products': [],
    'zones': [{'id':'zone','tables':[{'id':'one','label':'T-1'},{'id':'two','label':'T-2'}]}],
    'tablePlan': {'revision':released?3:2,'untilUtc':'9999-12-31T23:59:59Z',
      'assignments': {'A':released?['one']:['one','two'],'B':released?['two']:[]},
      'pending': pending?{'two':'B'}:{}}
  };
  late HttpServer server;
  late BarOfflineTill till;
  HttpOverrides? previousHttpOverrides;
  final requests = <String>[];
  bool failRelease = false;
  setUp(() async {
    previousHttpOverrides = HttpOverrides.current;
    HttpOverrides.global = null; // This integration harness deliberately uses a localhost HTTP server.
    requests.clear(); failRelease = false;
    FlutterSecureStorage.setMockInitialValues({
      'bar_till_id':'device-A','bar_pin_verifier_key':base64Encode(List.filled(32,7)),
      'bar_prepared_unit_$unit':'true','bar_workspace_$unit':jsonEncode(workspace()),
    });
    till = BarOfflineTill()..floorCode='A'..floorUnit=unit;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4,0);
    ApiService.baseUrl='http://127.0.0.1:${server.port}';
    ApiService.setSessionTokens(accessToken:'QA-session',userId:'QA');
    server.listen((request) async {
      requests.add(request.uri.path);
      final body = jsonDecode(await utf8.decoder.bind(request).join()) as Map;
      request.response.headers.contentType=ContentType.json;
      if(request.uri.path.endsWith('/bind-device')) {
        expect(request.headers.value('Authorization'),'Bearer QA-session');
        expect(body['terminalCode'],'A');
        request.response.write(jsonEncode({'success':true}));
      } else if(request.uri.path.contains('/offline-refresh/')) {
        expect(request.headers.value('Authorization'),isNull);
        request.response.write(jsonEncode({'stationId':station,'profiles':[],
          'workspace':workspace(pending:true),'stockAllocation':{'allocations':[]}}));
      } else if(request.uri.path.endsWith('/device-release')) {
        expect(request.headers.value('Authorization'),isNull);
        expect(body['tableIds'],['two']);
        // The old ownership must be hidden durably BEFORE the acknowledgement.
        final cached=jsonDecode((await till.storage.read(key:'bar_workspace_$unit'))!) as Map;
        expect(assignedTables(cached,'A',DateTime.now()),{'one'});
        if(failRelease){request.response.statusCode=503;request.response.write('{}');}
        else{request.response.write(jsonEncode(workspace(released:true)['tablePlan']));}
      } else {request.response.statusCode=404;}
      await request.response.close();
    });
  });
  tearDown(() async {await server.close(force:true);ApiService.clearAuthToken();ApiService.baseUrl=ApiService.defaultBaseUrl;HttpOverrides.global=previousHttpOverrides;});

  test('login-screen refresh safely releases free tables and survives restart',() async {
    await till.acceptFloor(unit,workspace());
    expect(requests.single,endsWith('/bind-device'));
    ApiService.clearAuthToken();
    await till.refreshPrepared(force:true);
    expect(requests.last,endsWith('/device-release'));
    final restarted=BarOfflineTill()..floorUnit=unit..floorCode='A';
    final cached=await restarted.cachedWorkspace(unit);
    expect((cached!['zones'] as List).single['tables'].map((t)=>t['id']),['one']);
  });
  test('failed handover stays hidden and retries without double ownership',() async {
    await till.acceptFloor(unit,workspace());ApiService.clearAuthToken();failRelease=true;
    await till.refreshPrepared(force:true);
    expect((await till.cachedWorkspace(unit))!['zones'].single['tables'].length,1);
    failRelease=false;await till.refreshPrepared(force:true);
    final raw=jsonDecode((await till.storage.read(key:'bar_workspace_$unit'))!) as Map;
    expect(assignedTables(raw,'B',DateTime.now()),{'two'});
  });
  test('an open cart prevents a background floor handover',() async {
    till.floorBusy=true;await till.refreshPrepared(force:true);expect(requests,isEmpty);
    expect((await till.cachedWorkspace(unit))!['zones'].single['tables'].length,2);
  });
  test('an edited table does not stop other free tables moving to a new POS',() async {
    await till.acceptFloor(unit,workspace());ApiService.clearAuthToken();
    till.floorBusy=true;till.floorEditingTableId='one';
    await till.refreshPrepared(force:true);
    expect(requests.last,endsWith('/device-release'));
    expect((await till.cachedWorkspace(unit))!['zones'].single['tables'].single['id'],'one');
  });
  test('unsynced orders prevent refreshing away terminal ownership',() async {
    await (await till.journal()).append(verifiedGrant:'QA-grant',operation:'TabOrder',
      payload:{'unit':unit,'localOrder':{'id':'sale','items':[]}});
    await till.refreshPrepared(force:true);expect(requests,isEmpty);
  });
  test('a new terminal reports pending tables without exposing another POS tables',() {
    final ws=terminalFloor(workspace(pending:true),'B',DateTime.now());
    expect(ws['terminalPendingTableCount'],1);expect(ws['zones'].single['tables'],isEmpty);
  });
}
