import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';
import '../bar_ui_kit.dart';
import 'reference_pos_style.dart';
class BlindCounterWorkspace extends StatefulWidget{
 final BarWorkspaceSnapshot snapshot;final bool sw,opening;final Future<void> Function() refresh;final void Function(String message,{bool isError}) notify;
 const BlindCounterWorkspace({super.key,required this.snapshot,required this.sw,required this.opening,required this.refresh,required this.notify});
 @override State<BlindCounterWorkspace> createState()=>_BlindCounterWorkspaceState();
}
class _BlindCounterWorkspaceState extends State<BlindCounterWorkspace>{
 String? station;String search='',filter='all';bool busy=false;
 final counts=<String,TextEditingController>{};final opened=<String,double>{};
 final cash=TextEditingController(text:'0');
 String t(String a,String b)=>widget.sw?a:b;
 @override void initState(){super.initState();station=widget.snapshot.stations.where((s)=>!['Kitchen','Chipsi','Shisha'].contains(s.stationType)).firstOrNull?.id;restore();}
 String get key=>'blind-physical-${ApiService.currentUserId}-${widget.snapshot.businessUnitId}-$station-${widget.opening}';
 Future<void> restore()async{final raw=(await SharedPreferences.getInstance()).getString(key);if(raw==null||!mounted)return;final value=jsonDecode(raw) as Map<String,dynamic>;setState((){for(final e in (value['counts'] as Map).entries){counts[e.key.toString()]=TextEditingController(text:e.value.toString());}for(final e in (value['open'] as Map? ??{}).entries){opened[e.key.toString()]=(e.value as num).toDouble();}});}
 Future<void> draft()async{await (await SharedPreferences.getInstance()).setString(key,jsonEncode({'counts':{for(final e in counts.entries)e.key:e.value.text},'open':opened}));if(mounted)widget.notify(t('Rasimu imehifadhiwa kwenye kifaa hiki.','Draft saved on this device.'));}
 @override void dispose(){cash.dispose();for(final c in counts.values){c.dispose();}super.dispose();}
 Future<void> submit(List<BarCatalogItem> products)async{
  final chosen=products.where((p)=>counts[p.id]?.text.trim().isNotEmpty==true).toList();
  if(station==null||chosen.isEmpty||chosen.any((p)=>(int.tryParse(counts[p.id]!.text)??-1)<0)){widget.notify(t('Ingiza idadi halisi sahihi.','Enter valid physical counts.'),isError:true);return;}
  if(ApiService.usingLocalBarWorkspace){await draft();if(mounted)widget.notify(t('Rasimu imehifadhiwa. Unganisha mtandao kutuma hesabu.','Draft saved. Connect to submit the physical count.'),isError:true);return;}
  final pin=await BarClassic.promptPin(context,title:t('Thibitisha Hesabu','Confirm Count'),subtitle:t('PIN yako','Your PIN'),isSwahili:widget.sw);
  if(pin==null||!mounted)return;
  setState(()=>busy=true);
  final lines=[for(final p in chosen){'barProductId':p.id,'countedSealedUnits':int.parse(counts[p.id]!.text),'countedEmptyBottles':0,'measureMethod':p.isBottleAndTot?'VisualSlider':'None',if(p.isBottleAndTot)'visualOpenFraction':opened[p.id]??0}];
  final result=widget.opening?await ApiService.openBarShift(barStationId:station!,openingCashFloatTzs:double.tryParse(cash.text)??0,lines:lines,pin:pin):await ApiService.completeBarShiftHandover(barStationId:station!,lines:lines,pin:pin);
  if(!mounted)return;setState(()=>busy=false);
  if(result['success']==true){widget.notify(t('Hesabu imepokelewa.','Count received.'));await widget.refresh();}
  else{widget.notify(result['error']?.toString()??'Failed',isError:true);}
 }
 @override Widget build(BuildContext context){
  final all=widget.snapshot.products.where((p)=>!p.isPortion&&!p.isStockMaterial&&(p.defaultStationId==station||p.stationSealedUnits.containsKey(station))).toList();
  final rows=all.where((p)=>p.name.toLowerCase().contains(search)&&(filter=='all'||(filter=='counted')==(counts[p.id]?.text.isNotEmpty==true))).toList();
  final counted=all.where((p)=>counts[p.id]?.text.isNotEmpty==true).length;
  return Theme(data:ReferencePos.theme(context),child:ReferencePos.card(Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   ReferencePos.heading(t('Ingiza Idadi Uliyohesabu','Enter Your Physical Count'),dark:true),
   Padding(padding:const EdgeInsets.all(18),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    Text(t('Hesabu bidhaa zilizopo kauntani, kisha ingiza idadi halisi.','Count the products on the shelf and enter the actual quantities.')),
    const SizedBox(height:14),DropdownButtonFormField<String>(initialValue:station,isExpanded:true,decoration:InputDecoration(labelText:t('Kaunta','Counter')),
      items:[for(final s in widget.snapshot.stations.where((s)=>!['Kitchen','Chipsi','Shisha'].contains(s.stationType)))DropdownMenuItem(value:s.id,child:Text(s.name))],onChanged:busy?null:(v){setState((){station=v;counts.clear();opened.clear();});restore();}),
    if(widget.opening)...[const SizedBox(height:12),TextField(controller:cash,keyboardType:TextInputType.number,decoration:InputDecoration(labelText:t('Chenji ya Kufungua (TZS)','Opening Float (TZS)')))],
    const SizedBox(height:14),Wrap(spacing:10,runSpacing:10,children:[SizedBox(width:300,child:TextField(decoration:InputDecoration(prefixIcon:const Icon(Icons.search),hintText:t('Tafuta bidhaa...','Search products...')),onChanged:(v)=>setState(()=>search=v.toLowerCase()))),
      for(final option in [('all',t('Zote','All')),('pending',t('Bado Kuhesabiwa','Not Counted')),('counted',t('Zimehesabiwa','Counted'))])ChoiceChip(label:Text(option.$2),selected:filter==option.$1,onSelected:(_)=>setState(()=>filter=option.$1))]),
   ])),
   MagiqueDataTable<BarCatalogItem>(items:rows,itemId:(p)=>p.id,isSwahili:widget.sw,initialPageSize:10,availablePageSizes:const [10,25,50],showDensityToggle:false,columns:[
    MagiqueTableColumn(id:'name',label:t('BIDHAA','PRODUCT'),cellBuilder:(_,p)=>Text(p.name,style:const TextStyle(fontWeight:FontWeight.w800))),
    MagiqueTableColumn(id:'unit',label:t('KIPIMO','UNIT'),cellBuilder:(_,p)=>Text(p.unitType)),
    MagiqueTableColumn(id:'count',label:t('CHUPA ZILIZOFUNGWA','SEALED UNITS'),cellBuilder:(_,p)=>SizedBox(width:120,child:TextField(controller:counts.putIfAbsent(p.id,()=>TextEditingController()),enabled:!busy,keyboardType:TextInputType.number,onChanged:(_)=>setState((){})))),
    MagiqueTableColumn(id:'opened',label:t('CHUPA ILIYOFUNGULIWA','OPEN BOTTLE'),cellBuilder:(_,p)=>p.isBottleAndTot?DropdownButton<double>(value:opened[p.id]??0,items:[for(final level in [(0.0,t('Hakuna','None')),(.25,t('Robo','Quarter')),(.5,t('Nusu','Half')),(.75,t('Robo Tatu','Three Quarters')),(1.0,t('Imejaa','Full'))])DropdownMenuItem(value:level.$1,child:Text(level.$2))],onChanged:busy?null:(v)=>setState(()=>opened[p.id]=v!)):const Text('—')),
    MagiqueTableColumn(id:'status',label:t('HALI','STATUS'),cellBuilder:(_,p)=>ReferencePos.badge(counts[p.id]?.text.isNotEmpty==true?t('Imehesabiwa','Counted'):t('Bado','Pending'),counts[p.id]?.text.isNotEmpty==true?ReferencePos.green:ReferencePos.amber)),
   ]),
   Padding(padding:const EdgeInsets.all(18),child:Wrap(spacing:12,runSpacing:12,crossAxisAlignment:WrapCrossAlignment.center,children:[
    Text(t('Bidhaa $counted kati ya ${all.length} zimehesabiwa','$counted of ${all.length} products counted'),style:const TextStyle(fontWeight:FontWeight.w800)),
    OutlinedButton(onPressed:busy?null:draft,child:Text(t('Hifadhi Rasimu','Save Draft'))),FilledButton(onPressed:busy?null:()=>submit(all),child:Text(busy?'...':t('TUMA HESABU','SUBMIT COUNT'))),
   ])),Padding(padding:const EdgeInsets.fromLTRB(18,0,18,18),child:Text(t('Baada ya kutuma, mkuu wa stoo ataona ulinganisho.','The store manager reviews the comparison after submission.'),style:const TextStyle(fontSize:12,color:ReferencePos.muted))),
  ])));
 }
}
