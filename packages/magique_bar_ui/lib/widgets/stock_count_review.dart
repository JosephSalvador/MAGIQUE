import 'package:flutter/material.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_hardware/services/bar_bill.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';
import 'reference_pos_style.dart';
class StockCountReview extends StatefulWidget{
 final BarWorkspaceSnapshot snapshot;final bool sw;
 const StockCountReview({super.key,required this.snapshot,required this.sw});
 @override State<StockCountReview> createState()=>_StockCountReviewState();
}
class _StockCountReviewState extends State<StockCountReview>{
 String? selected;bool differences=false;String search='';
 String t(String a,String b)=>widget.sw?a:b;
 @override Widget build(BuildContext context){
 final shifts=widget.snapshot.recentShifts.where((s)=>s.closedAt!=null).toList();
 final shift=shifts.where((s)=>s.id==selected).firstOrNull??shifts.firstOrNull;
 final lines=shift?.lines??[];
 final rows=lines.where((l)=>(!differences||(l['varianceUnits'] as num? ??0)!=0)&&l['productName'].toString().toLowerCase().contains(search)).toList();
 Future<void> export(String format)=>BarBill.report('Hesabu ya Zamu - ${shift?.stationName??''}',
  ['Bidhaa','Mfumo','Physical','Tofauti','Hasara'],[for(final l in lines)[l['productName'].toString(),'${l['expectedSealedUnits']}','${l['countedSealedUnits']}','${l['varianceUnits']}','${l['varianceCostTzs']}']],format);
 return ReferencePos.card(Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
  ReferencePos.heading(t('Ukaguzi wa Hesabu Zilizotumwa','Review Submitted Physical Counts')),
  Padding(padding:const EdgeInsets.all(18),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   DropdownButtonFormField<String>(initialValue:shift?.id,isExpanded:true,decoration:InputDecoration(labelText:t('Chagua Hesabu / Zamu','Select Count / Shift')),
    items:[for(final s in shifts)DropdownMenuItem(value:s.id,child:Text('${s.stationName} - ${s.outgoingUserName} - ${s.shiftCode}'))],onChanged:(v)=>setState(()=>selected=v)),
   const SizedBox(height:16),ReferencePos.responsiveRow([
    ReferencePos.metric(t('Zimehesabiwa','Counted'),'${lines.length}'),
    ReferencePos.metric(t('Zenye Tofauti','Differences'),'${lines.where((l)=>(l['varianceUnits'] as num? ??0)!=0).length}',color:ReferencePos.amber),
    ReferencePos.metric(t('Upungufu (TZS)','Shortage (TZS)'),BarBill.money(shift?.totalVarianceCostTzs??0),color:ReferencePos.red),
   ]),const SizedBox(height:16),
   Wrap(spacing:12,runSpacing:12,children:[SizedBox(width:300,child:TextField(decoration:InputDecoration(prefixIcon:const Icon(Icons.search),hintText:t('Tafuta bidhaa','Search products')),onChanged:(v)=>setState(()=>search=v.toLowerCase()))),
    FilterChip(label:Text(t('Zenye Tofauti','Differences Only')),selected:differences,onSelected:(v)=>setState(()=>differences=v))]),
   if(shift==null)Padding(padding:const EdgeInsets.all(24),child:Text(t('Hakuna hesabu iliyotumwa bado.','No submitted counts yet.'))),
  ])),
  MagiqueDataTable<Map<String,dynamic>>(items:rows,itemId:(l)=>l['barProductId'].toString(),isSwahili:widget.sw,initialPageSize:10,availablePageSizes:const [10,25,50],showDensityToggle:false,columns:[
   MagiqueTableColumn(id:'name',label:t('BIDHAA','PRODUCT'),cellBuilder:(_,l)=>Text(l['productName'])),
   MagiqueTableColumn(id:'expected',label:t('MFUMO','EXPECTED'),cellBuilder:(_,l)=>Text('${l['expectedSealedUnits']} + ${l['expectedOpenFraction']}')),
   MagiqueTableColumn(id:'physical',label:'PHYSICAL',cellBuilder:(_,l)=>Text('${l['countedSealedUnits']} + ${l['countedOpenFraction']}')),
   MagiqueTableColumn(id:'variance',label:t('TOFAUTI','VARIANCE'),cellBuilder:(_,l)=>ReferencePos.badge('${l['varianceUnits']}',(l['varianceUnits'] as num)==0?ReferencePos.green:ReferencePos.red)),
   MagiqueTableColumn(id:'cost',label:t('UPUNGUFU (TZS)','SHORTAGE (TZS)'),cellBuilder:(_,l)=>Text(BarBill.money(l['varianceCostTzs'] as num))),
  ]),
  Padding(padding:const EdgeInsets.all(18),child:Wrap(spacing:10,runSpacing:10,children:[
   for(final f in ['print','pdf','xlsx'])FilledButton.icon(onPressed:shift==null?null:()=>export(f),icon:Icon(f=='print'?Icons.print_outlined:Icons.download),label:Text(f=='print'?'Print 80mm':f=='pdf'?'PDF':'Excel')),
  ])),
 ]));
 }
}
