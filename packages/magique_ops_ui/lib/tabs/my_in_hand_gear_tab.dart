import 'package:flutter/material.dart';
import 'package:magique_core/core/localization/app_strings.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';
import 'package:magique_ui/shared/widgets/common_widgets.dart';
import '../components/minimal_gate_pass_dialog.dart';
import '../components/mobile_request_bottom_sheet.dart';

class MyInHandGearTab extends StatefulWidget {
  final AppState state;

  const MyInHandGearTab({super.key, required this.state});

  @override
  State<MyInHandGearTab> createState() => _MyInHandGearTabState();
}

class _MyInHandGearTabState extends State<MyInHandGearTab> {
  int _selectedSegment = 0;
  bool _initializedDefaults = false;

  void _checkSmartDefault(int gearCount, int requestCount) {
    if (!_initializedDefaults) {
      _initializedDefaults = true;
      if (gearCount == 0 && requestCount > 0) {
        _selectedSegment = 1;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final persona = widget.state.currentPersona;
    final isSwahili = widget.state.isSwahili;
    final s = AppStrings.of(widget.state.currentLanguage);

    final myGear = widget.state.assets
        .where((a) =>
            a.assignedTo != null &&
            a.assignedTo!.toLowerCase().contains(persona.name.split(' ')[0].toLowerCase()))
        .toList();

    final myRequests = widget.state.assetRequests.where((r) {
      final firstName = persona.name.split(' ')[0].toLowerCase();
      return r.requesterName.toLowerCase().contains(firstName) ||
          r.requesterInitials.toLowerCase() == persona.initials.toLowerCase();
    }).toList();

    _checkSmartDefault(myGear.length, myRequests.length);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadius.radiusLg,
            side: const BorderSide(color: AppColors.borderLight),
          ),
          child: Padding(
            padding: AppSpacing.paddingXl,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isNarrow = constraints.maxWidth < 520;
                    final titleWidget = Row(
                      children: [
                        Expanded(
                          child: Text(
                            s.myGearTitle(persona.name),
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.sync_rounded, size: 18, color: AppColors.textMuted),
                          tooltip: s.refreshLabel,
                          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                          onPressed: () async {
                            await widget.state.syncAllLiveDataFromApi();
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(isSwahili ? 'Imesasishwa' : 'Synced'),
                                  duration: const Duration(seconds: 2),
                                  backgroundColor: AppColors.successGreen,
                                ),
                              );
                            }
                          },
                        ),
                      ],
                    );

                    final requestBtn = SizedBox(
                      height: 48,
                      child: ElevatedButton.icon(
                        onPressed: () => MobileRequestBottomSheet.show(context, widget.state),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryBlue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                        ),
                        icon: const Icon(Icons.add_circle_outline_rounded, size: 16),
                        label: Text(
                          s.gearRequestLabel,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                        ),
                      ),
                    );

                    if (isNarrow) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          titleWidget,
                          const SizedBox(height: AppSpacing.sm),
                          Align(alignment: Alignment.centerLeft, child: requestBtn),
                        ],
                      );
                    }

                    return Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(child: titleWidget),
                        const SizedBox(width: AppSpacing.md),
                        requestBtn,
                      ],
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.md),

                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: AppColors.subtleSurface,
                      borderRadius: AppRadius.radiusMd,
                      border: Border.all(color: AppColors.borderLight),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _SegmentTab(
                          label: isSwahili ? 'Mkononi (${myGear.length})' : 'With Me (${myGear.length})',
                          selected: _selectedSegment == 0,
                          onTap: () => setState(() => _selectedSegment = 0),
                        ),
                        _SegmentTab(
                          label: isSwahili ? 'Maombi (${myRequests.length})' : 'Requests (${myRequests.length})',
                          selected: _selectedSegment == 1,
                          onTap: () => setState(() => _selectedSegment = 1),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.base),

                if (_selectedSegment == 0) ...[
                  if (myGear.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: AppColors.cardSurface,
                        borderRadius: AppRadius.radiusMd,
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: Column(
                        children: [
                          const Icon(Icons.inventory_2_outlined, size: 36, color: AppColors.textMuted),
                          const SizedBox(height: 10),
                          Text(
                            s.myGearEmpty,
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                          ),
                          const SizedBox(height: 14),
                          if (myRequests.isNotEmpty) ...[
                            SizedBox(
                              height: 48,
                              child: OutlinedButton(
                                onPressed: () => setState(() => _selectedSegment = 1),
                                child: Text(
                                  isSwahili ? 'Maombi (${myRequests.length})' : 'Requests (${myRequests.length})',
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                          ],
                          SizedBox(
                            height: 48,
                            child: ElevatedButton.icon(
                              onPressed: () => MobileRequestBottomSheet.show(context, widget.state),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primaryBlue,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 18),
                              ),
                              icon: const Icon(Icons.add_circle_outline_rounded, size: 16),
                              label: Text(
                                s.gearRequestLabel,
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else ...[
                    for (final item in myGear) ...[
                      Builder(
                        builder: (context) {
                          final isLongTerm = item.isLongTermCustody ||
                              item.currentPurpose == 'PersonalWorkTool' ||
                              item.normalizedStatus == 'Personal Custody';
                          final due = item.currentDueReturnAtUtc;
                          final isOverdue = !isLongTerm && due != null && DateTime.now().isAfter(due);
                          final subtitleParts = <String>[
                            item.serialNumber,
                            item.category,
                            if (isLongTerm)
                              s.badgeAssigned
                            else if (due != null)
                              '${isOverdue ? s.badgeOverdue : (isSwahili ? 'Rudi' : 'Due')} ${due.hour.toString().padLeft(2, '0')}:${due.minute.toString().padLeft(2, '0')}',
                          ];
                          return Container(
                            padding: AppSpacing.paddingMd,
                            margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                            decoration: BoxDecoration(
                              color: AppColors.subtleSurface,
                              borderRadius: AppRadius.radiusMd,
                              border: Border.all(
                                color: isOverdue ? AppColors.dangerRed : AppColors.borderLight,
                              ),
                            ),
                            child: Row(
                              children: [
                                AssetTagBadge(tag: item.displayTag),
                                const SizedBox(width: AppSpacing.md),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(item.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                                      Text(
                                        subtitleParts.join(' · '),
                                        style: TextStyle(
                                          color: isOverdue
                                              ? AppColors.dangerRed
                                              : (isLongTerm ? AppColors.primaryBlue : AppColors.textSecondary),
                                          fontSize: 11,
                                          fontWeight: (isOverdue || isLongTerm) ? FontWeight.w700 : FontWeight.w400,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.qr_code_2_rounded, size: 20, color: AppColors.primaryBlue),
                                  tooltip: isSwahili ? 'Pasi' : 'Gate Pass',
                                  constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                                  onPressed: () {
                                    final checkout = widget.state.assetCheckoutHistory
                                        .where((h) => h.shortTag == item.displayTag && h.returnedAt == null)
                                        .firstOrNull;
                                    final passNum = checkout?.waybillNumber ?? 'WB-${DateTime.now().year}-${item.displayTag}';
                                    MinimalGatePassDialog.show(
                                      context: context,
                                      waybillNumber: passNum,
                                      custodian: checkout?.custodianName ?? persona.name,
                                      gigName: checkout?.projectName ?? (isLongTerm ? s.badgeAssigned : (isSwahili ? 'Kazi' : 'Event')),
                                      issuedAt: checkout?.dispatchedAt ?? DateTime.now(),
                                      expectedReturnDate: checkout?.expectedReturnDate ?? due,
                                      issuedBy: 'Magique Store',
                                      language: widget.state.currentLanguage,
                                      items: [
                                        GatePassItemPreview(
                                          tag: item.displayTag,
                                          name: item.name,
                                          quantity: 1,
                                          serialNumber: item.isSerialized ? item.serialNumber : null,
                                        ),
                                      ],
                                    );
                                  },
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ],
                  ],
                ] else ...[
                  if (myRequests.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: AppColors.cardSurface,
                        borderRadius: AppRadius.radiusMd,
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: Column(
                        children: [
                          const Icon(Icons.assignment_outlined, size: 36, color: AppColors.textMuted),
                          const SizedBox(height: 10),
                          Text(
                            isSwahili ? 'Hakuna maombi' : 'No requests',
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                          ),
                          const SizedBox(height: 14),
                          SizedBox(
                            height: 48,
                            child: ElevatedButton.icon(
                              onPressed: () => MobileRequestBottomSheet.show(context, widget.state),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primaryBlue,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 18),
                              ),
                              icon: const Icon(Icons.add_circle_outline_rounded, size: 16),
                              label: Text(
                                s.gearRequestLabel,
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    for (final req in myRequests) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                        decoration: BoxDecoration(
                          color: AppColors.cardSurface,
                          borderRadius: AppRadius.radiusMd,
                          border: Border.all(color: AppColors.borderLight),
                        ),
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final isNarrow = constraints.maxWidth < 450;
                            final showGatePass = req.status.toLowerCase() == 'checked out' || req.waybillNumber != null;

                            Widget buildGatePassButton() => SizedBox(
                              height: 48,
                              child: OutlinedButton.icon(
                                onPressed: () {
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
                                },
                                icon: const Icon(Icons.qr_code_rounded, size: 14, color: AppColors.primaryBlue),
                                label: Text(
                                  isSwahili ? 'Pasi' : 'Gate Pass',
                                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.primaryBlue),
                                ),
                              ),
                            );

                            if (isNarrow) {
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Wrap(
                                    alignment: WrapAlignment.spaceBetween,
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    spacing: 8,
                                    children: [
                                      AssetTagBadge(tag: req.requestCode, fontSize: 10.5),
                                      _buildStatusBadge(req.status, isSwahili),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(req.assetName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                                  Text('${req.department} · ${req.dates}', style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                                  if (showGatePass) ...[
                                    const SizedBox(height: 8),
                                    Align(alignment: Alignment.centerRight, child: buildGatePassButton()),
                                  ],
                                ],
                              );
                            }

                            return Row(
                              children: [
                                AssetTagBadge(tag: req.requestCode, fontSize: 10.5),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(req.assetName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                                      Text('${req.department} · ${req.dates}', style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                                    ],
                                  ),
                                ),
                                _buildStatusBadge(req.status, isSwahili),
                                if (showGatePass) ...[
                                  const SizedBox(width: 8),
                                  buildGatePassButton(),
                                ],
                              ],
                            );
                          },
                        ),
                      ),
                    ],
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStatusBadge(String status, bool isSwahili) {
    final lower = status.toLowerCase();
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
    } else if (lower == 'checkedout' || lower == 'checked out') {
      tone = TrafficLightTone.amber;
      label = isSwahili ? 'Mkononi' : 'With Staff';
    } else {
      tone = TrafficLightTone.amber;
      label = isSwahili ? 'Inasubiri' : 'Pending';
    }

    return MagiqueStatusBadge.trafficLight(status: label, tone: tone);
  }
}

class _SegmentTab extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SegmentTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.radiusSm,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: AppRadius.radiusSm,
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 3,
                    offset: const Offset(0, 1),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? AppColors.textPrimary : AppColors.textMuted,
          ),
        ),
      ),
    );
  }
}
