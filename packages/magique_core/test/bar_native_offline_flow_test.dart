import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_core/core/services/bar_offline_till.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const unit='11111111-1111-1111-1111-111111111111';
  const station='22222222-2222-2222-2222-222222222222';
  const user='waiter',pin='4817',pepper='QA-device-pepper';
  test('native offline order survives restart and uncertain replay without duplicate sale',() async {
    final previous=HttpOverrides.current;HttpOverrides.global=null;
    final ws={'businessUnitId':unit,'products':[{'id':'beer','name':'QA Lager','priceTzs':3500,
      'trackingMode':'CrateAndUnit','defaultStationId':station,'counterSealedUnits':5,
      'stationBalances':[{'stationId':station,'sealedUnits':5,'openFraction':0}]}],
      'stations':[{'id':station,'name':'QA Counter','defaultPaymentMode':'OpenTab'}],
      'zones':[{'id':'zone','paymentMode':'OpenTab','tables':[{'id':'table','label':'QA-1'}]}],
      'activeOrders':[],'stationTickets':[],'tablePlan':{'revision':1,
        'untilUtc':'9999-12-31T23:59:59Z','assignments':{'A':['table']},'pending':{}}};
    FlutterSecureStorage.setMockInitialValues({
      'bar_till_id':'native-QA', 'bar_workspace_$unit':jsonEncode(ws),
      'bar_catalog_${unit}_$station':jsonEncode(ws),
      'bar_stock_allocation_$unit':jsonEncode({'allocations':[{'productId':'beer','stationId':station,'units':5}]}),
      'bar_staff_${unit}_${station}_$user':jsonEncode({'name':'QA Waiter','role':'WaiterFloorStaff',
        'grant':'QA-authorized-grant','pepper':pepper,'failures':0,'lockedUntil':0,
        'verifier':Hmac(sha256,utf8.encode(pepper)).convert(utf8.encode('$user:$pin')).toString(),
        'expiresUtc':DateTime.now().toUtc().add(const Duration(hours:1)).toIso8601String()}),
    });
    BarOfflineTill native()=>BarOfflineTill()..floorUnit=unit..floorCode='A'..currentUser=user..waiterName='QA Waiter'..localMode=true;
    final offline=native();await offline.authenticate(unit,station,user,pin);
    await offline.refreshCatalogs(unit,ws);
    expect(jsonDecode((await offline.storage.read(key:'bar_catalog_${unit}_$station'))!), {'workspaceRef':unit});
    expect((await native().catalog(unit,station))['products'],ws['products']);
    await offline.cacheLoginProfile(user,{'id':user,'role':'WaiterFloorStaff','fullName':'QA Waiter'});
    expect(await offline.offlineLogin(user,pin,selectedRole:'BarCashier'),isNull);
    expect((await offline.offlineLogin(user,pin,selectedRole:'WaiterFloorStaff'))?['id'],user);
    final order=await offline.localOrder(unit:unit,tableId:'table',label:'QA-1',mode:'OpenTab',
      items:[{'barProductId':'beer','quantity':2,'saleMode':'WholeUnit'}]);
    expect(order['totalAmountTzs'],7000);expect((await offline.entries()).single.acknowledged,false);
    final restarted=native();
    expect((await restarted.cachedWorkspace(unit))!['activeOrders'].single['id'],order['id']);
    await expectLater(restarted.localOrder(unit:unit,tableId:'table',label:'QA-1',mode:'OpenTab',
      items:[{'barProductId':'beer','quantity':4,'saleMode':'WholeUnit'}]),throwsStateError);
    final accepted=<String>{};var attempt=0;
    final server=await HttpServer.bind(InternetAddress.loopbackIPv4,0);
    ApiService.baseUrl='http://127.0.0.1:${server.port}';ApiService.clearAuthToken();
    server.listen((request)async{
      final entries=jsonDecode(await utf8.decoder.bind(request).join())as List;
      final entry=entries.single as Map;expect(entry['operation'],'TabOrder');
      expect(entry['items'].single['quantity'],2);expect(request.headers.value('Authorization'),isNull);
      final inserted=accepted.add(entry['id']);attempt++;
      request.response.headers.contentType=ContentType.json;
      if(attempt==1){request.response.statusCode=503;request.response.write(jsonEncode({'error':'Reply lost after server commit'}));}
      else{request.response.write(jsonEncode({'results':[{'id':entry['id'],'status':inserted?'Applied':'AlreadySynced'}]}));}
      await request.response.close();
    });
    try {
      await expectLater(restarted.sync(),throwsStateError);
      expect((await restarted.entries()).single.acknowledged,false);
      expect(await restarted.sync(),1);expect(accepted.length,1);
      expect((await restarted.entries()).single.acknowledged,true);
      expect(await native().sync(),0);
    }finally{await server.close(force:true);ApiService.baseUrl=ApiService.defaultBaseUrl;HttpOverrides.global=previous;}
  });
}
