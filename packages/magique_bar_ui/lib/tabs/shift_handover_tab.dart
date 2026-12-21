import 'package:flutter/material.dart';
import 'package:magique_core/core/models/bar_models.dart';
import '../widgets/blind_counter_workspace.dart';
import '../widgets/stock_count_review.dart';

enum ShiftAuditMode { open, close }
class ShiftHandoverTab extends StatelessWidget {
 final BarWorkspaceSnapshot snapshot; final ShiftAuditMode mode; final bool isSwahili,canApproveBreakage;
 final Future<void> Function() onRefresh; final void Function(String message,{bool isError}) onNotify;
 const ShiftHandoverTab({super.key,required this.snapshot,this.mode=ShiftAuditMode.open,required this.isSwahili,
 required this.canApproveBreakage,required this.onRefresh,required this.onNotify});
 @override Widget build(BuildContext context) => canApproveBreakage && mode==ShiftAuditMode.close
 ? StockCountReview(snapshot:snapshot,sw:isSwahili)
 : BlindCounterWorkspace(key:ValueKey('${mode.name}-${snapshot.businessUnitId}'),snapshot:snapshot,sw:isSwahili,
 opening:mode==ShiftAuditMode.open,refresh:onRefresh,notify:onNotify);
}
