import 'dart:io';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_bar_ui/widgets/stock_manager_workspace.dart';
import 'package:magique_bar_ui/widgets/settlement_tools.dart';
import 'package:magique_bar_ui/widgets/blind_counter_workspace.dart';
import 'package:magique_hardware/services/bar_bill.dart';
BarWorkspaceSnapshot fixture()=>BarWorkspaceSnapshot.fromJson({'businessUnitId':'venue','stations':[{'id':'bar','name':'Main Bar','code':'BAR','businessUnitId':'venue','stationType':'LocalBeerAndSoda'}],'products':[for(var i=0;i<14;i++){'id':'p$i','businessUnitId':'venue','defaultStationId':'bar','name':['Safari Lager','Kilimanjaro Lager','Serengeti Lite','Soda Mchanganyiko','Maji 500ml'][i%5],'code':'P$i','category':'Vinywaji','unitType':'BTL','mainStoreUnits':120,'counterSealedUnits':24,'costPriceTzs':2000,'priceTzs':3000,'stationBalances':[{'stationId':'bar','sealedUnits':24}]}]});
void main(){
 testWidgets('receiving main stock asks for PIN and cancel keeps all draft products',(tester)async{
   SharedPreferences.setMockInitialValues({});
   await tester.binding.setSurfaceSize(const Size(1440,1600));
   addTearDown(()=>tester.binding.setSurfaceSize(null));
   final workspace=StockManagerWorkspace(snapshot:fixture(),sw:false,refresh:()async{},notify:(_, {isError=false}){});
   await tester.pumpWidget(MaterialApp(home:Scaffold(body:SingleChildScrollView(child:workspace))));
   await tester.pumpAndSettle();
   final state=tester.state(find.byType(StockManagerWorkspace)) as dynamic;
   state.setState(() { state.tab=1; state.productId='p0'; });
   await tester.pumpAndSettle();
   final add=find.text('Add Product to List');
   await tester.ensureVisible(add); await tester.tap(add); await tester.pumpAndSettle();
   final submit=find.text('RECEIVE MAIN STORE');
   await tester.ensureVisible(submit); await tester.tap(submit); await tester.pump(const Duration(milliseconds: 400));
   expect(find.text('Confirm stock receipt'),findsOneWidget);
   expect(find.byType(AlertDialog),findsOneWidget);
   Navigator.of(tester.element(find.byType(AlertDialog))).pop();
   await tester.pumpAndSettle();
   expect(state.receive.length,1); expect(state.busy,false);
   expect(tester.takeException(),isNull);
 });
 setUp((){SharedPreferences.setMockInitialValues({});});
 setUpAll(()async{final file=File(r'C:\Windows\Fonts\segoeui.ttf');if(await file.exists()){final f=FontLoader('ReferenceFont')..addFont(Future.value(ByteData.sublistView(await file.readAsBytes())));await f.load();}});
 Future<void> mount(WidgetTester tester,Widget child,Size size)async{await tester.binding.setSurfaceSize(size);addTearDown(()=>tester.binding.setSurfaceSize(null));await tester.pumpWidget(MaterialApp(theme:ThemeData(fontFamily:const bool.fromEnvironment('QA_NO_FONT')?null:'ReferenceFont'),home:Scaffold(body:RepaintBoundary(key:const ValueKey('capture'),child:SingleChildScrollView(child:child)))));await tester.pumpAndSettle();}
 Future<void> picture(WidgetTester tester,String name)async{if(!Platform.isWindows)return;final b=tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('capture')));final image=await b.toImage(pixelRatio:1);final bytes=await image.toByteData(format:ui.ImageByteFormat.png);final file=File('../../../output/qa/screenshots/component-$name.png');await file.parent.create(recursive:true);await file.writeAsBytes(bytes!.buffer.asUint8List());}
 Widget cashier()=>QuickSettlement(venue:'venue',sw:true,refresh:(){},staff:[{'id':'juma','name':'Juma','sales':220000,'paid':150000,'previousDebt':15000}],bills:[{'id':'bill','staff':'juma','waiter':'Juma','number':'#001','table':'TM-1','due':85000}]);
 testWidgets('stock reference workspace navigation, destination and pagination',(tester)async{await mount(tester,StockManagerWorkspace(snapshot:fixture(),sw:true,refresh:()async{},notify:(_, {isError=false}){}),const Size(1440,1100));expect(find.text('STOCK MANAGER POS'),findsOneWidget);expect(tester.takeException(),isNull);await tester.runAsync(()=>picture(tester,'stock')); await tester.tap(find.text('Ingiza Mzigo'));await tester.pumpAndSettle();expect(find.text('INGIZA STOO KUU'),findsOneWidget);expect(tester.takeException(),isNull);await tester.tap(find.text('Hamisha Stoo (Kaunta / Jikoni)'));await tester.pumpAndSettle();expect(find.text('Eneo Linapokwenda'),findsOneWidget);expect(tester.takeException(),isNull);});
 testWidgets('cashier reference layout and full cash settlement balance',(tester)async{await mount(tester,cashier(),const Size(1440,1100));expect(find.text('POKEA MALIPO'),findsOneWidget);expect(find.text('Weka Zote'),findsNWidgets(2));expect(tester.takeException(),isNull);await tester.runAsync(()=>picture(tester,'cashier')); await tester.tap(find.text('Weka Zote').first);await tester.pump();expect(find.text('0 /='),findsWidgets);expect(tester.takeException(),isNull);});
 testWidgets('cashier remains usable on phone width',(tester)async{await mount(tester,cashier(),const Size(390,844));expect(tester.takeException(),isNull);await tester.runAsync(()=>picture(tester,'cashier-phone')); });
 testWidgets('counter blind count never shows expected stock or variance',(tester)async{await mount(tester,BlindCounterWorkspace(snapshot:fixture(),sw:true,opening:false,refresh:()async{},notify:(_, {isError=false}){}),const Size(1440,1100));expect(find.text('MFUMO'),findsNothing);expect(find.text('TOFAUTI'),findsNothing);expect(find.textContaining('Match Current Stock'),findsNothing);expect(find.text('TUMA HESABU'),findsOneWidget);expect(tester.takeException(),isNull);await tester.runAsync(()=>picture(tester,'blind-count')); });
 test('Classic Lounge bill produces an 80mm PDF with logo',()async{final bytes=await BarBill.pdf({'venue':'Magical Lounge','number':'MG-261221-001','table':'TM-02','waiter':'QA Waiter','time':'2026-12-21T00:00:00Z','paid':false,'total':36000,'balance':36000,'items':[{'qty':2,'name':'Kuku Choma','amount':30000},{'qty':2,'name':'Safari Lager','amount':6000}]},0);expect(bytes.length,greaterThan(5000));if(Platform.isWindows){final file=File('../../../output/qa/classic-lounge-bill.pdf');await file.parent.create(recursive:true);await file.writeAsBytes(bytes);}});
}

