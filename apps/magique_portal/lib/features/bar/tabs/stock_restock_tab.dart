import 'package:flutter/material.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_bar_ui/magique_bar_ui.dart';

/// Stock Catalog, Two-Tier GRN & Restock Transfers (Standardized Asset Master Layout)
class StockRestockTab extends StatefulWidget {
  final BarWorkspaceSnapshot snapshot;
  final String? fallbackBusinessUnitId;
  final bool isSwahili;
  final bool canManageGrnAndRestock;
  final Future<void> Function() onRefresh;
  final void Function(String message, {bool isError}) onNotify;

  const StockRestockTab({
    super.key,
    required this.snapshot,
    this.fallbackBusinessUnitId,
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
  String _statusFilter = 'all';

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
    final parLevel = item.minReorderPoint * 2;
    final deficit = parLevel - item.counterSealedUnits;
    final suggestedUnits = deficit > 0
        ? (item.isCrateAndUnit && item.unitsPerCrate > 1
            ? (((deficit + item.unitsPerCrate - 1) ~/ item.unitsPerCrate) * item.unitsPerCrate)
            : deficit)
        : (item.isCrateAndUnit ? item.unitsPerCrate : 6);

    final qtyCtrl = TextEditingController(text: '$suggestedUnits');
    final stationId = item.defaultStationId ?? (widget.snapshot.stations.isNotEmpty ? widget.snapshot.stations.first.id : null);
    if (stationId == null) return;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: BarClassic.surface,
        title: Text(sw ? 'Omba Restock · ${item.name}' : 'Request Counter Restock · ${item.name}', style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              sw
                  ? 'Kiwango cha chini: ${item.minReorderPoint} | Kilichopo: ${item.counterSealedUnits} ${item.unitType}'
                  : 'Par Threshold: ${item.minReorderPoint} | On Hand: ${item.counterSealedUnits} ${item.unitType}',
              style: const TextStyle(fontSize: 11.5, color: BarClassic.muted),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: qtyCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: sw ? 'Idadi ya Chupa (Kaunta: ${item.stationName})' : 'Units Requested for ${item.stationName}',
                helperText: sw ? 'Hesabu ya kiotomatiki kufikia par-level' : 'Auto-calculated to reach par level',
                isDense: true,
                border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
              ),
            ),
          ],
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

    // Check if the product requires empty bottle returns
    final product = widget.snapshot.products.firstWhere(
      (p) => p.id == transfer.barProductId,
      orElse: () => widget.snapshot.products.firstWhere(
        (p) => p.name.toLowerCase() == transfer.productName.toLowerCase(),
        orElse: () => widget.snapshot.products.first,
      ),
    );
    final requiresEmpties = product.requiresEmptyBottleReturn;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: BarClassic.surface,
        title: Text(sw ? 'Toa Mzigo Stoo (PIN) · ${transfer.transferCode}' : 'Store Dispatch (PIN) · ${transfer.transferCode}', style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800)),
        content: SizedBox(
          width: 380,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${transfer.productName} → ${transfer.stationName}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: BarClassic.muted)),
              const SizedBox(height: 12),
              TextField(
                controller: unitsCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: sw ? 'Chupa Zinazotolewa Stoo' : 'Units Issued from Main Store',
                  isDense: true,
                  border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
                ),
              ),
              const SizedBox(height: 10),
              if (requiresEmpties) ...[
                TextField(
                  controller: emptiesCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: sw ? 'Chupa Tupu Zilizorudishwa (Exchange)' : 'Empty Bottles Returned (Exchange)',
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
                  ),
                ),
              ] else ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: BarClassic.subtleSurface,
                    borderRadius: AppRadius.radiusSm,
                    border: Border.all(color: BarClassic.border),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline, size: 16, color: BarClassic.muted),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          sw ? 'Kinywaji hiki hakihitaji kurejesha chupa tupu.' : 'Item exempt from empty bottle return.',
                          style: const TextStyle(fontSize: 11.5, color: BarClassic.muted),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(sw ? 'Ghairi' : 'Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: BarClassic.ink, foregroundColor: Colors.white, elevation: 0),
            child: Text(sw ? 'Endelea (PIN ya Stoo)' : 'Continue to Dispatch PIN'),
          ),
        ],
      ),
    );

    if (ok == true && mounted) {
      final storePin = await BarClassic.promptPin(
        context,
        title: sw ? 'Thibitisha Kutoa Mzigo Stoo (PIN)' : 'Dispatch Authorization (Store/Manager PIN)',
        subtitle: sw
            ? 'Unatuma chupa ${unitsCtrl.text.trim()} → ${transfer.stationName} (Bartender atathibitisha akipokea)'
            : 'Sending ${unitsCtrl.text.trim()} units → ${transfer.stationName} (Bartender confirms receipt on arrival)',
        isSwahili: sw,
      );
      if (storePin == null || !mounted) {
        unitsCtrl.dispose();
        emptiesCtrl.dispose();
        return;
      }

      final res = await ApiService.fulfillBarRestock(
        transferId: transfer.id,
        issuedUnits: int.tryParse(unitsCtrl.text.trim()) ?? transfer.requestedUnits,
        emptyBottlesReturned: requiresEmpties ? (int.tryParse(emptiesCtrl.text.trim()) ?? 0) : 0,
        pin: storePin,
      );
      if (res['success'] == true) {
        await widget.onRefresh();
        widget.onNotify(
          sw
              ? 'Mzigo umetoka Stoo kwenda ${transfer.stationName} — unasubiri Bartender athibitishe amepokea.'
              : 'Dispatched to ${transfer.stationName} — awaiting Bartender receipt confirmation.',
        );
      } else {
        widget.onNotify(res['error']?.toString() ?? 'Dispatch failed', isError: true);
      }
    }
    unitsCtrl.dispose();
    emptiesCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;
    final pendingGrns = widget.snapshot.grnReceipts.where((g) => g.status == 'Pending').toList();
    final pendingRestocks = widget.snapshot.restockTransfers
        .where((r) => r.status == 'Pending' || r.status == 'Dispatched')
        .toList();
    final pendingApprovalProductIds = {
      ...pendingGrns.map((g) => g.barProductId),
      ...pendingRestocks.map((r) => r.barProductId),
    };

    final allProducts = widget.snapshot.products;
    final lowCount = allProducts.where((p) => p.needsRestock).length;
    final healthyCount = allProducts.where((p) => !p.needsRestock && !p.isPortion).length;
    final approvalsCount = pendingGrns.length + pendingRestocks.length;
    final tableCount = widget.snapshot.zones.fold<int>(0, (s, z) => s + z.tables.length);

    final products = allProducts.where((p) {
      if (_stationFilterId != null && p.defaultStationId != _stationFilterId) return false;
      if (_statusFilter == 'healthy' && (p.needsRestock || p.isPortion)) return false;
      if (_statusFilter == 'low' && !p.needsRestock) return false;
      if (_statusFilter == 'approvals' && !pendingApprovalProductIds.contains(p.id)) return false;
      return true;
    }).toList();

    final buId = widget.snapshot.businessUnitId ?? widget.fallbackBusinessUnitId;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // LAYER 2: INTERACTIVE 4-CARD STATUS KPI STRIP (Matches Asset Master Layout)
        MagiqueInteractiveKpiStrip(
          cards: [
            MagiqueInteractiveKpiCard(
              label: sw ? 'Jumla ya Bidhaa' : 'Total Catalog SKUs',
              value: '${allProducts.length}',
              subtitle: sw
                  ? 'Kaunta ${widget.snapshot.stations.length} · Meza $tableCount'
                  : '${widget.snapshot.stations.length} Counters · $tableCount Tables',
              icon: Icons.inventory_2_outlined,
              iconColor: AppColors.primaryBlue,
              iconBg: AppColors.primaryBlueTint,
              isSelected: _statusFilter == 'all',
              onTap: () => setState(() => _statusFilter = 'all'),
            ),
            MagiqueInteractiveKpiCard(
              label: sw ? 'Stoo Salama Kaunta' : 'In Counter Stock',
              value: '$healthyCount',
              icon: Icons.check_circle_outline_rounded,
              iconColor: AppColors.successGreen,
              iconBg: AppColors.successBg,
              isSelected: _statusFilter == 'healthy',
              onTap: () => setState(() => _statusFilter = _statusFilter == 'healthy' ? 'all' : 'healthy'),
            ),
            MagiqueInteractiveKpiCard(
              label: sw ? 'Stoo Chini / Imeisha' : 'Low / Out of Stock',
              value: '$lowCount',
              badgeText: lowCount > 0 ? (sw ? 'JAZA' : 'RESTOCK') : null,
              badgeColor: AppColors.dangerRed,
              icon: Icons.warning_amber_rounded,
              iconColor: lowCount > 0 ? AppColors.dangerRed : AppColors.textMuted,
              iconBg: lowCount > 0 ? AppColors.dangerBg : AppColors.subtleSurface,
              isSelected: _statusFilter == 'low',
              onTap: () => setState(() => _statusFilter = _statusFilter == 'low' ? 'all' : 'low'),
            ),
            MagiqueInteractiveKpiCard(
              label: sw ? 'Zinasubiri Idhini' : 'Pending Approvals',
              value: '$approvalsCount',
              badgeText: approvalsCount > 0 ? 'PIN' : null,
              badgeColor: AppColors.warningAmber,
              icon: Icons.fact_check_outlined,
              iconColor: AppColors.warningAmber,
              iconBg: AppColors.warningBg,
              isSelected: _statusFilter == 'approvals',
              onTap: () => setState(() => _statusFilter = _statusFilter == 'approvals' ? 'all' : 'approvals'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.base),

        // Pending Approvals Strip (Shown when GRNs or Restocks await PIN)
        if (widget.canManageGrnAndRestock && (pendingGrns.isNotEmpty || pendingRestocks.isNotEmpty)) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.cardSurface,
              borderRadius: AppRadius.radiusLg,
              border: Border.all(color: AppColors.warningAmber.withValues(alpha: 0.4)),
              boxShadow: AppShadows.card,
            ),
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
                              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                            ),
                          ),
                          TextButton(onPressed: () => _reviewGrn(g, false), child: Text(sw ? 'Kataa' : 'Reject', style: const TextStyle(color: AppColors.dangerRed, fontSize: 12))),
                          const SizedBox(width: 4),
                          ElevatedButton(
                            onPressed: () => _reviewGrn(g, true),
                            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryBlue, foregroundColor: Colors.white, elevation: 0, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6)),
                            child: Text(sw ? 'Idhinisha (PIN)' : 'Approve (PIN)', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                          ),
                        ],
                      ),
                    )),
                ...pendingRestocks.map((r) {
                  final isDispatched = r.status == 'Dispatched';
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        BarClassic.tag(
                          isDispatched ? 'IN TRANSIT' : 'RESTOCK',
                          bg: isDispatched ? AppColors.warningBg : AppColors.primaryBlueTint,
                          fg: isDispatched ? AppColors.warningAmber : AppColors.primaryBlue,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            isDispatched
                                ? '${r.transferCode} · ${r.productName} (${r.issuedUnits} units → ${r.stationName})${r.dispatchedByName != null ? ' · Dispatched by ${r.dispatchedByName}' : ''}'
                                : '${r.transferCode} · ${r.productName} (${r.requestedUnits} units → ${r.stationName})',
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                          ),
                        ),
                        if (isDispatched)
                          BarClassic.tag(
                            sw ? 'Inasubiri Bartender' : 'Awaiting Bartender',
                            bg: AppColors.warningBg,
                            fg: AppColors.warningAmber,
                            borderColor: AppColors.warningAmber.withValues(alpha: 0.35),
                          )
                        else
                          ElevatedButton(
                            onPressed: () => _fulfillRestockDialog(r),
                            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryBlue, foregroundColor: Colors.white, elevation: 0, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6)),
                            child: Text(sw ? 'Toa Stoo (PIN)' : 'Dispatch (PIN)', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                          ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.base),
        ],

        if (widget.snapshot.products.isEmpty && widget.snapshot.stations.isEmpty) ...[
          BarStarterSetupCard(
            businessUnitId: buId,
            isSwahili: sw,
            onRefresh: widget.onRefresh,
            onNotify: widget.onNotify,
          ),
          const SizedBox(height: AppSpacing.base),
        ],

        // LAYER 3: UNIVERSAL SEARCH, COMMAND & COUNTER FILTER DATA TABLE
        MagiqueDataTable<BarCatalogItem>(
          items: products,
          itemId: (p) => p.id,
          title: sw ? 'Katalogi ya Stoo & Kaunta' : 'Two-Tier Stock & Counter Registry',
          isSwahili: sw,
          showDensityToggle: true,
          toolbarActions: widget.canManageGrnAndRestock
              ? [
                  OutlinedButton.icon(
                    onPressed: widget.snapshot.products.isEmpty
                        ? () => widget.onNotify(
                              sw ? 'Sajili kwanza bidhaa angalau moja kabla ya kupokea GRN.' : 'Add at least one item before receiving stock (GRN).',
                              isError: true,
                            )
                        : () => BarGrnDialog.show(
                              context: context,
                              products: widget.snapshot.products.where((p) => !p.isPortion).toList(),
                              isSwahili: sw,
                              onSuccess: widget.onRefresh,
                              onNotify: widget.onNotify,
                            ),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: AppColors.textPrimary,
                      side: const BorderSide(color: AppColors.borderLight),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.local_shipping_outlined, size: 15),
                    label: Text(
                      sw ? 'Pokea Mzigo (GRN)' : 'Receive Stock (GRN)',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: buId == null
                        ? null
                        : () => BarSetupStationTableDialog.show(
                              context: context,
                              businessUnitId: buId,
                              isSwahili: sw,
                              onSuccess: widget.onRefresh,
                              onNotify: widget.onNotify,
                            ),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: AppColors.textPrimary,
                      side: const BorderSide(color: AppColors.borderLight),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.storefront_outlined, size: 15),
                    label: Text(
                      sw ? 'Kaunta & Meza (${widget.snapshot.stations.length})' : 'Counters & Tables (${widget.snapshot.stations.length})',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ),
                ]
              : const [],
          filterBar: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    showCheckmark: false,
                    label: Text(sw ? 'Kaunta Zote' : 'All Counters', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                    selected: _stationFilterId == null,
                    onSelected: (_) => setState(() => _stationFilterId = null),
                    selectedColor: AppColors.primaryBlue,
                    labelStyle: TextStyle(color: _stationFilterId == null ? Colors.white : AppColors.textPrimary),
                  ),
                ),
                for (final s in widget.snapshot.stations)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      showCheckmark: false,
                      label: Text(s.name, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                      selected: _stationFilterId == s.id,
                      onSelected: (_) => setState(() => _stationFilterId = s.id),
                      selectedColor: AppColors.primaryBlue,
                      labelStyle: TextStyle(color: _stationFilterId == s.id ? Colors.white : AppColors.textPrimary),
                    ),
                  ),
              ],
            ),
          ),
          onClearExternalFilters: (_stationFilterId != null || _statusFilter != 'all')
              ? () => setState(() {
                    _stationFilterId = null;
                    _statusFilter = 'all';
                  })
              : null,
          searchHint: sw ? 'Tafuta kinywaji, msimbo au counter...' : 'Search product, SKU or counter...',
          searchMatcher: (p, q) =>
              p.name.toLowerCase().contains(q) ||
              p.code.toLowerCase().contains(q) ||
              p.stationName.toLowerCase().contains(q) ||
              p.category.toLowerCase().contains(q),
          availablePageSizes: const [10, 20, 50],
                initialPageSize: 10,
                emptyTitle: sw
                    ? 'Hakuna bidhaa kwenye orodha ya stoo.'
                    : 'No bar stock products found.',
                emptySubtitle: sw
                    ? 'Sajili bidhaa mpya au badilisha vichujio kuona bidhaa zilizopo.'
                    : 'Add an item or clear active filters to view catalog inventory.',
                onRowTap: (p) => _showProductDetailDrawer(context, p, sw),
                columns: [
                  MagiqueTableColumn<BarCatalogItem>(
                    id: 'item',
                    label: sw ? 'BIDHAA & COUNTER' : 'ITEM & COUNTER',
                    sortable: true,
                    comparator: (a, b) => a.name.compareTo(b.name),
                    cellBuilder: (ctx, p) => Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          p.name,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: BarClassic.ink,
                          ),
                        ),
                        Text(
                          '${p.code} · ${p.stationName}',
                          style: const TextStyle(fontSize: 11, color: BarClassic.muted),
                        ),
                      ],
                    ),
                  ),
                  MagiqueTableColumn<BarCatalogItem>(
                    id: 'mode',
                    label: sw ? 'AINA' : 'MODE',
                    sortable: true,
                    comparator: (a, b) => a.unitType.compareTo(b.unitType),
                    cellBuilder: (ctx, p) => BarClassic.tag(
                      p.isCrateAndUnit
                          ? 'Kreti (${p.unitsPerCrate})'
                          : p.isBottleAndTot
                              ? 'BTL / ${p.totsPerBottle} Tots'
                              : p.unitType,
                    ),
                  ),
                  MagiqueTableColumn<BarCatalogItem>(
                    id: 'main_store',
                    label: sw ? 'STOO KUU' : 'MAIN STORE',
                    sortable: true,
                    comparator: (a, b) => a.mainStoreFormatted.compareTo(b.mainStoreFormatted),
                    cellBuilder: (ctx, p) => Text(
                      p.mainStoreFormatted,
                      style: AppTypography.tabularStyle(fontSize: 12.5),
                    ),
                  ),
                  MagiqueTableColumn<BarCatalogItem>(
                    id: 'counter',
                    label: sw ? 'KAUNTA' : 'COUNTER',
                    sortable: true,
                    comparator: (a, b) => a.counterStockFormatted.compareTo(b.counterStockFormatted),
                    cellBuilder: (ctx, p) => Row(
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
                    ),
                  ),
                  MagiqueTableColumn<BarCatalogItem>(
                    id: 'price',
                    label: sw ? 'BEI' : 'PRICE',
                    numeric: true,
                    sortable: true,
                    comparator: (a, b) => a.priceTzs.compareTo(b.priceTzs),
                    cellBuilder: (ctx, p) => Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          BarClassic.tzs(p.priceTzs),
                          style: AppTypography.tabularStyle(fontSize: 12.5),
                        ),
                        if (p.allowTotSale && p.totSellingPriceTzs > 0)
                          Text(
                            'Tot: ${BarClassic.tzs(p.totSellingPriceTzs)}',
                            style: const TextStyle(fontSize: 10.5, color: BarClassic.muted),
                          ),
                      ],
                    ),
                  ),
                  MagiqueTableColumn<BarCatalogItem>(
                    id: 'actions',
                    label: sw ? 'HATUA' : 'ACTIONS',
                    isActionColumn: true,
                    cellBuilder: (ctx, p) => p.isPortion
                        ? const Text('—', style: TextStyle(color: BarClassic.muted))
                        : Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (widget.canManageGrnAndRestock)
                                TextButton(
                                  onPressed: () => _openGrnDialog(p),
                                  child: Text(
                                    sw ? '+ GRN' : '+ GRN',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.primaryBlue,
                                    ),
                                  ),
                                ),
                              OutlinedButton(
                                onPressed: () => _requestRestockDialog(p),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  side: const BorderSide(color: AppColors.borderLight),
                                ),
                                child: Text(
                                  sw ? 'Restock' : 'Restock',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                  ),
                ],
              ),
      ],
    );
  }

  void _showProductDetailDrawer(BuildContext context, BarCatalogItem p, bool sw) {
    MagiqueDetailDrawer.show(
      context,
      title: p.name,
      subtitle: '${p.code} · ${p.stationName}',
      icon: Icons.local_bar_rounded,
      iconColor: AppColors.primaryBlue,
      badge: BarClassic.tag(
        p.needsRestock ? (sw ? 'Stoo Chini' : 'Low Counter Stock') : (sw ? 'Inapatikana' : 'In Stock'),
        bg: p.needsRestock ? AppColors.dangerBg : AppColors.successBg,
        fg: p.needsRestock ? AppColors.dangerRed : AppColors.successGreen,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MagiqueDetailSection(
            title: sw ? 'Muhtasari wa Stoo (Two-Tier)' : 'Two-Tier Stock Levels',
            children: [
              MagiqueDetailKeyValueRow(
                label: sw ? 'Stoo Kuu (Main Store)' : 'Main Store Stock',
                value: p.mainStoreFormatted,
                isTabular: true,
              ),
              MagiqueDetailKeyValueRow(
                label: sw ? 'Stoo ya Kaunta (Counter)' : 'Counter Stock',
                value: p.counterStockFormatted,
                isTabular: true,
                valueColor: p.needsRestock ? AppColors.dangerRed : AppColors.textPrimary,
              ),
              MagiqueDetailKeyValueRow(
                label: sw ? 'Chupa Tupu (Empties)' : 'Empty Bottles on Hand',
                value: '${p.emptyBottlesOnHand}',
                isTabular: true,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          MagiqueDetailSection(
            title: sw ? 'Bei & Vipimo' : 'Pricing & Unit Configuration',
            children: [
              MagiqueDetailKeyValueRow(
                label: sw ? 'Bei ya Kuuza' : 'Unit Selling Price',
                value: BarClassic.tzs(p.priceTzs),
                isTabular: true,
              ),
              if (p.allowTotSale && p.totSellingPriceTzs > 0)
                MagiqueDetailKeyValueRow(
                  label: sw ? 'Bei ya Tot (35ml)' : 'Tot Selling Price',
                  value: BarClassic.tzs(p.totSellingPriceTzs),
                  isTabular: true,
                ),
            ],
          ),
        ],
      ),
      footerActions: p.isPortion
          ? null
          : [
              if (widget.canManageGrnAndRestock)
                OutlinedButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                    _openGrnDialog(p);
                  },
                  child: Text(sw ? '+ Pokea Stoo (GRN)' : '+ Log GRN Delivery'),
                ),
              ElevatedButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  _requestRestockDialog(p);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryBlue,
                  foregroundColor: Colors.white,
                ),
                child: Text(sw ? 'Hamishia Kaunta (Restock)' : 'Restock Counter'),
              ),
            ],
    );
  }
}
