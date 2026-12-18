import 'package:flutter/material.dart';
import 'package:magique_core/core/localization/app_strings.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/core/utils/responsive.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';
import 'package:magique_ui/shared/widgets/common_widgets.dart';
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
    final s = AppStrings.of(widget.state.currentLanguage);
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

    final selectedReq = _selectedRequestId != null
        ? allRequests.where((r) => r.id == _selectedRequestId).firstOrNull
        : null;

    final listContent = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Filter Bar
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
                    s.titleHead,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
                  ),
                  if (pendingCount > 0)
                    MagiqueStatusBadge.trafficLight(
                      status: isSwahili ? '$pendingCount Zinasubiri' : '$pendingCount Pending',
                      tone: TrafficLightTone.amber,
                    ),
                ],
              ),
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
                      label: isSwahili ? 'Zinazosubiri ($pendingCount)' : 'Waiting ($pendingCount)',
                      isSelected: _selectedStatusFilter == 'PENDING',
                      onTap: () => setState(() => _selectedStatusFilter = 'PENDING'),
                    ),
                    const SizedBox(width: 6),
                    _FilterChip(
                      label: isSwahili ? 'Kwenye Kazi' : 'At Event',
                      isSelected: _selectedStatusFilter == 'CHECKED_OUT',
                      onTap: () => setState(() => _selectedStatusFilter = 'CHECKED_OUT'),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      icon: const Icon(Icons.sync_rounded, size: 18, color: AppColors.textMuted),
                      tooltip: s.refreshLabel,
                      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                      onPressed: () async {
                        await widget.state.syncAllLiveDataFromApi();
                        if (mounted) setState(() {});
                      },
                    ),
                    if (isDesktop) ...[
                      const SizedBox(width: 6),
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
                              tooltip: s.tooltipTableView,
                              onPressed: () => setState(() => _useTableView = true),
                              visualDensity: VisualDensity.compact,
                            ),
                            IconButton(
                              icon: Icon(
                                Icons.view_agenda_outlined,
                                size: 17,
                                color: !_useTableView ? AppColors.primaryBlue : AppColors.textMuted,
                              ),
                              tooltip: s.tooltipCardView,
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

        if (filteredRequests.isEmpty)
          Container(
            padding: const EdgeInsets.all(32),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.cardSurface,
              borderRadius: AppRadius.radiusLg,
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Column(
              children: [
                const Icon(Icons.mark_email_read_outlined, size: 42, color: AppColors.textMuted),
                const SizedBox(height: 10),
                Text(
                  isSwahili ? 'Hakuna maombi' : 'No asset requests',
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                ),
              ],
            ),
          )
        else if (_useTableView && isDesktop)
          _buildRequisitionsDataTable(context, filteredRequests, selectedReq, isSwahili, s)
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
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.primaryBlue.withValues(alpha: 0.04)
                          : AppColors.cardSurface,
                      borderRadius: AppRadius.radiusMd,
                      border: Border.all(
                        color: isSelected
                            ? AppColors.primaryBlue
                            : (isPending ? AppColors.warningAmber.withValues(alpha: 0.45) : AppColors.borderLight),
                        width: isSelected ? 2.0 : (isPending ? 1.5 : 1.0),
                      ),
                      boxShadow: isPending ? AppShadows.card : null,
                    ),
                    child: LayoutBuilder(
                      builder: (context, cardConstraints) {
                        final isCompact = cardConstraints.maxWidth < 800;

                        if (isCompact) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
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
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        Text(
                                          '${req.requesterName} · ${req.department}',
                                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    formatTzs(req.assetValue),
                                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: AppColors.textPrimary),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                '${req.assetName} · ${req.dates}',
                                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                              ),
                              const SizedBox(height: 10),
                              _buildCardActions(context, req, isPending, isSwahili),
                            ],
                          );
                        }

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
                              flex: 3,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    spacing: 8,
                                    runSpacing: 2,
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
                                        '${req.requesterName} · ${req.department}',
                                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${req.assetName} · ${req.dates}',
                                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 2,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    formatTzs(req.assetValue),
                                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    req.businessPurpose,
                                    style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.end,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 14),
                            Flexible(
                              fit: FlexFit.loose,
                              child: _buildCardActions(context, req, isPending, isSwahili),
                            ),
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

    if (isDesktop && selectedReq != null) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: listContent),
          const SizedBox(width: AppSpacing.md),
          SizedBox(
            width: 380,
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.cardSurface,
                borderRadius: AppRadius.radiusLg,
                border: Border.all(color: AppColors.borderLight),
                boxShadow: AppShadows.card,
              ),
              child: _buildDetailContent(context, selectedReq, isSwahili, s, isModal: false),
            ),
          ),
        ],
      );
    }

    return listContent;
  }

  Widget _buildCardActions(BuildContext context, AssetRequest req, bool isPending, bool isSwahili) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (isPending) ...[
          SizedBox(
            height: 48,
            child: ElevatedButton.icon(
              onPressed: () => _handleApprove(context, req, isSwahili),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.successGreen,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 14),
              ),
              icon: const Icon(Icons.check_rounded, size: 16),
              label: Text(
                isSwahili ? 'Idhinisha' : 'Approve',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
          ),
          SizedBox(
            height: 48,
            child: OutlinedButton(
              onPressed: () => _handleDecline(context, req, isSwahili),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.dangerRed,
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              child: Text(
                isSwahili ? 'Kataa' : 'Decline',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ] else ...[
          _requestStatusBadge(req.status, isSwahili),
          if (req.status.toLowerCase() == 'approved')
            SizedBox(
              height: 48,
              child: ElevatedButton.icon(
                onPressed: () => _showQuickHandoverDialog(context, req, isSwahili),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryBlue,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                icon: const Icon(Icons.outbox_rounded, size: 15),
                label: Text(
                  isSwahili ? 'Toa Kifaa' : 'Check-Out',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
            )
          else if (req.status.toLowerCase() == 'checked out' || req.waybillNumber != null)
            SizedBox(
              height: 48,
              child: OutlinedButton.icon(
                onPressed: () => _showGatePass(context, req),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primaryBlue,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                icon: const Icon(Icons.qr_code_2_rounded, size: 15),
                label: Text(
                  isSwahili ? 'Pasi' : 'Gate Pass',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
            ),
        ],
      ],
    );
  }

  Widget _requestStatusBadge(String rawStatus, bool isSwahili) {
    final lower = rawStatus.toLowerCase();
    final TrafficLightTone tone;
    final String label;
    if (lower == 'approved' || lower == 'returned') {
      tone = TrafficLightTone.green;
      label = lower == 'approved'
          ? (isSwahili ? 'Imeidhinishwa' : 'Approved')
          : (isSwahili ? 'Imerudi' : 'Returned');
    } else if (lower == 'rejected') {
      tone = TrafficLightTone.red;
      label = isSwahili ? 'Imekataliwa' : 'Rejected';
    } else if (lower == 'checked out' || lower == 'checkedout') {
      tone = TrafficLightTone.amber;
      label = isSwahili ? 'Imetolewa' : 'Checked Out';
    } else {
      tone = TrafficLightTone.amber;
      label = isSwahili ? 'Inasubiri' : 'Pending';
    }
    return MagiqueStatusBadge.trafficLight(status: label, tone: tone);
  }

  void _handleRequestClick(BuildContext context, AssetRequest req, bool isSwahili) {
    final isDesktop = Responsive.isDesktop(context);
    if (isDesktop) {
      setState(() {
        _selectedRequestId = _selectedRequestId == req.id ? null : req.id;
      });
    } else {
      _showMobileDetailBottomSheet(context, req, isSwahili);
    }
  }

  void _showMobileDetailBottomSheet(BuildContext context, AssetRequest req, bool isSwahili) {
    final s = AppStrings.of(widget.state.currentLanguage);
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
                  child: _buildDetailContent(context, req, isSwahili, s, isModal: true),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetailContent(
    BuildContext context,
    AssetRequest req,
    bool isSwahili,
    AppStrings s, {
    required bool isModal,
  }) {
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
        // Inspector Header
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
                      s.gearRequestLabel,
                      style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                    ),
                  ],
                ),
              ),
              _requestStatusBadge(req.status, isSwahili),
              const SizedBox(width: 6),
              IconButton(
                icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.textMuted),
                tooltip: s.btnClose,
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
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

        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isOverdue)
                Container(
                  padding: const EdgeInsets.all(10),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: AppColors.dangerRedBg,
                    borderRadius: AppRadius.radiusMd,
                    border: Border.all(color: AppColors.dangerRed.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.warning_amber_rounded, size: 18, color: AppColors.dangerRed),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isSwahili ? 'Imechelewa Kurudi' : 'Overdue Return',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.dangerRed),
                        ),
                      ),
                    ],
                  ),
                ),

              // Equipment Box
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
                          child: Text(req.assetName, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _buildDetailRow(s.colValue, formatTzs(req.assetValue)),
                    if (matchedAsset != null) ...[
                      const SizedBox(height: 6),
                      _buildDetailRow(s.colTag, matchedAsset.displayTag, isBold: true),
                      const SizedBox(height: 6),
                      _buildDetailRow(s.colAvailable, '${matchedAsset.availableQuantity}'),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Requester Box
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
                            '${req.requesterName} · ${req.department}',
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _buildDetailRow(s.fieldJobName, req.businessPurpose),
                    const SizedBox(height: 6),
                    _buildDetailRow(isSwahili ? 'Tarehe' : 'Dates', req.dates, highlight: true),
                    if (req.waybillNumber != null) ...[
                      const SizedBox(height: 6),
                      _buildDetailRow(isSwahili ? 'Pasi #' : 'Pass #', req.waybillNumber!, isBold: true),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Stage Progress
              Text(
                isSwahili ? 'HATUA' : 'STAGE',
                style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: AppColors.textMuted, letterSpacing: 0.8),
              ),
              const SizedBox(height: 8),
              _buildLifecycleStep(
                title: isSwahili ? '1. Imeombwa' : '1. Requested',
                subtitle: req.requesterName,
                isDone: true,
                isActive: isPending,
              ),
              _buildLifecycleStep(
                title: isSwahili ? '2. PIN Tayari' : '2. PIN Approved',
                subtitle: isPending
                    ? (isSwahili ? 'Inasubiri Idhini' : 'Waiting')
                    : (req.status == 'Rejected' ? (isSwahili ? 'Imekataliwa' : 'Rejected') : (isSwahili ? 'Imeidhinishwa' : 'Approved')),
                isDone: isApproved || isCheckedOut || isReturned,
                isActive: isPending,
                isError: req.status.toLowerCase() == 'rejected',
              ),
              _buildLifecycleStep(
                title: isSwahili ? '3. Imetolewa' : '3. Checked Out',
                subtitle: isCheckedOut || isReturned
                    ? (req.waybillNumber ?? (isSwahili ? 'Pasi Imetolewa' : 'Pass Issued'))
                    : (isApproved ? (isSwahili ? 'Tayari' : 'Ready') : (isSwahili ? 'Inasubiri' : 'Waiting')),
                isDone: isCheckedOut || isReturned,
                isActive: isApproved,
              ),
              _buildLifecycleStep(
                title: isSwahili ? '4. Imerudi' : '4. Returned',
                subtitle: isReturned
                    ? (isSwahili ? 'Imerudi Stoo' : 'In Store')
                    : (isCheckedOut ? (isSwahili ? 'Kwenye Kazi' : 'At Event') : (isSwahili ? 'Bado' : 'Not Yet')),
                isDone: isReturned,
                isActive: isCheckedOut,
              ),
              const SizedBox(height: 16),

              // Actions
              if (isPending) ...[
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: ElevatedButton.icon(
                          onPressed: () async {
                            if (isModal) Navigator.of(context).pop();
                            await _handleApprove(context, req, isSwahili);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.successGreen,
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.check_circle_outline_rounded, size: 16),
                          label: Text(
                            isSwahili ? 'Idhinisha' : 'Approve',
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      height: 48,
                      child: OutlinedButton(
                        onPressed: () async {
                          if (isModal) Navigator.of(context).pop();
                          await _handleDecline(context, req, isSwahili);
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.dangerRed,
                          side: const BorderSide(color: AppColors.dangerRed),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                        ),
                        child: Text(
                          isSwahili ? 'Kataa' : 'Decline',
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                        ),
                      ),
                    ),
                  ],
                ),
              ] else if (isApproved) ...[
                SizedBox(
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      if (isModal) Navigator.of(context).pop();
                      _showQuickHandoverDialog(context, req, isSwahili);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryBlue,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.outbox_rounded, size: 16),
                    label: Text(
                      isSwahili ? 'Toa Kifaa' : 'Check-Out',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
                    ),
                  ),
                ),
              ] else if (isCheckedOut) ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    SizedBox(
                      height: 48,
                      child: OutlinedButton.icon(
                        onPressed: () => _showGatePass(context, req),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primaryBlue,
                          side: const BorderSide(color: AppColors.primaryBlue),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        icon: const Icon(Icons.qr_code_2_rounded, size: 16),
                        label: Text(
                          isSwahili ? 'Pasi' : 'Gate Pass',
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                        ),
                      ),
                    ),
                    SizedBox(
                      height: 48,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          if (isModal) Navigator.of(context).pop();
                          _showCheckInReturnDialog(context, req, isSwahili);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.successGreen,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                        ),
                        icon: const Icon(Icons.inbox_rounded, size: 16),
                        label: Text(
                          isSwahili ? 'Pokea' : 'Check-In',
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                        ),
                      ),
                    ),
                  ],
                ),
              ] else if (isReturned) ...[
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.successGreenBg,
                    borderRadius: AppRadius.radiusMd,
                    border: Border.all(color: AppColors.successGreen.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.check_circle_rounded, size: 18, color: AppColors.successGreen),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isSwahili ? 'Imerudi Stoo' : 'Returned to Store',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.successGreen),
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
      language: widget.state.currentLanguage,
      items: [
        GatePassItemPreview(
          tag: req.requestCode,
          name: req.assetName,
          quantity: 1,
        ),
      ],
    );
  }

  Future<void> _handleApprove(BuildContext context, AssetRequest req, bool isSwahili) async {
    final messenger = ScaffoldMessenger.of(context);
    final approved = await MagiqueStepUpPinDialog.show<bool>(
      context: context,
      title: isSwahili ? 'Idhinisha Ombi' : 'Approve Request',
      subtitle: req.requestCode,
      authorizerLabel: widget.state.currentPersona.name,
      accentColor: AppColors.successGreen,
      icon: Icons.check_circle_outline_rounded,
      isSwahili: isSwahili,
      summaryReceipt: {
        isSwahili ? 'Ombi' : 'Request': req.requestCode,
        isSwahili ? 'Kifaa' : 'Asset': req.assetName,
        isSwahili ? 'Mwombaji' : 'Staff': req.requesterName,
        isSwahili ? 'Tarehe' : 'Dates': req.dates,
      },
      onAuthorize: (pin) async {
        if (ApiService.hasActiveSession) {
          final res = await ApiService.approveAssetRequest(
            requestId: req.id,
            pin: pin,
            notes: 'Approved via PIN',
          );
          if (res['success'] == true) {
            widget.state.approveAssetRequest(req.id, pin: pin);
            return const StepUpAuthOutcome<bool>(success: true, data: true);
          }
          return StepUpAuthOutcome<bool>(
            success: false,
            error: res['error']?.toString() ?? (isSwahili ? 'PIN si sahihi' : 'Wrong PIN'),
          );
        }
        widget.state.approveAssetRequest(req.id, pin: pin);
        return const StepUpAuthOutcome<bool>(success: true, data: true);
      },
    );

    if (approved == true && mounted) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(isSwahili ? 'Imeidhinishwa: ${req.requestCode}' : 'Approved: ${req.requestCode}'),
          backgroundColor: AppColors.successGreen,
        ),
      );
      setState(() {});
    }
  }

  Future<void> _handleDecline(BuildContext context, AssetRequest req, bool isSwahili) async {
    final messenger = ScaffoldMessenger.of(context);
    final reasonController = TextEditingController(
      text: isSwahili ? 'Hakuna kifaa stoo' : 'Not available',
    );
    final confirmedReason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(isSwahili ? 'Sababu ya Kukataa' : 'Decline Reason'),
        content: TextField(
          controller: reasonController,
          decoration: InputDecoration(
            hintText: isSwahili ? 'Andika sababu...' : 'Reason...',
            border: const OutlineInputBorder(),
          ),
          maxLines: 2,
        ),
        actions: [
          SizedBox(
            height: 48,
            child: TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(isSwahili ? 'Ghairi' : 'Cancel'),
            ),
          ),
          SizedBox(
            height: 48,
            child: ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(reasonController.text.trim()),
              child: Text(isSwahili ? 'Endelea' : 'Next'),
            ),
          ),
        ],
      ),
    );

    if (!mounted) return;
    if (confirmedReason == null || confirmedReason.isEmpty) return;

    final rejected = await MagiqueStepUpPinDialog.show<bool>(
      context: this.context,
      title: isSwahili ? 'Kataa Ombi' : 'Decline Request',
      subtitle: req.requestCode,
      authorizerLabel: widget.state.currentPersona.name,
      accentColor: AppColors.dangerRed,
      icon: Icons.cancel_outlined,
      isSwahili: isSwahili,
      summaryReceipt: {
        isSwahili ? 'Ombi' : 'Request': req.requestCode,
        isSwahili ? 'Kifaa' : 'Asset': req.assetName,
        isSwahili ? 'Mwombaji' : 'Staff': req.requesterName,
        isSwahili ? 'Sababu' : 'Reason': confirmedReason,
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
            error: res['error']?.toString() ?? (isSwahili ? 'PIN si sahihi' : 'Wrong PIN'),
          );
        }
        widget.state.rejectAssetRequest(req.id, pin: pin, reason: confirmedReason);
        return const StepUpAuthOutcome<bool>(success: true, data: true);
      },
    );

    if (rejected == true && mounted) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(isSwahili ? 'Imekataliwa: ${req.requestCode}' : 'Declined: ${req.requestCode}'),
          backgroundColor: AppColors.dangerRed,
        ),
      );
      setState(() {});
    }
  }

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
          width: Responsive.dialogWidth(ctx, maxWidth: 460),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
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
                        color: AppColors.primaryBlue.withValues(alpha: 0.2),
                        borderRadius: AppRadius.radiusMd,
                        border: Border.all(color: AppColors.primaryBlue.withValues(alpha: 0.5)),
                      ),
                      child: const Icon(Icons.outbox_rounded, color: AppColors.primaryBlue, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        isSwahili ? 'TOA KIFAA' : 'CHECK OUT',
                        style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.subtleSurface,
                    borderRadius: AppRadius.radiusMd,
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: Column(
                    children: [
                      _buildDetailRow(isSwahili ? 'Kifaa' : 'Asset', '$assetTag · $assetName', isBold: true),
                      const SizedBox(height: 8),
                      _buildDetailRow(isSwahili ? 'Mpokeaji' : 'With Staff', req.requesterName, isBold: true),
                      const SizedBox(height: 8),
                      _buildDetailRow(isSwahili ? 'Tukio' : 'Event', req.businessPurpose),
                      const SizedBox(height: 8),
                      _buildDetailRow(isSwahili ? 'Tarehe' : 'Dates', req.dates, highlight: true),
                    ],
                  ),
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
                  runSpacing: 8,
                  children: [
                    SizedBox(
                      height: 48,
                      child: TextButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        child: Text(isSwahili ? 'Ghairi' : 'Cancel'),
                      ),
                    ),
                    SizedBox(
                      height: 48,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          Navigator.of(ctx).pop();

                          final waybillNumber =
                              'WB-${DateTime.now().year}-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';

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

                          widget.state.checkoutAssetRequest(
                            req.id,
                            waybillNumber: waybillNumber,
                            notes: req.businessPurpose,
                          );
                          setState(() {});

                          MinimalGatePassDialog.show(
                            context: context,
                            waybillNumber: waybillNumber,
                            custodian: req.requesterName,
                            gigName: req.businessPurpose,
                            issuedAt: DateTime.now(),
                            expectedReturnDate: req.endDate,
                            issuedBy: 'Magique Store',
                            language: widget.state.currentLanguage,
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
                                SnackBar(
                                  content: Text(isSwahili ? 'Pasi imechapishwa' : 'Gate Pass printed'),
                                  backgroundColor: AppColors.successGreen,
                                ),
                              );
                            },
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryBlue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                        ),
                        icon: const Icon(Icons.verified_user_rounded, size: 16),
                        label: Text(
                          isSwahili ? 'Toa Pasi' : 'Issue Pass',
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                        ),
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
                        child: Text(
                          isSwahili ? 'POKEA KIFAA' : 'CHECK IN',
                          style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800),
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
                      _buildDetailRow(isSwahili ? 'Kifaa' : 'Asset', req.assetName, isBold: true),
                      const SizedBox(height: 8),
                      _buildDetailRow(isSwahili ? 'Mrejesha' : 'Staff', req.requesterName, isBold: true),
                      const Divider(height: 22),
                      Row(
                        children: [
                          Icon(
                            isIntact ? Icons.check_circle_rounded : Icons.warning_rounded,
                            color: isIntact ? AppColors.successGreen : AppColors.dangerRed,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              isSwahili ? 'Kifaa ni kizima?' : 'Asset OK?',
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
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
                            labelText: isSwahili ? 'Tatizo' : 'Damage Note',
                            hintText: isSwahili ? 'mf. Waya umekatika' : 'e.g. Broken cable',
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
                    runSpacing: 8,
                    children: [
                      SizedBox(
                        height: 48,
                        child: TextButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          child: Text(isSwahili ? 'Ghairi' : 'Cancel'),
                        ),
                      ),
                      SizedBox(
                        height: 48,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isIntact ? AppColors.successGreen : AppColors.dangerRed,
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
                                content: Text(isSwahili ? 'Kimepokelewa: ${req.assetName}' : 'Returned: ${req.assetName}'),
                                backgroundColor: AppColors.successGreen,
                              ),
                            );
                            setState(() {});
                          },
                          icon: const Icon(Icons.check_circle_outline_rounded, size: 16),
                          label: Text(
                            isSwahili ? 'Pokea Salama' : 'Mark Returned',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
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
        Text(label, style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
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
    AppStrings s,
  ) {
    return MagiqueDataTable<AssetRequest>(
      items: requests,
      itemId: (req) => req.id,
      title: s.titleHead,
      isSwahili: isSwahili,
      showDensityToggle: true,
      availablePageSizes: const [10, 20, 50],
      initialPageSize: 10,
      searchHint: isSwahili ? 'Tafuta ombi...' : 'Search requests...',
      searchMatcher: (req, q) =>
          req.requestCode.toLowerCase().contains(q) ||
          req.requesterName.toLowerCase().contains(q) ||
          req.department.toLowerCase().contains(q) ||
          req.assetName.toLowerCase().contains(q) ||
          req.businessPurpose.toLowerCase().contains(q) ||
          req.status.toLowerCase().contains(q),
      onRowTap: (req) => _handleRequestClick(context, req, isSwahili),
      columns: [
        MagiqueTableColumn<AssetRequest>(
          id: 'requester',
          label: isSwahili ? 'MWOMBAJI' : 'STAFF',
          sortable: true,
          comparator: (a, b) => a.requestCode.compareTo(b.requestCode),
          cellBuilder: (ctx, req) {
            final isSelected = selectedReq?.id == req.id;
            return Row(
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
                      req.requesterName,
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 11.5),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
        MagiqueTableColumn<AssetRequest>(
          id: 'equipment',
          label: isSwahili ? 'KIFAA' : 'ASSET',
          sortable: true,
          comparator: (a, b) => a.assetName.compareTo(b.assetName),
          cellBuilder: (ctx, req) => Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(req.assetName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12), overflow: TextOverflow.ellipsis),
              Text(req.businessPurpose, style: const TextStyle(fontSize: 11, color: AppColors.textMuted), overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
        MagiqueTableColumn<AssetRequest>(
          id: 'dates',
          label: isSwahili ? 'TAREHE' : 'DATES',
          sortable: true,
          comparator: (a, b) => a.dates.compareTo(b.dates),
          cellBuilder: (ctx, req) => Text(req.dates, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        ),
        MagiqueTableColumn<AssetRequest>(
          id: 'value',
          label: s.colValue,
          numeric: true,
          sortable: true,
          comparator: (a, b) => a.assetValue.compareTo(b.assetValue),
          cellBuilder: (ctx, req) => Text(
            formatTzs(req.assetValue),
            style: AppTypography.tabularStyle(fontWeight: FontWeight.w800, fontSize: 12),
          ),
        ),
        MagiqueTableColumn<AssetRequest>(
          id: 'status',
          label: s.colStatus,
          sortable: true,
          comparator: (a, b) => a.status.compareTo(b.status),
          cellBuilder: (ctx, req) => _requestStatusBadge(req.status, isSwahili),
        ),
        MagiqueTableColumn<AssetRequest>(
          id: 'actions',
          label: s.colActions,
          isActionColumn: true,
          cellBuilder: (ctx, req) {
            final isPending = req.status.toLowerCase() == 'pending';
            final isApproved = req.status.toLowerCase() == 'approved';
            final isCheckedOut = req.status.toLowerCase() == 'checked out' || req.status.toLowerCase() == 'checkedout';

            return Row(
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
                    child: Text(isSwahili ? 'Idhinisha' : 'Approve', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(width: 6),
                  OutlinedButton(
                    onPressed: () => _handleDecline(context, req, isSwahili),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.dangerRed,
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                      visualDensity: VisualDensity.compact,
                    ),
                    child: Text(isSwahili ? 'Kataa' : 'Decline', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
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
                    label: Text(isSwahili ? 'Toa Kifaa' : 'Check-Out', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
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
                    label: Text(isSwahili ? 'Pasi' : 'Gate Pass', style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700)),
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
                    label: Text(isSwahili ? 'Pokea' : 'Check-In', style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700)),
                  ),
                ] else ...[
                  const Icon(Icons.check_circle_outline_rounded, color: AppColors.successGreen, size: 18),
                ],
              ],
            );
          },
        ),
      ],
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
        constraints: const BoxConstraints(minHeight: 48),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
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
