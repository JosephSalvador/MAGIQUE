import 'dart:convert';
import 'bar_offline_journal.dart';

/// Deterministic view of the existing secure journal over a server checkpoint.
/// It never stores credentials or claims that a local entry was server-confirmed.
class BarLocalCashier {
  static List<Map<String, dynamic>> rows(dynamic value) => (value as List? ?? [])
      .whereType<Map>().map((v) => Map<String, dynamic>.from(v)).toList();
  static double amount(dynamic v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
  static String key(dynamic v) => '$v'.replaceAll('-', '').toLowerCase();
  static Map<String, dynamic> copy(Map<String, dynamic> value) => Map<String, dynamic>.from(jsonDecode(jsonEncode(value)) as Map);

  static Map<String, dynamic> project(Map<String, dynamic> base, List<BarJournalEntry> entries,
      String unit, String user, String server) {
    final result = copy(base);
    final applied = (result['appliedCommands'] as List? ?? []).map(key).toSet();
    final syncedOrders = result['syncedOrders'] as Map? ?? {};
    final bills = rows(result['bills']);
    // Orders recorded on this same terminal remain available after staff switches.
    for (final e in entries.where((e) => e.payload['unit'] == unit && e.payload['newLocalOrder'] == true &&
        !syncedOrders.containsKey(e.id))) {
      final order = e.payload['localOrder'];
      if (order is! Map || bills.any((b) => b['id'] == order['id'])) continue;
      bills.add({'id':order['id'],'number':order['orderNumber'],'waiterId':order['waiterUserId'],
        'waiterName':order['waiterName'],'table':order['tableOrTabLabel'],'createdAt':order['createdAt'] ?? e.occurredUtc.toIso8601String(),
        'total':order['totalAmountTzs'],'remaining':order['balanceDueTzs'],'items':order['items'] ?? [],'pendingSigned':false});
    }
    result['bills'] = bills;
    for (final e in entries.where((e) => e.operation == 'CashierCommand' && e.payload['unit'] == unit &&
        e.payload['cashierServer'] == server && !applied.contains(key(e.id)))) {
      final command = Map<String, dynamic>.from(e.payload['command'] as Map);
      apply(result, command, '${e.payload['localUser']}', '${e.payload['actorName']}', e.occurredUtc,
        managerAuthorized: const ['BarOperationsManager','BarSupervisor','GroupBarManager','DirectorOfOperations'].contains(e.payload['actorRole']));
    }
    rebuildWaiters(result);
    final manager = result['actor']?['isManager'] == true;
    result['receipts'] = rows(result['receipts']).where((r) => manager || r['cashierId'] == user).toList();
    result['requests'] = rows(result['requests']).where((r) => manager || r['requestedBy'] == user).toList();
    result['submissions'] = rows(result['submissions']).where((r) => manager || r['cashierId'] == user).toList();
    return result;
  }

  static void rebuildWaiters(Map<String,dynamic> state) {
    final bills = rows(state['bills']), waiters = rows(state['waiters']);
    for (final bill in bills) {
      if (!waiters.any((w) => w['id'] == bill['waiterId'])) waiters.add({'id':bill['waiterId'],'name':bill['waiterName']});
    }
    for(final w in waiters) {
      final own = bills.where((b) => b['waiterId'] == w['id']);
      w['total'] = own.fold<double>(0,(s,b)=>s+amount(b['total']));
      final excess = rows(state['submissions']).where((s)=>s['waiterId']==w['id'] && ['Open','PendingReview'].contains(s['status']))
          .expand((s)=>rows(s['entries'])).fold<double>(0,(s,e)=>s+amount(e['unallocated']));
      w['remaining'] = own.fold<double>(0,(s,b)=>s+amount(b['remaining']))-excess;
    }
    state['waiters'] = waiters;
  }

  static Map<String,dynamic> apply(Map<String,dynamic> state, Map<String,dynamic> c,
      String actor, String actorName, DateTime time, {bool? managerAuthorized}) {
    final bills=rows(state['bills']), accounts=rows(state['accounts']), requests=rows(state['requests']);
    final receipts=rows(state['receipts']), submissions=rows(state['submissions']), closures=rows(state['closures']);
    final id='${c['requestId']}', waiter=c['waiterId'];
    final audit=rows(state['audit']);
    final when=time.toUtc().toIso8601String();
    void require(bool ok,String message) {if(!ok) throw StateError(message);}
    double positive() {final v=amount(c['amount']);require(v.isFinite&&v>0&&(v*100-(v*100).round()).abs()<0.00001,'Enter a positive amount with at most two decimals.');return v;}
    String method() {final m='${c['method']}';require(['Cash','M-Pesa','Mixx by Yas','Airtel Money','Card'].contains(m),'Select a payment method.');return m;}
    Map<String,dynamic> account() {
      if(c['accountId']!=null) {
        final a=accounts.where((a)=>a['id']==c['accountId']).firstOrNull;
        require(a!=null,'Account is not in the local checkpoint.');return a!;
      }
      final name='${c['accountName']??''}'.trim().replaceAll(RegExp(r'\s+'),' ');
      require(name.isNotEmpty&&name.length<=150,'Enter an account name.');
      var a=accounts.where((a)=>'${a['name']}'.toLowerCase()==name.toLowerCase()).firstOrNull;
      if(a==null){a={'id':id,'name':name,'total':0,'bills':[]};accounts.add(a);}return a;
    }
    Map<String,dynamic> submission() {
      require(waiter!=null,'Select a waiter.');
      var s=submissions.where((s)=>s['waiterId']==waiter&&['Open','PendingReview'].contains(s['status'])).firstOrNull;
      if(s!=null){require(s['cashierId']==actor,'Another cashier has this submission.');require(s['status']=='Open','Submission awaits manager review.');return s;}
      final own=bills.where((b)=>b['waiterId']==waiter).firstOrNull;require(own!=null,'No locally available bills for this waiter.');
      s={'id':id,'waiterId':waiter,'waiterName':own!['waiterName'],'cashierId':actor,'cashierName':actorName,
        'status':'Open','createdAt':when,'difference':0,'entries':[]};submissions.add(s);return s;
    }
    Map<String,dynamic> receipt(String kind,String m,double value,{Map<String,dynamic>? s,Map<String,dynamic>? a,double excess=0}) {
      final r={'id':id,'clientRequestId':id,'cashierId':actor,'cashierName':actorName,'kind':kind,'method':m,
        'amount':value,'reference':c['reference'],'createdAt':when,'localPending':true,'submissionId':s?['id'],
        'waiterId':s?['waiterId'],'waiterName':s?['waiterName'],'accountId':a?['id'],'accountName':a?['name'],'unallocated':excess};
      receipts.add(r);if(s!=null)s['entries']=[...rows(s['entries']),r];return r;
    }
    Map<String,dynamic> request(String type,double value,String reason,{Map<String,dynamic>? s,Map<String,dynamic>? a,List<String>? ids}) {
      final r={'id':id,'clientRequestId':id,'type':type,'amount':value,'reason':reason,'status':'Pending',
        'requestedBy':actor,'requestedByName':actorName,'createdAt':when,'submissionId':s?['id'],
        'accountId':a?['id'],'orderIds':ids??[],'resourceId':c['resourceId'],'localPending':true};requests.add(r);return r;
    }
    Map<String,dynamic> result={'success':true,'savedLocally':true};
    switch(c['operation']) {
      case 'CreateAccount':result['account']=account();
      case 'AddPayment':
        final value=positive(), m=method(), s=submission();var left=value;
        for(final b in bills.where((b)=>b['waiterId']==waiter&&b['pendingSigned']!=true)){
          final take=left<amount(b['remaining'])?left:amount(b['remaining']);
          if(take<=0)continue;b['remaining']=amount(b['remaining'])-take;left-=take;
        }
        result['receipt']=receipt('WaiterPayment',m,value,s:s,excess:left);
      case 'SignBills':
        final s=submission(), ids=(c['orderIds']as List? ?? []).map((x)=>'$x').toList();
        final chosen=bills.where((b)=>ids.contains(b['id'])&&b['waiterId']==waiter).toList();
        require(ids.isNotEmpty&&chosen.length==ids.toSet().length&&chosen.every((b)=>amount(b['remaining'])>0&&b['pendingSigned']!=true),'Select available signed bills.');
        final a=account(), value=chosen.fold<double>(0,(s,b)=>s+amount(b['remaining']));
        for(final b in chosen){b['pendingSigned']=true;}
        result['request']=request('SignedBill',value,'Signed bills → ${a['name']}',s:s,a:a,ids:ids);
      case 'PayDebt':
        final a=account(),value=positive(),m=method();require(value<=amount(a['total']),'Payment exceeds the account debt.');
        var left=value;final debts=rows(a['bills'])..sort((a,b)=>'${a['createdAt']}'.compareTo('${b['createdAt']}'));
        for(final b in debts){final take=left<amount(b['remaining'])?left:amount(b['remaining']);b['remaining']=amount(b['remaining'])-take;left-=take;}
        a['bills']=debts;a['total']=amount(a['total'])-value;result['receipt']=receipt('DebtPayment',m,value,a:a);result['remaining']=a['total'];
      case 'FinishSubmission':
        final s=submission();require(rows(s['entries']).isNotEmpty,'Record a submission first.');
        require(!requests.any((r)=>r['submissionId']==s['id']&&r['status']=='Pending'),'Resolve pending manager approvals first.');
        final difference=bills.where((b)=>b['waiterId']==waiter).fold<double>(0,(s,b)=>s+amount(b['remaining']))-
          rows(s['entries']).fold<double>(0,(s,e)=>s+amount(e['unallocated']));
        if(difference!=0&&'${c['reason']??''}'.trim().isEmpty)return {'success':false,'requiresReason':true,'difference':difference};
        s['difference']=difference;s['status']=difference==0?'Confirmed':'PendingReview';
        if(difference!=0){request('Difference',difference,'${c['reason']}',s:s)['expectedDifference']=difference;}
        else{s['closedAt']=when;}result['submission']=s;result['difference']=difference;
      case 'Request':
        final type='${c['type']}',reason='${c['reason']??''}'.trim();
        require(['Expense','Discount','Correction','CancelBill','PaymentReversal','DebtWriteOff'].contains(type)&&reason.isNotEmpty&&reason.length<=500,'Select a request type and enter its reason.');
        if(['Expense','Discount','Correction','DebtWriteOff'].contains(type))positive();
        require(type=='Expense'||c['resourceId']!=null,'Select the affected record.');result['request']=request(type,amount(c['amount']),reason);
      case 'Decide':
        require(managerAuthorized ?? (state['actor']?['isManager']==true),'Manager authorization required.');
        final r=requests.where((r)=>r['id']==c['resourceId']).firstOrNull;
        require(r!=null&&r['status']=='Pending','Request is unavailable.');require(r!['requestedBy']!=actor,'You cannot approve your own request.');
        require('${c['decision']??''}'.trim().isNotEmpty,'Enter the decision reason.');
        final approve=c['approve']==true;
        if(approve){
          if(r['type']=='SignedBill'){
            final s=submissions.firstWhere((s)=>s['id']==r['submissionId']);final a=accounts.firstWhere((a)=>a['id']==r['accountId']);
            final chosen=bills.where((b)=>(r['orderIds']as List).contains(b['id'])).toList();
            require(chosen.fold<double>(0,(s,b)=>s+amount(b['remaining']))==amount(r['amount']),'Bill balance changed.');
            final debts=rows(a['bills']);for(final b in chosen){debts.add({'id':b['id'],'orderId':b['id'],'number':b['number'],'original':b['remaining'],'remaining':b['remaining'],'createdAt':when});b['remaining']=0;b['pendingSigned']=false;}
            a['bills']=debts;a['total']=amount(a['total'])+amount(r['amount']);
            final signed={'id':r['id'],'clientRequestId':r['clientRequestId'],'cashierId':r['requestedBy'],'cashierName':r['requestedByName'],
              'waiterId':s['waiterId'],'waiterName':s['waiterName'],'kind':'SignedBill','method':'Signed bill','amount':r['amount'],
              'accountId':a['id'],'accountName':a['name'],'createdAt':when,'localPending':true};
            receipts.add(signed);s['entries']=[...rows(s['entries']),signed];
          }else if(r['type']=='Difference'){
            final s=submissions.firstWhere((s)=>s['id']==r['submissionId']);s['status']='ConfirmedWithDifference';s['closedAt']=when;
          }else if(['Discount','Correction'].contains(r['type'])){
            final b=bills.firstWhere((b)=>b['id']==r['resourceId']);require(amount(r['amount'])<=amount(b['remaining']),'Adjustment exceeds unpaid amount.');
            b['remaining']=amount(b['remaining'])-amount(r['amount']);b['total']=amount(b['total'])-amount(r['amount']);
          }else if(r['type']=='DebtWriteOff'){
            final a=accounts.firstWhere((a)=>a['id']==r['resourceId']);require(amount(r['amount'])<=amount(a['total']),'Write-off exceeds debt.');
            var left=amount(r['amount']);final debts=rows(a['bills']);for(final b in debts){final take=left<amount(b['remaining'])?left:amount(b['remaining']);b['remaining']=amount(b['remaining'])-take;b['writtenOff']=amount(b['writtenOff'])+take;left-=take;}
            a['bills']=debts;a['total']=amount(a['total'])-amount(r['amount']);
          }else if(r['type']=='CancelBill'){
            final b=bills.firstWhere((b)=>b['id']==r['resourceId']);require(amount(b['total'])==amount(b['remaining']),'Resolve payments before cancellation.');b['remaining']=0;b['total']=0;b['cancelledLocally']=true;
          }else if(r['type']=='PaymentReversal'){
            // The authoritative payment allocation is retained by the server. Keep
            // the decision pending sync rather than inventing a local allocation.
            r['executionPendingSync']=true;
          }
        }else{
          if(r['type']=='SignedBill')for(final b in bills.where((b)=>(r['orderIds']as List).contains(b['id']))){b['pendingSigned']=false;}
          if(r['type']=='Difference')submissions.firstWhere((s)=>s['id']==r['submissionId'])['status']='Open';
        }
        r.addAll({'status':approve?'Approved':'Rejected','decidedBy':actor,'decidedByName':actorName,'decidedAt':when,'decision':c['decision'],'localPending':true});result['request']=r;
      case 'PayExpense':
        final r=requests.where((r)=>r['id']==c['resourceId']&&r['requestedBy']==actor&&r['type']=='Expense').firstOrNull;
        require(r!=null&&r['status']=='Approved','Expense must be approved and not already paid.');r!['status']='Paid';result['receipt']=receipt('Expense',method(),amount(r['amount']));
      case 'FinishWork':
        require(!submissions.any((s)=>s['cashierId']==actor&&['Open','PendingReview'].contains(s['status']))&&
          !requests.any((r)=>r['requestedBy']==actor&&(r['status']=='Pending'||r['type']=='Expense'&&r['status']=='Approved')),'Resolve submissions and approvals before closing.');
        final close={'id':id,'cashierId':actor,'cashierName':actorName,'fromUtc':closures.where((c)=>c['cashierId']==actor).lastOrNull?['toUtc']??when,'toUtc':when,'localPending':true};closures.add(close);result['close']=close;
      default:throw StateError('Unsupported cashier operation.');
    }
    audit.add({'actorId':actor,'actorName':actorName,'action':c['operation'],'resourceId':id,'createdAt':when,'localPending':true});
    state.addAll({'bills':bills,'accounts':accounts,'requests':requests,'receipts':receipts,'submissions':submissions,'closures':closures,'audit':audit});
    rebuildWaiters(state);return result;
  }
}
