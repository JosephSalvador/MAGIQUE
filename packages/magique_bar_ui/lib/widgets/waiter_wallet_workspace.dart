import 'package:flutter/material.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';
import 'package:magique_hardware/services/bar_bill.dart';
import 'reference_pos_style.dart';
import 'settlement_tools.dart';
import 'table_bill_dialog.dart';
class WaiterWalletWorkspace extends StatefulWidget{
 final String venue;final bool sw;final BarWorkspaceSnapshot? snapshot;final VoidCallback refresh;
 const WaiterWalletWorkspace({super.key,required this.venue,required this.sw,required this.refresh,this.snapshot});
 @override State<WaiterWalletWorkspace> createState()=>_WaiterWalletWorkspaceState();
}
class _WaiterWalletWorkspaceState extends State<WaiterWalletWorkspace>{
 Map<String,dynamic> data={};bool loading=true;String search='';
 String t(String a,String b)=>widget.sw?a:b;
 @override void initState(){super.initState();load();}
 Future<void> load()async{final result=await ApiService.barControls(widget.venue,action:'role-summary',body:{});if(mounted)setState((){data=result;loading=false;});}
 Future<void> open(Map<String,dynamic> row)async{
  final order=widget.snapshot?.activeOrders.where((o)=>o.id==row['id']).firstOrNull;
  if(order!=null){await TableBillDialog.show(context,order:order,venue:widget.venue,sw:widget.sw,refresh:widget.refresh);return;}
  if(row['items'] is! List){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(t('Sasisha oda ili kuchapisha bili.','Refresh orders to print the bill.'))));return;}
  try{await BarBill.printCustomerBill({'venue':'Magical Lounge','number':row['number'],'table':row['detail'],'waiter':data['name'],'time':row['time']??DateTime.now().toUtc().toIso8601String(),'receipt':false,'paid':row['status']=='Paid','total':row['amount'],'balance':(row['amount'] as num)-(row['paid'] as num? ??0),'items':row['items']});}
  catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}
 }
 @override Widget build(BuildContext context){
 final orders=(data['orders'] as List? ??[]).cast<Map<String,dynamic>>();
 final payments=(data['payments'] as List? ??[]).cast<Map<String,dynamic>>();
 num sum(List<Map<String,dynamic>> rows,String field)=>rows.fold<num>(0,(n,r)=>n+(r[field] as num? ??0));
 final due=sum((data['outstanding'] as List? ??[]).cast<Map<String,dynamic>>(),'amount');
 return Theme(data:ReferencePos.theme(context),child:Container(color:ReferencePos.background,padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,mainAxisSize:MainAxisSize.min,children:[
  ReferencePos.card(Padding(padding:const EdgeInsets.all(18),child:Wrap(spacing:18,runSpacing:12,alignment:WrapAlignment.spaceBetween,crossAxisAlignment:WrapCrossAlignment.center,children:[
   Column(crossAxisAlignment:CrossAxisAlignment.start,children:[ReferencePos.badge(t('Wallet Binafsi ya Mhudumu','My Waiter Wallet'),ReferencePos.blue),const SizedBox(height:6),Text(data['name']?.toString()??t('Wallet Yangu','My Wallet'),style:const TextStyle(fontSize:22,fontWeight:FontWeight.w800))]),
   RoleSummaryReport(unit:widget.venue,sw:widget.sw,expanded:true),IconButton(onPressed:load,icon:const Icon(Icons.refresh))]))),
  if(loading)const LinearProgressIndicator(),if(data['error']!=null)Text(data['error'].toString(),style:const TextStyle(color:ReferencePos.red)),
  if(data['offline']==true)Padding(padding:const EdgeInsets.all(12),child:Text(t('Taarifa za kifaa hiki. Malipo na madeni ya server yatahakikiwa mtandao ukirudi.','This device only. Server payments and debts are verified after reconnection.'))),
  const SizedBox(height:16),ReferencePos.responsiveRow([
   ReferencePos.metric(t('Oda Zangu Leo','My Orders Today'),BarBill.money(sum(orders,'amount'))),
   ReferencePos.metric(t('Nimeshakabidhi Keshia','Collected by Cashier'),BarBill.money(sum(payments,'amount')),color:ReferencePos.green),
   ReferencePos.metric(t('Salio Linalonidai','Outstanding Balance'),BarBill.money(due),color:ReferencePos.red),
  ]),const SizedBox(height:18),
  ReferencePos.card(Column(children:[
   ReferencePos.heading(t('Oda Zangu Zote (Leo)','All My Orders (Today)'),dark:true),
   Padding(padding:const EdgeInsets.all(14),child:TextField(decoration:InputDecoration(hintText:t('Tafuta oda au meza...','Search order or table...'),prefixIcon:const Icon(Icons.search)),onChanged:(v)=>setState(()=>search=v.toLowerCase()))),
   MagiqueDataTable<Map<String,dynamic>>(items:orders.where((o)=>'${o['number']} ${o['detail']}'.toLowerCase().contains(search)).toList(),itemId:(o)=>o['id']?.toString()??o['number'].toString(),isSwahili:widget.sw,initialPageSize:10,availablePageSizes:const [10,25,50],showDensityToggle:false,onRowTap:open,columns:[
    MagiqueTableColumn(id:'number',label:t('ODA','ORDER'),cellBuilder:(_,o)=>Text(o['number'].toString())),
    MagiqueTableColumn(id:'table',label:t('MEZA','TABLE'),cellBuilder:(_,o)=>Text(o['detail']?.toString()??'')),
    MagiqueTableColumn(id:'amount',label:t('KIASI','AMOUNT'),cellBuilder:(_,o)=>Text(BarBill.money(o['amount'] as num? ??0))),
    MagiqueTableColumn(id:'status',label:t('HALI','STATUS'),cellBuilder:(_,o)=>ReferencePos.badge(o['status']=='Paid'?t('Imelipwa','Paid'):t('Haijalipwa','Unpaid'),o['status']=='Paid'?ReferencePos.green:ReferencePos.red)),
    MagiqueTableColumn(id:'bill',label:t('BILI','BILL'),isActionColumn:true,cellBuilder:(_,o)=>IconButton(tooltip:t('Angalia / Print Bili','View / Print Bill'),onPressed:()=>open(o),icon:const Icon(Icons.print_outlined))),
   ])])),const SizedBox(height:18),
  ReferencePos.card(Column(children:[ReferencePos.heading(t('Makabidhiano Yangu','My Handovers'),dark:true),
   MagiqueDataTable<Map<String,dynamic>>(items:payments,itemId:(o)=>payments.indexOf(o).toString(),isSwahili:widget.sw,columns:[
    MagiqueTableColumn(id:'ref',label:t('BILI','BILL'),cellBuilder:(_,p)=>Text(p['number'].toString())),
    MagiqueTableColumn(id:'cashier',label:t('KESHIA','CASHIER'),cellBuilder:(_,p)=>Text(p['cashier']?.toString()??'')),
    MagiqueTableColumn(id:'method',label:t('NJIA','METHOD'),cellBuilder:(_,p)=>Text(p['detail'].toString())),
    MagiqueTableColumn(id:'amount',label:'TZS',cellBuilder:(_,p)=>Text(BarBill.money(p['amount'] as num))),
   ])])),
 ])));
 }
}
