import '../lib/core/services/bar_table_allocation.dart';
void main() {
  final now = DateTime.utc(2026,12,20,12);
  final data = <String,dynamic>{
    'tablePlan':{'untilUtc':'2026-12-21T03:00:00Z','assignments':{'A':['1'],'B':['2']}},
    'zones':[{'tables':[{'id':'1','label':'TM01'},{'id':'2','label':'TM02'}]}]
  };
  for (final code in ['A','B']) {
    final table = terminalFloor(data,code,now)['zones'].first['tables'].single;
    assert(table['label']==(code=='A'?'TM01':'TM02'));
  }
  assert(assignedTables(data,'C',now).isEmpty);
  assert(assignedTables(data,'A',now.add(const Duration(days:1))).isEmpty);
  assert(data['zones'].first['tables'].length==2);
  print('POS allocation checks passed');
}
