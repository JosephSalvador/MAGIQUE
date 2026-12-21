import 'package:flutter/material.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_core/core/services/api_service.dart';

/// Records finished portions directly, without inventing ingredient recipes.
class PreparedFoodStock extends StatelessWidget {
  final BarWorkspaceSnapshot snapshot;
  final bool sw;
  final Future<void> Function() refresh;
  const PreparedFoodStock({super.key, required this.snapshot, required this.sw, required this.refresh});
  @override
  Widget build(BuildContext context) => TextButton.icon(
    icon: const Icon(Icons.restaurant),
    label: Text(sw ? 'Idadi iliyopikwa' : 'Prepared portions'),
    onPressed: snapshot.businessUnitId == null ? null : () async {
      final products = snapshot.products.where((p) => p.isPortion && !p.isStockMaterial).toList();
      String? selected; String? error; bool saving = false;
      final quantity = TextEditingController(); final pin = TextEditingController();
      final saved = await showDialog<bool>(context: context, builder: (dialogContext) => StatefulBuilder(builder: (_, update) => AlertDialog(
        title: Text(sw ? 'Ingiza idadi iliyopikwa' : 'Receive prepared portions'),
        content: SizedBox(width: 420, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<String>(isExpanded: true, decoration: InputDecoration(labelText: sw ? 'Chakula' : 'Food'), items: [for(final p in products) DropdownMenuItem(value:p.id,child:Text(p.name))], onChanged:saving ? null : (v)=>update(()=>selected=v)),
          const SizedBox(height: 12),
          TextField(controller:quantity,keyboardType:TextInputType.number,decoration:InputDecoration(labelText:sw?'Idadi ya sahani / vipande':'Number of plates / pieces')),
          const SizedBox(height:12),
          TextField(controller:pin,obscureText:true,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'PIN')),
          if(error!=null) Padding(padding:const EdgeInsets.only(top:12),child:Text(error!,style:const TextStyle(color:Colors.red))),
        ]))), actions:[TextButton(onPressed:saving?null:()=>Navigator.pop(dialogContext,false),child:Text(sw?'Ghairi':'Cancel')), FilledButton(onPressed:saving?null:()async{
          final count=int.tryParse(quantity.text)??0;
          if(selected==null||count<=0||pin.text.isEmpty){update(()=>error=sw?'Chagua chakula, idadi na PIN.':'Choose food, quantity and PIN.');return;}
          update(()=>saving=true);
          final result=await ApiService.kitchenBatches(snapshot.businessUnitId!,batch:{'productId':selected,'inputQuantity':count,'unit':'PORTION','portions':count,'pin':pin.text});
          if(!dialogContext.mounted)return;
          if(result['error']!=null){update((){saving=false;error=result['error'].toString();});return;}
          Navigator.pop(dialogContext,true);
        },child:Text(saving?(sw?'Inahifadhi...':'Saving...'):(sw?'Hifadhi':'Save')))])));
      quantity.dispose(); pin.dispose();
      if(saved==true)await refresh();
    });
}
