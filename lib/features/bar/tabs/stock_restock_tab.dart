import 'package:flutter/material.dart';
import '../../../core/services/api_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens/design_tokens.dart';
import '../bar_models.dart';
import '../bar_ui_kit.dart';

/// Tab 1: Minimalist Classic Stock Directory, Two-Tier GRN & Restock Transfers (with Empty Bottle Return)
class StockRestockTab extends StatefulWidget {
  final BarWorkspaceSnapshot snapshot;
  final bool isSwahili;
  final bool canManageGrnAndRestock;
  final Future<void> Function() onRefresh;
  final void Function(String message, {bool isError}) onNotify;

  const StockRestockTab({
    super.key,
    required this.snapshot,
    required this.isSwahili,
    required this.canManageGrnAndRestock,
    required this.onRefresh,
    required this.onNotify,
  });

  @override
  State<StockRestockTab> createState() => _StockRestockTabState();
}

class _StockRestockTabState extends State<StockRestockTab> {
  String? _stationFilterId;
  String _search = '';

  Future<void> _openGrnDialog(BarCatalogItem item) async {
    final sw = widget.isSwahili;
    final supplierCtrl = TextEditingController(text: 'TBL / Approved Supplier');
    final invCtrl = TextEditingController();
    final cratesCtrl = TextEditingController(text: item.isCrateAndUnit ? '2' : '0');
    final looseCtrl = TextEditingController(text: item.isCrateAndUnit ? '0' : '6');
    final costCtrl = TextEditingController(text: item.costPriceTzs.toStringAsFixed(0));

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: BarClassic.surface,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.radiusMd, side: const BorderSide(color: BarClassic.border)),
        title: Text(sw ? 'Pokea Mzigo (GRN) · ${item.name}' : 'Receive Supplier GRN · ${item.name}', style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800)),
        content: SizedBox(
          width: 380,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: supplierCtrl, decoration: InputDecoration(labelText: sw ? 'Msambazaji (Supplier)' : 'Supplier Name', isDense: true, border: OutlineInputBorder(borderRadius: AppRadius.radiusSm))),
              const SizedBox(height: 10),
              TextField(controller: invCtrl, decoration: InputDecoration(labelText: sw ? 'Namba ya Risiti / Delivery Note' : 'Delivery Note / Invoice Ref', isDense: true, border: OutlineInputBorder(borderRadius: AppRadius.radiusSm))),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: cratesCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(labelText: sw ? 'Kreti (x${item.unitsPerCrate})' : 'Crates (x${item.unitsPerCrate})', isDense: true, border: OutlineInputBorder(borderRadius: AppRadius.radiusSm)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: looseCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(labelText: sw ? 'Chupa za Ziada' : 'Loose Units', isDense: true, border: OutlineInputBorder(borderRadius: AppRadius.radiusSm)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(controller: costCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: sw ? 'Bei ya Kununua / Chupa (TZS)' : 'Unit Cost (TZS)', isDense: true, border: OutlineInputBorder(borderRadius: AppRadius.radiusSm))),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(sw ? 'Ghairi' : 'Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: BarClassic.ink, foregroundColor: Colors.white, elevation: 0),
            child: Text(sw ? 'Tuma GRN (Pending)' : 'Submit GRN (Pending)'),
          ),
        ],
      ),
    );

    if (ok == true) {
      final res = await ApiService.submitBarGrn(
        barProductId: item.id,
        supplierName: supplierCtrl.text.trim(),
        supplierInvoiceRef: invCtrl.text.trim().isEmpty ? null : invCtrl.text.trim(),
        cratesReceived: int.tryParse(cratesCtrl.text.trim()) ?? 0,
        looseUnitsReceived: int.tryParse(looseCtrl.text.trim()) ?? 0,
        unitCostTzs: double.tryParse(costCtrl.text.trim()) ?? item.costPriceTzs,
      );
      if (res['success'] == true) {
        await widget.onRefresh();
        widget.onNotify(sw ? 'GRN imetumwa — inasubiri PIN ya Meneja.' : 'GRN submitted as Pending — awaiting Manager PIN approval.');
      } else {
        widget.onNotify(res['error']?.toString() ?? 'GRN submission failed', isError: true);
      }
    }
    supplierCtrl.dispose();
    invCtrl.dispose();
    cratesCtrl.dispose();
    looseCtrl.dispose();
    costCtrl.dispose();
  }

  Future<void> _reviewGrn(BarGrnModel grn, bool approve) async {
    final sw = widget.isSwahili;
    final pin = await BarClassic.promptPin(
      context,
      title: approve ? (sw ? 'Idhinisha GRN · ${grn.grnNumber}' : 'Approve GRN · ${grn.grnNumber}') : (sw ? 'Kataa GRN' : 'Reject GRN'),
      subtitle: '${grn.productName} · ${grn.cratesReceived} crates + ${grn.looseUnitsReceived} loose (${grn.totalUnits} units)',
      isSwahili: sw,
    );
    if (pin == null) return;
    final res = await ApiService.reviewBarGrn(grnId: grn.id, approve: approve, pin: pin);
    if (res['success'] == true) {
      await widget.onRefresh();
      widget.onNotify(approve
          ? (sw ? 'GRN ${grn.grnNumber} imeidhinishwa na kuingizwa Stoo Kuu.' : 'GRN ${grn.grnNumber} approved and committed to Main Store.')
          : (sw ? 'GRN ${grn.grnNumber} imekataliwa.' : 'GRN ${grn.grnNumber} rejected.'));
    } else {
      widget.onNotify(res['error']?.toString() ?? 'GRN review failed', isError: true);
    }
  }

  Future<void> _requestRestockDialog(BarCatalogItem item) async {
    final sw = widget.isSwahili;
    final qtyCtrl = TextEditingController(text: item.isCrateAndUnit ? '${item.unitsPerCrate}' : '4');
    final stationId = item.defaultStationId ?? (widget.snapshot.stations.isNotEmpty ? widget.snapshot.stations.first.id : null);
    if (stationId == null) return;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: BarClassic.surface,
        title: Text(sw ? 'Omba Restock · ${item.name}' : 'Request Counter Restock · ${item.name}', style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800)),
        content: TextField(
          controller: qtyCtrl,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: sw ? 'Idadi ya Chupa (Counter: ${item.stationName})' : 'Units Requested for ${item.stationName}',
            isDense: true,
            border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(sw ? 'Ghairi' : 'Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: BarClassic.ink, foregroundColor: Colors.white, elevation: 0),
            child: Text(sw ? 'Tuma Ombi' : 'Submit Request'),
          ),
        ],
      ),
    );

    if (ok == true) {
      final qty = int.tryParse(qtyCtrl.text.trim()) ?? 0;
      final res = await ApiService.createBarRestockRequest(barStationId: stationId, barProductId: item.id, requestedUnits: qty);
      if (res['success'] == true) {
        await widget.onRefresh();
        widget.onNotify(sw ? 'Ombi la restock limetumwa Stoo Kuu.' : 'Restock request sent to Main Store.');
      } else {
        widget.onNotify(res['error']?.toString() ?? 'Restock request failed', isError: true);
      }
    }
    qtyCtrl.dispose();
  }

  Future<void> _fulfillRestockDialog(BarRestockModel transfer) async {
    final sw = widget.isSwahili;
    final unitsCtrl = TextEditingController(text: '${transfer.requestedUnits}');
    final emptiesCtrl = TextEditingController(text: '0');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: BarClassic.surface,
        title: Text(sw ? 'Hamisha Mzigo · ${transfer.transferCode}' : 'Fulfill Transfer · ${transfer.transferCode}', style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800)),
        content: SizedBox(
          width: 360,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('${transfer.productName} → ${transfer.stationName}', style: const TextStyle(fontSize: 12.5, color: BarClassic.muted)),
              const SizedBox(height: 12),
              TextField(controller: unitsCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: sw ? 'Chupa Zinazotolewa Stoo' : 'Units Issued from Main Store', isDense: true, border: OutlineInputBorder(borderRadius: AppRadius.radiusSm))),
              const SizedBox(height: 10),
              TextField(controller: emptiesCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: sw ? 'Chupa Tupu Zilizorudishwa' : 'Empty Bottles Returned (Exchange)', isDense: true, border: OutlineInputBorder(borderRadius: AppRadius.radiusSm))),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(sw ? 'Ghairi' : 'Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: BarClassic.ink, foregroundColor: Colors.white, elevation: 0),
            child: Text(sw ? 'Endelea (PIN)' : 'Continue (PIN)'),
          ),
        ],
      ),
    );

    if (ok == true && mounted) {
      final pin = await BarClassic.promptPin(
        context,
        title: sw ? 'PIN ya Makabidhiano ya Stoo' : 'Store Transfer Step-Up PIN',
        subtitle: '${unitsCtrl.text.trim()} units → ${transfer.stationName}',
        isSwahili: sw,
      );
      if (pin != null) {
        final res = await ApiService.fulfillBarRestock(
          transferId: transfer.id,
          issuedUnits: int.tryParse(unitsCtrl.text.trim()) ?? transfer.requestedUnits,
          emptyBottlesReturned: int.tryParse(emptiesCtrl.text.trim()) ?? 0,
          pin: pin,
        );
        if (res['success'] == true) {
          await widget.onRefresh();
          widget.onNotify(sw ? 'Mzigo umehamishwa kwenda ${transfer.stationName}.' : 'Stock transferred to ${transfer.stationName}.');
        } else {
          widget.onNotify(res['error']?.toString() ?? 'Transfer failed', isError: true);
        }
      }
    }
    unitsCtrl.dispose();
    emptiesCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;
    final pendingGrns = widget.snapshot.grnReceipts.where((g) => g.status == 'Pending').toList();
    final pendingRestocks = widget.snapshot.restockTransfers.where((r) => r.status == 'Pending' || r.status == 'Dispatched').toList();

    final products = widget.snapshot.products.where((p) {
      if (_stationFilterId != null && p.defaultStationId != _stationFilterId) return false;
      if (_search.isNotEmpty &&
          !p.name.toLowerCase().contains(_search) &&
          !p.code.toLowerCase().contains(_search) &&
          !p.stationName.toLowerCase().contains(_search)) {
        return false;
      }
      return true;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Pending Approvals Strip (Only shown when real pending GRNs or Restocks exist)
        if (widget.canManageGrnAndRestock && (pendingGrns.isNotEmpty || pendingRestocks.isNotEmpty)) ...[
          BarClassic.card(
            padding: const EdgeInsets.all(14),
            color: BarClassic.subtleSurface,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BarClassic.sectionLabel(sw ? 'Zinazosubiri Idhini (GRN & Restock)' : 'Pending Approvals (GRN & Restock)'),
                ...pendingGrns.map((g) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          BarClassic.tag('GRN', bg: AppColors.warningBg, fg: AppColors.warningAmber),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${g.grnNumber} · ${g.productName} (${g.cratesReceived}cr + ${g.looseUnitsReceived} = ${g.totalUnits}) · ${g.supplierName}',
                              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: BarClassic.ink),
                            ),
                          ),
                          TextButton(onPressed: () => _reviewGrn(g, false), child: Text(sw ? 'Kataa' : 'Reject', style: const TextStyle(color: AppColors.dangerRed, fontSize: 12))),
                          const SizedBox(width: 4),
                          ElevatedButton(
                            onPressed: () => _reviewGrn(g, true),
                            style: ElevatedButton.styleFrom(backgroundColor: BarClassic.ink, foregroundColor: Colors.white, elevation: 0, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6)),
                            child: Text(sw ? 'Idhinisha (PIN)' : 'Approve (PIN)', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                          ),
                        ],
                      ),
                    )),
                ...pendingRestocks.map((r) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          BarClassic.tag('RESTOCK', bg: AppColors.primaryBlueTint, fg: AppColors.primaryBlue),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${r.transferCode} · ${r.productName} (${r.requestedUnits} units → ${r.stationName})',
                              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: BarClassic.ink),
                            ),
                          ),
                          ElevatedButton(
                            onPressed: () => _fulfillRestockDialog(r),
                            style: ElevatedButton.styleFrom(backgroundColor: BarClassic.ink, foregroundColor: Colors.white, elevation: 0, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6)),
                            child: Text(sw ? 'Hamisha (PIN)' : 'Transfer (PIN)', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                          ),
                        ],
                      ),
                    )),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],

        // Classic Stock Table
        BarClassic.card(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 10,
                runSpacing: 8,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _stationChip(null, sw ? 'Zote' : 'All'),
                        ...widget.snapshot.stations.map((s) => _stationChip(s.id, s.name)),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 240,
                    child: TextField(
                      onChanged: (v) => setState(() => _search = v.trim().toLowerCase()),
                      style: const TextStyle(fontSize: 12.5),
                      decoration: InputDecoration(
                        hintText: sw ? 'Tafuta kinywaji / counter...' : 'Search SKU or counter...',
                        prefixIcon: const Icon(Icons.search, size: 16, color: BarClassic.muted),
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        border: OutlineInputBorder(borderRadius: AppRadius.radiusSm, borderSide: const BorderSide(color: BarClassic.border)),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (products.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
                  child: Center(
                    child: Column(
                      children: [
                        const Icon(Icons.inventory_2_outlined, size: 32, color: BarClassic.muted),
                        const SizedBox(height: 10),
                        Text(
                          sw ? 'Hakuna bidhaa kwenye orodha ya stoo.' : 'No bar stock products found.',
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: BarClassic.ink),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          sw ? 'Sajili bidhaa mpya au washa backend kupokea data za stoo.' : 'Configure items or ensure backend service is connected.',
                          style: const TextStyle(fontSize: 12, color: BarClassic.muted),
                        ),
                      ],
                    ),
                  ),
                )
              else
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                  headingRowHeight: 38,
                  dataRowMinHeight: 46,
                  dataRowMaxHeight: 54,
                  columnSpacing: 22,
                  headingTextStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: BarClassic.muted, letterSpacing: 0.4),
                  columns: [
                    DataColumn(label: Text(sw ? 'BIDHAA & COUNTER' : 'ITEM & COUNTER')),
                    DataColumn(label: Text(sw ? 'AINA' : 'MODE')),
                    DataColumn(label: Text(sw ? 'STOO KUU' : 'MAIN STORE')),
                    DataColumn(label: Text(sw ? 'KAUNTA' : 'COUNTER')),
                    DataColumn(label: Text(sw ? 'BEI' : 'PRICE')),
                    DataColumn(label: Text(sw ? 'HATUA' : 'ACTIONS')),
                  ],
                  rows: products.map((p) {
                    return DataRow(cells: [
                      DataCell(Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(p.name, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: BarClassic.ink)),
                          Text('${p.code} · ${p.stationName}', style: const TextStyle(fontSize: 11, color: BarClassic.muted)),
                        ],
                      )),
                      DataCell(BarClassic.tag(
                        p.isCrateAndUnit
                            ? 'Kreti (${p.unitsPerCrate})'
                            : p.isBottleAndTot
                                ? 'BTL / ${p.totsPerBottle} Tots'
                                : p.unitType,
                      )),
                      DataCell(Text(p.mainStoreFormatted, style: AppTypography.tabularStyle(fontSize: 12.5))),
                      DataCell(Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            p.counterStockFormatted,
                            style: AppTypography.tabularStyle(
                              fontSize: 12.5,
                              color: p.needsRestock ? AppColors.dangerRed : BarClassic.ink,
                            ),
                          ),
                          if (p.emptyBottlesOnHand > 0) ...[
                            const SizedBox(width: 6),
                            BarClassic.tag('${p.emptyBottlesOnHand} empty'),
                          ],
                        ],
                      )),
                      DataCell(Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(BarClassic.tzs(p.priceTzs), style: AppTypography.tabularStyle(fontSize: 12.5)),
                          if (p.allowTotSale && p.totSellingPriceTzs > 0)
                            Text('Tot: ${BarClassic.tzs(p.totSellingPriceTzs)}', style: const TextStyle(fontSize: 10.5, color: BarClassic.muted)),
                        ],
                      )),
                      DataCell(p.isPortion
                          ? const Text('—', style: TextStyle(color: BarClassic.muted))
                          : Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (widget.canManageGrnAndRestock)
                                  TextButton(
                                    onPressed: () => _openGrnDialog(p),
                                    child: Text(sw ? '+ GRN' : '+ GRN', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: BarClassic.ink)),
                                  ),
                                OutlinedButton(
                                  onPressed: () => _requestRestockDialog(p),
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    side: const BorderSide(color: BarClassic.border),
                                  ),
                                  child: Text(sw ? 'Restock' : 'Restock', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: BarClassic.ink)),
                                ),
                              ],
                            )),
                    ]);
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _stationChip(String? id, String label) {
    final active = _stationFilterId == id;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: InkWell(
        onTap: () => setState(() => _stationFilterId = id),
        borderRadius: BorderRadius.circular(5),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: active ? BarClassic.ink : BarClassic.subtleSurface,
            borderRadius: BorderRadius.circular(5),
            border: Border.all(color: active ? BarClassic.ink : BarClassic.border),
          ),
          child: Text(label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: active ? Colors.white : BarClassic.ink)),
        ),
      ),
    );
  }
}
