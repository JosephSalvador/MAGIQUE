// Incoming Requisitions Approval Queue (Storekeeper & Approvers)
// Displays requests submitted by employees with 1-click Approve / Decline and Waybill Dispatch.
// Enhanced with Adaptive Master-Detail Inspector Panel (Right Panel on Desktop, Modal Bottom Sheet on Mobile/Tablet).

import 'package:flutter/material.dart';
import '../../../../core/models/app_models.dart';
import '../../../../core/services/api_service.dart';
import '../../../../core/state/app_state.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tokens/design_tokens.dart';
import '../../../../core/utils/responsive.dart';
import '../../../../shared/widgets/common_widgets.dart';
import '../components/minimal_gate_pass_dialog.dart';

class IncomingRequisitionsTab extends StatefulWidget {
  final AppState state;
  final Function(String assetId)? onApprovedForDispatch;

  const IncomingRequisitionsTab({
    super.key,
    required this.state,
    this.onApprovedForDispatch,
  });

  @override
  State<IncomingRequisitionsTab> createState() => _IncomingRequisitionsTabState();
}

class _IncomingRequisitionsTabState extends State<IncomingRequisitionsTab> {
  String _selectedStatusFilter = 'ALL'; // ALL, PENDING, APPROVED, REJECTED, CHECKED_OUT, RETURNED
  String? _selectedRequestId;
  bool _useTableView = true;

  @override
  Widget build(BuildContext context) {
    final isSwahili = widget.state.isSwahili;
    final allRequests = widget.state.assetRequests;

    final filteredRequests = allRequests.where((r) {
      if (_selectedStatusFilter == 'PENDING') {
        return r.status.toLowerCase() == 'pending';
      } else if (_selectedStatusFilter == 'APPROVED') {
        return r.status.toLowerCase() == 'approved';
      } else if (_selectedStatusFilter == 'REJECTED') {
        return r.status.toLowerCase() == 'rejected';
      } else if (_selectedStatusFilter == 'CHECKED_OUT') {
        return r.status.toLowerCase() == 'checked out' || r.status.toLowerCase() == 'checkedout';
      } else if (_selectedStatusFilter == 'RETURNED') {
        return r.status.toLowerCase() == 'returned';
      }
      return true;
    }).toList();

    final pendingCount = allRequests.where((r) => r.status.toLowerCase() == 'pending').length;
    final isDesktop = Responsive.isDesktop(context);

    // Selected requisition for desktop inspector panel
    final selectedReq = _selectedRequestId != null
        ? allRequests.where((r) => r.id == _selectedRequestId).firstOrNull
        : null;

    final listContent = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Action & Filter Bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.cardSurface,
            borderRadius: AppRadius.radiusMd,
            border: Border.all(color: AppColors.borderLight),
          ),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  const Icon(Icons.assignment_turned_in_rounded, size: 20, color: AppColors.primaryBlue),
                  Text(
                    isSwahili ? 'Maombi ya Vifaa' : 'Equipment Requisitions',
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                  ),
                  if (pendingCount > 0) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.warningAmber,
                        borderRadius: AppRadius.radiusPill,
                      ),
                      child: Text(
                        '$pendingCount PENDING',
                        style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ],
              ),
              // Segment Filter
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _FilterChip(
                      label: isSwahili ? 'Zote (${allRequests.length})' : 'All (${allRequests.length})',
                      isSelected: _selectedStatusFilter == 'ALL',
                      onTap: () => setState(() => _selectedStatusFilter = 'ALL'),
                    ),
                    const SizedBox(width: 6),
                    _FilterChip(
                      label: isSwahili ? 'Zinazosubiri ($pendingCount)' : 'Pending ($pendingCount)',
                      isSelected: _selectedStatusFilter == 'PENDING',
                      onTap: () => setState(() => _selectedStatusFilter = 'PENDING'),
                    ),
                    const SizedBox(width: 6),
                    _FilterChip(
                      label: isSwahili ? 'Mkononi' : 'In Field',
                      isSelected: _selectedStatusFilter == 'CHECKED_OUT',
                      onTap: () => setState(() => _selectedStatusFilter = 'CHECKED_OUT'),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      icon: const Icon(Icons.sync_rounded, size: 18, color: AppColors.textMuted),
                      tooltip: isSwahili ? 'Sasisha kutoka Database' : 'Refresh from Database',
                      onPressed: () async {
                        await widget.state.syncAllLiveDataFromApi();
                        if (mounted) setState(() {});
                      },
                    ),
                    if (isDesktop) ...[
                      const SizedBox(width: 8),
                      Container(
                        decoration: BoxDecoration(
                          color: AppColors.subtleSurface,
                          borderRadius: AppRadius.radiusMd,
                          border: Border.all(color: AppColors.borderLight),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: Icon(
                                Icons.table_chart_outlined,
                                size: 17,
                                color: _useTableView ? AppColors.primaryBlue : AppColors.textMuted,
                              ),
                              tooltip: isSwahili ? 'Jedwali (DataTable)' : 'Table View',
                              onPressed: () => setState(() => _useTableView = true),
                              visualDensity: VisualDensity.compact,
                            ),
                            IconButton(
                              icon: Icon(
                                Icons.view_agenda_outlined,
                                size: 17,
                                color: !_useTableView ? AppColors.primaryBlue : AppColors.textMuted,
                              ),
                              tooltip: isSwahili ? 'Kadi (Cards)' : 'Card View',
                              onPressed: () => setState(() => _useTableView = false),
                              visualDensity: VisualDensity.compact,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.base),

        // List / Table of Requests
        if (filteredRequests.isEmpty)
          Container(
            padding: const EdgeInsets.all(40),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.cardSurface,
              borderRadius: AppRadius.radiusLg,
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Column(
              children: [
                const Icon(Icons.mark_email_read_outlined, size: 48, color: AppColors.textMuted),
                const SizedBox(height: 12),
                Text(
                  isSwahili ? 'Hakuna maombi ya vifaa yanayosubiri.' : 'No requisitions found in this view.',
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                ),
                const SizedBox(height: 4),
                Text(
                  isSwahili
                      ? 'Wafanyakazi wanapotuma maombi, yataonekana hapa papo hapo.'
                      : 'When team members submit equipment requests, they will appear here.',
                  style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                ),
              ],
            ),
          )
        else if (_useTableView && isDesktop)
          _buildRequisitionsDataTable(context, filteredRequests, selectedReq, isSwahili)
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: filteredRequests.length,
            separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
            itemBuilder: (context, index) {
              final req = filteredRequests[index];
              final isPending = req.status.toLowerCase() == 'pending';
              final isSelected = selectedReq?.id == req.id;

              return Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: AppRadius.radiusMd,
                  onTap: () => _handleRequestClick(context, req, isSwahili),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.primaryBlue.withValues(alpha: 0.04)
                          : AppColors.cardSurface,
                      borderRadius: AppRadius.radiusMd,
                      border: Border.all(
                        color: isSelected
                            ? AppColors.primaryBlue
                            : (isPending ? AppColors.warningAmber.withValues(alpha: 0.4) : AppColors.borderLight),
                        width: isSelected ? 2.0 : (isPending ? 1.5 : 1.0),
                      ),
                      boxShadow: isPending ? AppShadows.card : null,
                    ),
                    child: LayoutBuilder(
                      builder: (context, cardConstraints) {
                        final isCompact = cardConstraints.maxWidth < 620;

                        if (isCompact) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  CircleAvatar(
                                    radius: 18,
                                    backgroundColor: isSelected ? AppColors.primaryBlue : AppColors.primaryBlueTint,
                                    child: Text(
                                      req.requesterInitials,
                                      style: TextStyle(
                                        color: isSelected ? Colors.white : AppColors.primaryBlue,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          req.requestCode,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 12,
                                            color: AppColors.primaryBlue,
                                          ),
                                        ),
                                        Text(
                                          '${req.requesterName} (${req.department})',
                                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        formatTzs(req.assetValue),
                                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: AppColors.textPrimary),
                                      ),
                                      Text(
                                        req.valueTier,
                                        style: const TextStyle(fontSize: 10.5, color: AppColors.textMuted),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                '${req.assetName}  (${req.dates})',
                                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: AppColors.textPrimary),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Purpose: ${req.businessPurpose}',
                                style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  if (isPending) ...[
                                    ElevatedButton.icon(
                                      onPressed: () => _handleApprove(context, req, isSwahili),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppColors.successGreen,
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                        visualDensity: VisualDensity.compact,
                                      ),
                                      icon: const Icon(Icons.check_rounded, size: 15),
                                      label: Text(
                                        isSwahili ? 'Idhinisha' : 'Approve',
                                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                                      ),
                                    ),
                                    OutlinedButton(
                                      onPressed: () => _handleDecline(context, req, isSwahili),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: AppColors.dangerRed,
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                        visualDensity: VisualDensity.compact,
                                      ),
                                      child: Text(
                                        isSwahili ? 'Kataa' : 'Decline',
                                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                                      ),
                                    ),
                                  ] else ...[
                                    StatusBadge(status: req.status),
                                    if (req.status.toLowerCase() == 'approved') ...[
                                      ElevatedButton.icon(
                                        onPressed: () => _showQuickHandoverDialog(context, req, isSwahili),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: AppColors.primaryBlue,
                                          foregroundColor: Colors.white,
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                          visualDensity: VisualDensity.compact,
                                        ),
                                        icon: const Icon(Icons.outbox_rounded, size: 14),
                                        label: Text(
                                          isSwahili ? 'Toa Kifaa (Check-Out)' : 'Check-Out & Gate Pass',
                                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                                        ),
                                      ),
                                    ] else if (req.status.toLowerCase() == 'checked out' || req.waybillNumber != null) ...[
                                      OutlinedButton.icon(
                                        onPressed: () => _showGatePass(context, req),
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: AppColors.primaryBlue,
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                          visualDensity: VisualDensity.compact,
                                        ),
                                        icon: const Icon(Icons.qr_code_2_rounded, size: 14),
                                        label: Text(
                                          isSwahili ? 'Pasi ya Getini' : 'Gate Pass',
                                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                                        ),
                                      ),
                                    ],
                                  ],
                                ],
                              ),
                            ],
                          );
                        }

                        // Wide / Desktop Row layout
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            CircleAvatar(
                              radius: 20,
                              backgroundColor: isSelected ? AppColors.primaryBlue : AppColors.primaryBlueTint,
                              child: Text(
                                req.requesterInitials,
                                style: TextStyle(
                                  color: isSelected ? Colors.white : AppColors.primaryBlue,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12.5,
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    spacing: 8,
                                    children: [
                                      Text(
                                        req.requestCode,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 12,
                                          color: AppColors.primaryBlue,
                                        ),
                                      ),
                                      Text(
                                        '•  ${req.requesterName} (${req.department})',
                                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${req.assetName}  (${req.dates})',
                                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: AppColors.textPrimary),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Purpose: ${req.businessPurpose}',
                                    style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  formatTzs(req.assetValue),
                                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: AppColors.textPrimary),
                                ),
                                Text(
                                  req.valueTier,
                                  style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                                ),
                              ],
                            ),
                            const SizedBox(width: 16),
                            if (isPending) ...[
                              ElevatedButton.icon(
                                onPressed: () => _handleApprove(context, req, isSwahili),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.successGreen,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  visualDensity: VisualDensity.compact,
                                ),
                                icon: const Icon(Icons.check_rounded, size: 15),
                                label: Text(
                                  isSwahili ? 'Idhinisha' : 'Approve',
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                                ),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton(
                                onPressed: () => _handleDecline(context, req, isSwahili),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.dangerRed,
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                  visualDensity: VisualDensity.compact,
                                ),
                                child: Text(
                                  isSwahili ? 'Kataa' : 'Decline',
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                                ),
                              ),
                            ] else ...[
                              StatusBadge(status: req.status),
                              if (req.status.toLowerCase() == 'approved') ...[
                                const SizedBox(width: 8),
                                ElevatedButton.icon(
                                  onPressed: () => _showQuickHandoverDialog(context, req, isSwahili),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.primaryBlue,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  icon: const Icon(Icons.outbox_rounded, size: 14),
                                  label: Text(
                                    isSwahili ? 'Toa Kifaa (Check-Out)' : 'Check-Out & Gate Pass',
                                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ] else if (req.status.toLowerCase() == 'checked out' || req.waybillNumber != null) ...[
                                const SizedBox(width: 8),
                                OutlinedButton.icon(
                                  onPressed: () => _showGatePass(context, req),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.primaryBlue,
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  icon: const Icon(Icons.qr_code_2_rounded, size: 14),
                                  label: Text(
                                    isSwahili ? 'Pasi ya Getini' : 'Gate Pass',
                                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ],
                            ],
                          ],
                        );
                      },
                    ),
                  ),
                ),
              );
            },
          ),
      ],
    );

    // Desktop Split-View: Requisition List + Right Inspector Panel
    if (isDesktop && selectedReq != null) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: listContent),
          const SizedBox(width: AppSpacing.md),
          SizedBox(
            width: 390,
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.cardSurface,
                borderRadius: AppRadius.radiusLg,
                border: Border.all(color: AppColors.borderLight),
                boxShadow: AppShadows.card,
              ),
              child: _buildDetailContent(context, selectedReq, isSwahili, isModal: false),
            ),
          ),
        ],
      );
    }

    return listContent;
  }

  // Handles clicking a row/card: Desktop toggles right inspector; Mobile/Tablet opens bottom sheet
  void _handleRequestClick(BuildContext context, AssetRequest req, bool isSwahili) {
    final isDesktop = Responsive.isDesktop(context);
    if (isDesktop) {
      setState(() {
        if (_selectedRequestId == req.id) {
          _selectedRequestId = null;
        } else {
          _selectedRequestId = req.id;
        }
      });
    } else {
      _showMobileDetailBottomSheet(context, req, isSwahili);
    }
  }

  // Mobile / Tablet Draggable Bottom Sheet
  void _showMobileDetailBottomSheet(BuildContext context, AssetRequest req, bool isSwahili) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.85,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        builder: (ctx, scrollController) => Container(
          decoration: const BoxDecoration(
            color: AppColors.cardSurface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            children: [
              // Drag Handle
              Container(
                margin: const EdgeInsets.only(top: 10, bottom: 6),
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.borderLight,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  controller: scrollController,
                  child: _buildDetailContent(context, req, isSwahili, isModal: true),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Unified Detail Inspector Content (Used in Desktop Side-Panel & Mobile Bottom Sheet)
  Widget _buildDetailContent(BuildContext context, AssetRequest req, bool isSwahili, {required bool isModal}) {
    final isPending = req.status.toLowerCase() == 'pending';
    final isApproved = req.status.toLowerCase() == 'approved';
    final isCheckedOut = req.status.toLowerCase() == 'checked out' || req.status.toLowerCase() == 'checkedout';
    final isReturned = req.status.toLowerCase() == 'returned';

    final matchedAsset = widget.state.assets.where((a) =>
        (req.assetId != null && a.id == req.assetId) ||
        a.name.toLowerCase().contains(req.assetName.toLowerCase()) ||
        req.assetName.toLowerCase().contains(a.name.toLowerCase())).firstOrNull;

    final isOverdue = isCheckedOut && req.endDate != null && DateTime.now().isAfter(req.endDate!);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        // 1. Inspector Header
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: const BoxDecoration(
            color: AppColors.subtleSurface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
            border: Border(bottom: BorderSide(color: AppColors.borderLight)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppColors.primaryBlueTint,
                  borderRadius: AppRadius.radiusXs,
                ),
                child: const Icon(Icons.assignment_outlined, size: 18, color: AppColors.primaryBlue),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      req.requestCode,
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: AppColors.primaryBlue),
                    ),
                    Text(
                      isSwahili ? 'Maelezo Kamili ya Ombi' : 'Requisition Dossier',
                      style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                    ),
                  ],
                ),
              ),
              StatusBadge(status: req.status),
              const SizedBox(width: 8),
              IconButton(
                icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.textMuted),
                tooltip: isSwahili ? 'Funga' : 'Close',
                visualDensity: VisualDensity.compact,
                onPressed: () {
                  if (isModal) {
                    Navigator.of(context).pop();
                  } else {
                    setState(() => _selectedRequestId = null);
                  }
                },
              ),
            ],
          ),
        ),

        // 2. Body Details
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Overdue Alert Banner if applicable
              if (isOverdue) ...[
                Container(
                  padding: const EdgeInsets.all(10),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: AppColors.dangerBg,
                    borderRadius: AppRadius.radiusMd,
                    border: Border.all(color: AppColors.dangerRed.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.warning_amber_rounded, size: 18, color: AppColors.dangerRed),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isSwahili ? 'Kifaa hiki kimechelewa kurejeshwa stoo!' : 'Equipment is OVERDUE for return!',
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.dangerRed),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // Equipment Manifest Box
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.subtleSurface,
                  borderRadius: AppRadius.radiusMd,
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.devices_rounded, size: 16, color: AppColors.primaryBlue),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            req.assetName,
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _buildDetailRow(isSwahili ? 'Thamani / Tier' : 'Tier / Value', '${req.valueTier} (${formatTzs(req.assetValue)})'),
                    if (matchedAsset != null) ...[
                      const SizedBox(height: 6),
                      _buildDetailRow(isSwahili ? 'Tag ya Stoo' : 'Store Tag', matchedAsset.displayTag, isBold: true),
                      const SizedBox(height: 6),
                      _buildDetailRow(
                        isSwahili ? 'Hali Stoo' : 'Inventory Status',
                        '${matchedAsset.status} (${matchedAsset.availableQuantity} available)',
                      ),
                      if (matchedAsset.isSerialized && matchedAsset.serialNumber.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        _buildDetailRow('Serial Number', matchedAsset.serialNumber),
                      ],
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Requester & Mission Box
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.cardSurface,
                  borderRadius: AppRadius.radiusMd,
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 12,
                          backgroundColor: AppColors.primaryBlueTint,
                          child: Text(
                            req.requesterInitials,
                            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: AppColors.primaryBlue),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${req.requesterName} • ${req.department}',
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _buildDetailRow(isSwahili ? 'Kazi / Kusudi' : 'Project / Purpose', req.businessPurpose),
                    const SizedBox(height: 6),
                    _buildDetailRow(isSwahili ? 'Muda wa Kazi' : 'Scheduled Dates', req.dates, highlight: true),
                    if (req.waybillNumber != null) ...[
                      const SizedBox(height: 6),
                      _buildDetailRow(isSwahili ? 'Pasi ya Getini #' : 'Waybill / Pass #', req.waybillNumber!, isBold: true),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // 3. Lifecycle Progress Stepper
              Text(
                isSwahili ? 'MKOA WA MAENDELEO (LIFECYCLE)' : 'REQUISITION LIFECYCLE',
                style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: AppColors.textMuted, letterSpacing: 0.8),
              ),
              const SizedBox(height: 8),
              _buildLifecycleStep(
                title: isSwahili ? '1. Ombi Limetumwa' : '1. Requested',
                subtitle: '${req.requesterName} (${req.department})',
                isDone: true,
                isActive: isPending,
              ),
              _buildLifecycleStep(
                title: isSwahili ? '2. Uidhinishaji kwa PIN' : '2. PIN Authorized',
                subtitle: isPending
                    ? (isSwahili ? 'Linamsubiri Storekeeper/Mkuu' : 'Awaiting Storekeeper/Dept Head')
                    : (req.status == 'Rejected' ? 'Rejected' : 'Authorized & Stamped'),
                isDone: isApproved || isCheckedOut || isReturned,
                isActive: isPending,
                isError: req.status.toLowerCase() == 'rejected',
              ),
              _buildLifecycleStep(
                title: isSwahili ? '3. Kutoa Kifaa (Check-Out)' : '3. Check-Out & Gate Pass',
                subtitle: isCheckedOut || isReturned
                    ? (req.waybillNumber ?? 'Gate Pass Issued')
                    : (isApproved ? (isSwahili ? 'Tayari kwa Check-Out' : 'Ready for check-out') : 'Pending approval'),
                isDone: isCheckedOut || isReturned,
                isActive: isApproved,
              ),
              _buildLifecycleStep(
                title: isSwahili ? '4. Kupokea Kifaa (Check-In)' : '4. Check-In & Close',
                subtitle: isReturned
                    ? (isSwahili ? 'Kimerudi stoo salama' : 'Completed & Returned')
                    : (isCheckedOut ? (isSwahili ? 'Kipo nje (Checked Out)' : 'In Custody in field') : 'Not yet returned'),
                isDone: isReturned,
                isActive: isCheckedOut,
              ),
              const SizedBox(height: 16),

              // 4. Dynamic Contextual Actions Area
              if (isPending) ...[
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () async {
                          if (isModal) Navigator.of(context).pop();
                          await _handleApprove(context, req, isSwahili);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.successGreen,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                        ),
                        icon: const Icon(Icons.check_circle_outline_rounded, size: 16),
                        label: Text(
                          isSwahili ? 'Idhinisha kwa PIN' : 'Approve with PIN',
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: () async {
                        if (isModal) Navigator.of(context).pop();
                        await _handleDecline(context, req, isSwahili);
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.dangerRed,
                        side: const BorderSide(color: AppColors.dangerRed),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      ),
                      child: Text(
                        isSwahili ? 'Kataa' : 'Decline',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ] else if (isApproved) ...[
                ElevatedButton.icon(
                  onPressed: () {
                    if (isModal) Navigator.of(context).pop();
                    _showQuickHandoverDialog(context, req, isSwahili);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryBlue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  icon: const Icon(Icons.outbox_rounded, size: 16),
                  label: Text(
                    isSwahili ? 'Toa Kifaa (Check-Out & Gate Pass)' : 'Check-Out & Issue Gate Pass',
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
                  ),
                ),
              ] else if (isCheckedOut) ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _showGatePass(context, req),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primaryBlue,
                        side: const BorderSide(color: AppColors.primaryBlue),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                      icon: const Icon(Icons.qr_code_2_rounded, size: 16),
                      label: Text(
                        isSwahili ? 'Pasi ya Getini' : 'Gate Pass',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: () {
                        if (isModal) Navigator.of(context).pop();
                        _showCheckInReturnDialog(context, req, isSwahili);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.successGreen,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      ),
                      icon: const Icon(Icons.inbox_rounded, size: 16),
                      label: Text(
                        isSwahili ? 'Pokea Kifaa (Check-In)' : 'Check-In',
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ] else if (isReturned) ...[
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.successBg,
                    borderRadius: AppRadius.radiusMd,
                    border: Border.all(color: AppColors.successGreen.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.check_circle_rounded, size: 18, color: AppColors.successGreen),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isSwahili
                              ? 'Kifaa kimepokelewa na kurejeshwa stoo salama.'
                              : 'Equipment has been inspected & returned to central inventory.',
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.successGreen),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  // Lifecycle visual step helper
  Widget _buildLifecycleStep({
    required String title,
    required String subtitle,
    required bool isDone,
    required bool isActive,
    bool isError = false,
  }) {
    Color iconColor;
    IconData icon;
    if (isError) {
      iconColor = AppColors.dangerRed;
      icon = Icons.cancel_rounded;
    } else if (isDone) {
      iconColor = AppColors.successGreen;
      icon = Icons.check_circle_rounded;
    } else if (isActive) {
      iconColor = AppColors.warningAmber;
      icon = Icons.radio_button_checked_rounded;
    } else {
      iconColor = AppColors.textMuted.withValues(alpha: 0.4);
      icon = Icons.radio_button_unchecked_rounded;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: iconColor),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: isDone || isActive ? FontWeight.w700 : FontWeight.w500,
                    color: isError ? AppColors.dangerRed : (isDone || isActive ? AppColors.textPrimary : AppColors.textMuted),
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(fontSize: 10.5, color: AppColors.textMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Shows Gate Pass for any requisition
  void _showGatePass(BuildContext context, AssetRequest req) {
    final passNum = req.waybillNumber ?? 'WB-${DateTime.now().year}-${req.requestCode}';
    MinimalGatePassDialog.show(
      context: context,
      waybillNumber: passNum,
      custodian: req.requesterName,
      gigName: req.businessPurpose,
      issuedAt: req.startDate ?? DateTime.now(),
      expectedReturnDate: req.endDate,
      issuedBy: 'Magique Store',
      items: [
        GatePassItemPreview(
          tag: req.requestCode,
          name: req.assetName,
          quantity: 1,
        ),
      ],
    );
  }

  // Authorizes and approves requisition via Step-Up PIN
  Future<void> _handleApprove(BuildContext context, AssetRequest req, bool isSwahili) async {
    final messenger = ScaffoldMessenger.of(context);
    final approved = await MagiqueStepUpPinDialog.show<bool>(
      context: context,
      title: isSwahili ? 'Idhinisha Ombi la Vifaa' : 'Authorize Requisition Approval',
      subtitle: isSwahili
          ? 'Ingiza PIN yako ya usalama kuthibitisha ombi ${req.requestCode}'
          : 'Enter your 4-digit PIN to sign and approve ${req.requestCode}',
      authorizerLabel: widget.state.currentPersona.name,
      accentColor: AppColors.successGreen,
      icon: Icons.check_circle_outline_rounded,
      summaryReceipt: {
        'Requisition': req.requestCode,
        'Equipment': req.assetName,
        'Requester': req.requesterName,
        'Department': req.department,
        'Tier / Value': '${req.valueTier} (${formatTzs(req.assetValue)})',
        'Dates': req.dates,
      },
      onAuthorize: (pin) async {
        if (ApiService.hasActiveSession) {
          final res = await ApiService.approveAssetRequest(
            requestId: req.id,
            pin: pin,
            notes: 'Approved via Step-Up PIN confirmation',
          );
          if (res['success'] == true) {
            widget.state.approveAssetRequest(req.id, pin: pin);
            return const StepUpAuthOutcome<bool>(success: true, data: true);
          }
          return StepUpAuthOutcome<bool>(
            success: false,
            error: res['error']?.toString() ?? 'Invalid Security PIN. Authorization denied.',
          );
        }
        widget.state.approveAssetRequest(req.id, pin: pin);
        return const StepUpAuthOutcome<bool>(success: true, data: true);
      },
    );

    if (approved == true && mounted) {
      messenger.showSnackBar(
        SnackBar(
          content: Text('Requisition ${req.requestCode} authorized and approved with PIN!'),
          backgroundColor: AppColors.successGreen,
        ),
      );
      setState(() {});
    }
  }

  // Declines requisition with reason and Step-Up PIN
  Future<void> _handleDecline(BuildContext context, AssetRequest req, bool isSwahili) async {
    final messenger = ScaffoldMessenger.of(context);
    final reasonController = TextEditingController(text: 'Gear not available for requested period');
    final confirmedReason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(isSwahili ? 'Sababu ya Kukataa' : 'Decline Reason'),
        content: TextField(
          controller: reasonController,
          decoration: const InputDecoration(
            hintText: 'Enter reason for rejection...',
            border: OutlineInputBorder(),
          ),
          maxLines: 2,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(isSwahili ? 'Ghairi' : 'Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(reasonController.text.trim()),
            child: Text(isSwahili ? 'Endelea Kusaini' : 'Proceed to Sign'),
          ),
        ],
      ),
    );

    if (!mounted) return;
    if (confirmedReason == null || confirmedReason.isEmpty) return;

    final rejected = await MagiqueStepUpPinDialog.show<bool>(
      context: this.context,
      title: isSwahili ? 'Thibitisha Kukataa Ombi' : 'Authorize Requisition Decline',
      subtitle: isSwahili
          ? 'Ingiza PIN yako kuthibitisha kukataa ombi ${req.requestCode}'
          : 'Enter your 4-digit PIN to sign and reject ${req.requestCode}',
      authorizerLabel: widget.state.currentPersona.name,
      accentColor: AppColors.dangerRed,
      icon: Icons.cancel_outlined,
      summaryReceipt: {
        'Requisition': req.requestCode,
        'Equipment': req.assetName,
        'Requester': req.requesterName,
        'Decline Reason': confirmedReason,
      },
      onAuthorize: (pin) async {
        if (ApiService.hasActiveSession) {
          final res = await ApiService.rejectAssetRequest(
            requestId: req.id,
            pin: pin,
            reason: confirmedReason,
          );
          if (res['success'] == true) {
            widget.state.rejectAssetRequest(req.id, pin: pin, reason: confirmedReason);
            return const StepUpAuthOutcome<bool>(success: true, data: true);
          }
          return StepUpAuthOutcome<bool>(
            success: false,
            error: res['error']?.toString() ?? 'Invalid Security PIN. Rejection denied.',
          );
        }
        widget.state.rejectAssetRequest(req.id, pin: pin, reason: confirmedReason);
        return const StepUpAuthOutcome<bool>(success: true, data: true);
      },
    );

    if (rejected == true && mounted) {
      messenger.showSnackBar(
        SnackBar(
          content: Text('Requisition ${req.requestCode} declined and logged.'),
          backgroundColor: AppColors.dangerRed,
        ),
      );
      setState(() {});
    }
  }

  // Quick Handover popup modal right on the Requisitions tab
  void _showQuickHandoverDialog(BuildContext context, AssetRequest req, bool isSwahili) {
    final matchedAsset = widget.state.assets.where((a) =>
        a.name.toLowerCase().contains(req.assetName.toLowerCase()) ||
        req.assetName.toLowerCase().contains(a.name.toLowerCase())).firstOrNull;

    final assetTag = matchedAsset?.displayTag ?? req.requestCode;
    final assetName = matchedAsset?.name ?? req.assetName;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: AppRadius.radiusXl),
        contentPadding: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        content: SizedBox(
          width: Responsive.dialogWidth(ctx, maxWidth: 480),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Color(0xFF071120),
                      Color(0xFF0E1F38),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.primaryBlue.withValues(alpha: 0.2),
                        borderRadius: AppRadius.radiusMd,
                        border: Border.all(color: AppColors.primaryBlue.withValues(alpha: 0.5)),
                      ),
                      child: const Icon(Icons.outbox_rounded, color: AppColors.primaryBlue, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isSwahili ? 'KUTOA KIFAA' : 'EQUIPMENT CHECK-OUT',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.1,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isSwahili ? 'Thibitisha Check-Out' : 'Confirm Check-Out',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Summary Box
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.subtleSurface,
                        borderRadius: AppRadius.radiusMd,
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: Column(
                        children: [
                          _buildDetailRow(isSwahili ? 'Kifaa' : 'Equipment', '$assetTag · $assetName', isBold: true),
                          const SizedBox(height: 8),
                          _buildDetailRow(isSwahili ? 'Mpokeaji' : 'Custodian / Bearer', req.requesterName, isBold: true),
                          const SizedBox(height: 8),
                          _buildDetailRow(isSwahili ? 'Kitengo' : 'Department', req.department),
                          const SizedBox(height: 8),
                          _buildDetailRow(isSwahili ? 'Kazi / Tukio' : 'Project / Purpose', req.businessPurpose),
                          const SizedBox(height: 8),
                          _buildDetailRow(isSwahili ? 'Tarehe za Kazi' : 'Scheduled Dates', req.dates, highlight: true),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      isSwahili
                          ? 'Ukithibitisha, kifaa kitatolewa rasmi (Checked Out) na Pasi ya Getini (Gate Pass) itatolewa mara moja.'
                          : 'Upon confirmation, the asset will be marked Checked Out and an official digital Gate Pass will be generated.',
                      style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                    ),
                  ],
                ),
              ),

              // Action Buttons
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: const BoxDecoration(
                  color: AppColors.subtleSurface,
                  border: Border(top: BorderSide(color: AppColors.borderLight)),
                ),
                child: Wrap(
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: Text(isSwahili ? 'Ghairi' : 'Cancel'),
                    ),
                    ElevatedButton.icon(
                      onPressed: () {
                        Navigator.of(ctx).pop();

                        final waybillNumber = 'WB-${DateTime.now().year}-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';

                        if (matchedAsset != null) {
                          widget.state.dispatchAsset(
                            assetId: matchedAsset.id,
                            custodianName: req.requesterName,
                            purpose: 'GigOrProject',
                            projectName: req.businessPurpose,
                            quantity: 1,
                            expectedReturnDate: req.endDate,
                            waybillNumber: waybillNumber,
                          );
                        }

                        // Persist checkout state to AppState & Backend database
                        widget.state.checkoutAssetRequest(
                          req.id,
                          waybillNumber: waybillNumber,
                          notes: req.businessPurpose,
                        );
                        setState(() {});

                        // Pop up the clean Minimal Gate Pass immediately
                        MinimalGatePassDialog.show(
                          context: context,
                          waybillNumber: waybillNumber,
                          custodian: req.requesterName,
                          gigName: req.businessPurpose,
                          issuedAt: DateTime.now(),
                          expectedReturnDate: req.endDate,
                          issuedBy: 'Magique Central Store',
                          items: [
                            GatePassItemPreview(
                              tag: assetTag,
                              name: assetName,
                              quantity: 1,
                              serialNumber: matchedAsset?.isSerialized == true ? matchedAsset?.serialNumber : null,
                            ),
                          ],
                          onPrint: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Gate Pass printed via ESC/POS receipt thermal printer!'),
                                backgroundColor: AppColors.successGreen,
                              ),
                            );
                          },
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryBlue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      ),
                      icon: const Icon(Icons.verified_user_rounded, size: 16),
                      label: Text(
                        isSwahili ? 'Thibitisha & Toa Pasi' : 'Confirm & Issue Gate Pass',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Quick Store Check-In / Return Dialog
  void _showCheckInReturnDialog(BuildContext context, AssetRequest req, bool isSwahili) {
    bool isIntact = true;
    final notesCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: AppRadius.radiusXl),
          contentPadding: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          content: SizedBox(
            width: Responsive.dialogWidth(ctx, maxWidth: 440),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFF071120), Color(0xFF0E1F38)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.successGreen.withValues(alpha: 0.2),
                          borderRadius: AppRadius.radiusMd,
                          border: Border.all(color: AppColors.successGreen.withValues(alpha: 0.4)),
                        ),
                        child: const Icon(Icons.assignment_return_rounded, color: AppColors.successGreen, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isSwahili ? 'KUPOKEA KIFAA' : 'EQUIPMENT CHECK-IN',
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.1,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              isSwahili ? 'Thibitisha Check-In' : 'Confirm Check-In',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildDetailRow(isSwahili ? 'Kifaa' : 'Equipment', req.assetName, isBold: true),
                      const SizedBox(height: 8),
                      _buildDetailRow(isSwahili ? 'Mrejesha' : 'Returned By', req.requesterName, isBold: true),
                      const SizedBox(height: 8),
                      _buildDetailRow(isSwahili ? 'Kazi' : 'Project', req.businessPurpose),
                      const Divider(height: 24),
                      Row(
                        children: [
                          Icon(
                            isIntact ? Icons.check_circle_rounded : Icons.warning_rounded,
                            color: isIntact ? AppColors.successGreen : AppColors.warningAmber,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              isSwahili ? 'Kifaa Kimerejea Kizima / Salama' : 'Equipment Intact & Good',
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                            ),
                          ),
                          Switch(
                            value: isIntact,
                            activeColor: AppColors.successGreen,
                            onChanged: (val) => setDlgState(() => isIntact = val),
                          ),
                        ],
                      ),
                      if (!isIntact) ...[
                        const SizedBox(height: 10),
                        TextField(
                          controller: notesCtrl,
                          decoration: InputDecoration(
                            labelText: isSwahili ? 'Maelezo ya Uharibifu / Upungufu' : 'Damage / Missing Parts Notes',
                            hintText: isSwahili ? 'Mfano: Lenzi imekwaruzika...' : 'e.g. Scratch on screen, missing cable...',
                            border: const OutlineInputBorder(),
                            isDense: true,
                          ),
                          maxLines: 2,
                        ),
                      ],
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: const BoxDecoration(
                    color: AppColors.subtleSurface,
                    border: Border(top: BorderSide(color: AppColors.borderLight)),
                  ),
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 8,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        child: Text(isSwahili ? 'Ghairi' : 'Cancel'),
                      ),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isIntact ? AppColors.successGreen : AppColors.warningAmber,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          widget.state.checkInAssetRequest(
                            req.id,
                            isDamaged: !isIntact,
                            damageNotes: isIntact ? null : notesCtrl.text.trim(),
                          );
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                isSwahili
                                    ? 'Kifaa ${req.assetName} kimepokelewa stoo na ombi limefungwa.'
                                    : '${req.assetName} checked in and requisition marked Returned.',
                              ),
                              backgroundColor: AppColors.successGreen,
                            ),
                          );
                          setState(() {});
                        },
                        icon: const Icon(Icons.check_circle_outline_rounded, size: 16),
                        label: Text(
                          isSwahili ? 'Kamilisha Mapokezi' : 'Complete Check-In',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value, {bool isBold = false, bool highlight = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: isBold ? FontWeight.w800 : (highlight ? FontWeight.w700 : FontWeight.w600),
              color: highlight ? AppColors.warningAmber : AppColors.textPrimary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.end,
          ),
        ),
      ],
    );
  }

  Widget _buildRequisitionsDataTable(
    BuildContext context,
    List<AssetRequest> requests,
    AssetRequest? selectedReq,
    bool isSwahili,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardSurface,
        borderRadius: AppRadius.radiusLg,
        border: Border.all(color: AppColors.borderLight),
        boxShadow: AppShadows.card,
      ),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 700),
          child: DataTable(
            showCheckboxColumn: false,
            headingRowColor: WidgetStateProperty.all(AppColors.subtleSurface),
            headingRowHeight: 44,
            dataRowMinHeight: 52,
            dataRowMaxHeight: 58,
            horizontalMargin: 16,
            columnSpacing: 16,
            columns: [
              DataColumn(
                label: Text(
                  isSwahili ? 'Msimbo / Mwombaji' : 'Code & Requester',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                ),
              ),
              DataColumn(
                label: Text(
                  isSwahili ? 'Kifaa Kinachoombwa' : 'Requested Equipment',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                ),
              ),
              DataColumn(
                label: Text(
                  isSwahili ? 'Tarehe za Kazi' : 'Scheduled Dates',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                ),
              ),
              DataColumn(
                label: Text(
                  isSwahili ? 'Thamani (TZS)' : 'Value (TZS)',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                ),
              ),
              DataColumn(
                label: Text(
                  isSwahili ? 'Hali' : 'Status',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                ),
              ),
              DataColumn(
                label: Text(
                  isSwahili ? 'Kitendo' : 'Quick Action',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                ),
              ),
            ],
            rows: requests.map((req) {
              final isSelected = selectedReq?.id == req.id;
              final isPending = req.status.toLowerCase() == 'pending';
              final isApproved = req.status.toLowerCase() == 'approved';
              final isCheckedOut = req.status.toLowerCase() == 'checked out' || req.status.toLowerCase() == 'checkedout';

              return DataRow(
                selected: isSelected,
                color: WidgetStateProperty.resolveWith<Color?>((states) {
                  if (isSelected) return AppColors.primaryBlue.withValues(alpha: 0.08);
                  if (isPending) return AppColors.warningAmber.withValues(alpha: 0.03);
                  return null;
                }),
                onSelectChanged: (_) => _handleRequestClick(context, req, isSwahili),
                cells: [
                  // Code & Requester
                  DataCell(
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircleAvatar(
                          radius: 14,
                          backgroundColor: isSelected ? AppColors.primaryBlue : AppColors.primaryBlueTint,
                          child: Text(
                            req.requesterInitials,
                            style: TextStyle(
                              color: isSelected ? Colors.white : AppColors.primaryBlue,
                              fontWeight: FontWeight.w800,
                              fontSize: 10,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              req.requestCode,
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11.5, color: AppColors.primaryBlue),
                            ),
                            Text(
                              '${req.requesterName} (${req.department})',
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 11.5),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // Equipment & Purpose
                  DataCell(
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          req.assetName,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          req.businessPurpose,
                          style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),

                  // Dates
                  DataCell(
                    Text(
                      req.dates,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ),

                  // Value & Tier
                  DataCell(
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          formatTzs(req.assetValue),
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                        ),
                        Text(
                          req.valueTier,
                          style: const TextStyle(fontSize: 10, color: AppColors.textMuted),
                        ),
                      ],
                    ),
                  ),

                  // Status badge
                  DataCell(
                    StatusBadge(status: req.status),
                  ),

                  // Contextual action
                  DataCell(
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isPending) ...[
                          ElevatedButton(
                            onPressed: () => _handleApprove(context, req, isSwahili),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.successGreen,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              visualDensity: VisualDensity.compact,
                            ),
                            child: Text(
                              isSwahili ? 'Idhinisha' : 'Approve',
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                            ),
                          ),
                          const SizedBox(width: 6),
                          OutlinedButton(
                            onPressed: () => _handleDecline(context, req, isSwahili),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.dangerRed,
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                              visualDensity: VisualDensity.compact,
                            ),
                            child: Text(
                              isSwahili ? 'Kataa' : 'Decline',
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ] else if (isApproved) ...[
                          ElevatedButton.icon(
                            onPressed: () => _showQuickHandoverDialog(context, req, isSwahili),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primaryBlue,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                              visualDensity: VisualDensity.compact,
                            ),
                            icon: const Icon(Icons.outbox_rounded, size: 13),
                            label: Text(
                              isSwahili ? 'Toa Kifaa' : 'Check-Out',
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ] else if (isCheckedOut || req.waybillNumber != null) ...[
                          OutlinedButton.icon(
                            onPressed: () => _showGatePass(context, req),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.primaryBlue,
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                              visualDensity: VisualDensity.compact,
                            ),
                            icon: const Icon(Icons.qr_code_2_rounded, size: 13),
                            label: Text(
                              isSwahili ? 'Pasi' : 'Gate Pass',
                              style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700),
                            ),
                          ),
                          const SizedBox(width: 4),
                          ElevatedButton.icon(
                            onPressed: () => _showCheckInReturnDialog(context, req, isSwahili),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.successGreen,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                              visualDensity: VisualDensity.compact,
                            ),
                            icon: const Icon(Icons.inbox_rounded, size: 13),
                            label: Text(
                              isSwahili ? 'Pokea' : 'Check-In',
                              style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ] else ...[
                          const Icon(Icons.check_circle_outline_rounded, color: AppColors.successGreen, size: 18),
                        ],
                      ],
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primaryBlue : AppColors.subtleSurface,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: isSelected ? AppColors.primaryBlue : AppColors.borderLight),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: isSelected ? Colors.white : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
