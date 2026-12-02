import 'package:flutter/material.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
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
  int _selectedSegment = 0; // 0: Equipment in Hand, 1: My Requests
  bool _initializedDefaults = false;

  void _checkSmartDefault(int gearCount, int requestCount) {
    if (!_initializedDefaults) {
      _initializedDefaults = true;
      // Smart Fallback: If 0 items in hand but user has active requests, open My Requests tab
      if (gearCount == 0 && requestCount > 0) {
        _selectedSegment = 1;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final persona = widget.state.currentPersona;
    final isSwahili = widget.state.isSwahili;

    final myGear = widget.state.assets.where((a) =>
        a.assignedTo != null && a.assignedTo!.toLowerCase().contains(persona.name.split(' ')[0].toLowerCase())).toList();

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
                // Header with live sync refresh and Request Button
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isNarrow = constraints.maxWidth < 520;
                    final titleWidget = Row(
                      children: [
                        Expanded(
                          child: Text(
                            isSwahili ? 'Vifaa Vyangu (${persona.name})' : 'My Equipment (${persona.name})',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                          ),
                        ),
                        const SizedBox(width: 6),
                        IconButton(
                          icon: const Icon(Icons.sync_rounded, size: 16, color: AppColors.textMuted),
                          tooltip: isSwahili ? 'Sasisha kutoka Database' : 'Sync live from Database',
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          onPressed: () async {
                            await widget.state.syncAllLiveDataFromApi();
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    isSwahili
                                        ? 'Taarifa zimesasishwa kutoka kwenye Database.'
                                        : 'Synced live data from database.',
                                  ),
                                  duration: const Duration(seconds: 2),
                                  backgroundColor: AppColors.primaryBlue,
                                ),
                              );
                            }
                          },
                        ),
                      ],
                    );

                    final requestBtn = ElevatedButton.icon(
                      onPressed: () => MobileRequestBottomSheet.show(context, widget.state),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryBlue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      ),
                      icon: const Icon(Icons.add_circle_outline_rounded, size: 16),
                      label: Text(
                        isSwahili ? 'Omba Kifaa' : 'Request Equipment',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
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

                // Segmented Switcher: [ In Hand (0) ] | [ My Requests (X) ]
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
                          label: isSwahili
                              ? 'Vifaa Mkononi (${myGear.length})'
                              : 'Equipment in Hand (${myGear.length})',
                          selected: _selectedSegment == 0,
                          onTap: () => setState(() => _selectedSegment = 0),
                        ),
                        _SegmentTab(
                          label: isSwahili
                              ? 'Maombi Yangu (${myRequests.length})'
                              : 'My Requests (${myRequests.length})',
                          selected: _selectedSegment == 1,
                          onTap: () => setState(() => _selectedSegment = 1),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.base),

                // VIEW 0: Equipment Currently in Hand
                if (_selectedSegment == 0) ...[
                  if (myGear.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(24),
                      margin: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.cardSurface,
                        borderRadius: AppRadius.radiusMd,
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppColors.subtleSurface,
                              shape: BoxShape.circle,
                              border: Border.all(color: AppColors.borderLight),
                            ),
                            child: const Icon(Icons.inventory_2_outlined, size: 36, color: AppColors.textMuted),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            isSwahili ? 'Huna kifaa mkononi kwa sasa' : 'No equipment checked out right now',
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: AppColors.textPrimary),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            isSwahili
                                ? 'Vifaa unavyokabidhiwa kutoka stoo kwa ajili ya kazi au matukio vitaonekana hapa.'
                                : 'Company assets assigned to you for field gigs, recordings, or shoots will appear here.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted),
                          ),
                          const SizedBox(height: 18),
                          if (myRequests.isNotEmpty) ...[
                            // Cross-Promotion fallback banner
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              decoration: BoxDecoration(
                                color: AppColors.primaryBlueTint,
                                borderRadius: AppRadius.radiusMd,
                                border: Border.all(color: AppColors.primaryBlue.withValues(alpha: 0.3)),
                              ),
                              child: Wrap(
                                alignment: WrapAlignment.center,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 8,
                                runSpacing: 4,
                                children: [
                                  const Icon(Icons.assignment_turned_in_rounded, size: 16, color: AppColors.primaryBlue),
                                  Text(
                                    isSwahili
                                        ? 'Una maombi ${myRequests.length} yanayosubiri stoo'
                                        : 'You have ${myRequests.length} request(s) tracked in the store queue',
                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.primaryBlue),
                                  ),
                                  TextButton(
                                    onPressed: () => setState(() => _selectedSegment = 1),
                                    style: TextButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    ),
                                    child: Text(
                                      isSwahili ? 'Tazama Maombi →' : 'View Requests →',
                                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                          ],
                          ElevatedButton.icon(
                            onPressed: () => MobileRequestBottomSheet.show(context, widget.state),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primaryBlue,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                            ),
                            icon: const Icon(Icons.add_circle_outline_rounded, size: 16),
                            label: Text(
                              isSwahili ? 'Omba Kifaa cha Kazi' : 'Request Equipment for Work',
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    for (final item in myGear) ...[
                      Container(
                        padding: AppSpacing.paddingMd,
                        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                        decoration: BoxDecoration(
                          color: AppColors.subtleSurface,
                          borderRadius: AppRadius.radiusMd,
                          border: Border.all(color: AppColors.borderLight),
                        ),
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final isNarrow = constraints.maxWidth < 450;

                            Widget buildGatePassButton() => IconButton(
                              icon: const Icon(Icons.qr_code_2_rounded, size: 20, color: AppColors.primaryBlue),
                              tooltip: isSwahili ? 'Pasi ya Getini' : 'View Gate Pass',
                              visualDensity: VisualDensity.compact,
                              onPressed: () {
                                final checkout = widget.state.assetCheckoutHistory.where((h) => h.shortTag == item.displayTag && h.returnedAt == null).firstOrNull;
                                final passNum = checkout?.waybillNumber ?? 'WB-${DateTime.now().year}-${item.displayTag}';
                                MinimalGatePassDialog.show(
                                  context: context,
                                  waybillNumber: passNum,
                                  custodian: checkout?.custodianName ?? persona.name,
                                  gigName: checkout?.projectName ?? (isSwahili ? 'Kazi ya Nje' : 'Field Job'),
                                  issuedAt: checkout?.dispatchedAt ?? DateTime.now(),
                                  expectedReturnDate: checkout?.expectedReturnDate,
                                  issuedBy: 'Magique Store',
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
                            );

                            if (isNarrow) {
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Wrap(
                                    alignment: WrapAlignment.spaceBetween,
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    spacing: 8,
                                    runSpacing: 4,
                                    children: [
                                      AssetTagBadge(tag: item.displayTag),
                                      buildGatePassButton(),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(item.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                                  Text(
                                    'S/N: ${item.serialNumber} • Category: ${item.category}',
                                    style: const TextStyle(color: AppColors.textSecondary, fontSize: 11),
                                  ),
                                ],
                              );
                            }

                            return Row(
                              children: [
                                AssetTagBadge(tag: item.displayTag),
                                const SizedBox(width: AppSpacing.md),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(item.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                                      Text(
                                        'S/N: ${item.serialNumber} • Category: ${item.category}',
                                        style: const TextStyle(color: AppColors.textSecondary, fontSize: 11),
                                      ),
                                    ],
                                  ),
                                ),
                                buildGatePassButton(),
                              ],
                            );
                          },
                        ),
                      ),
                    ],
                ]

                // VIEW 1: My Submitted Requests (Follow-up Tracker)
                else ...[
                  if (myRequests.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(24),
                      margin: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.cardSurface,
                        borderRadius: AppRadius.radiusMd,
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppColors.subtleSurface,
                              shape: BoxShape.circle,
                              border: Border.all(color: AppColors.borderLight),
                            ),
                            child: const Icon(Icons.assignment_outlined, size: 36, color: AppColors.textMuted),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            isSwahili ? 'Bado hujatuma ombi la kifaa' : 'No equipment requests submitted yet',
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: AppColors.textPrimary),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            isSwahili
                                ? 'Unapohitaji kamera, kipaza sauti au chombo chochote kwa kazi yako, tuma ombi hapa ili stoo iandae.'
                                : 'Need cameras, sound gear, or laptops for an upcoming assignment? Submit a request here for storekeeper review.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted),
                          ),
                          const SizedBox(height: 18),
                          ElevatedButton.icon(
                            onPressed: () => MobileRequestBottomSheet.show(context, widget.state),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primaryBlue,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                            ),
                            icon: const Icon(Icons.add_circle_outline_rounded, size: 16),
                            label: Text(
                              isSwahili ? 'Omba Kifaa Sasa' : 'Request Equipment Now',
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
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

                            Widget buildGatePassButton() => OutlinedButton.icon(
                              onPressed: () {
                                final passNum = req.waybillNumber ?? 'WB-${DateTime.now().year}-${req.requestCode}';
                                MinimalGatePassDialog.show(
                                  context: context,
                                  waybillNumber: passNum,
                                  custodian: req.requesterName,
                                  gigName: req.businessPurpose,
                                  issuedAt: req.startDate ?? DateTime.now(),
                                  expectedReturnDate: req.endDate,
                                  issuedBy: 'Magique Central Store',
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
                                isSwahili ? 'Pasi ya Getini' : 'Gate Pass',
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.primaryBlue),
                              ),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                visualDensity: VisualDensity.compact,
                                side: const BorderSide(color: AppColors.primaryBlue),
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
                                    runSpacing: 4,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: AppColors.primaryBlueTint,
                                          borderRadius: AppRadius.radiusXs,
                                        ),
                                        child: Text(
                                          req.requestCode,
                                          style: const TextStyle(
                                            color: AppColors.primaryBlue,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 10.5,
                                          ),
                                        ),
                                      ),
                                      _buildStatusBadge(req.status, isSwahili),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    req.assetName,
                                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.textPrimary),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${req.department} • ${req.dates}',
                                    style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  if (showGatePass) ...[
                                    const SizedBox(height: 8),
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: buildGatePassButton(),
                                    ),
                                  ],
                                ],
                              );
                            }

                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                // Request ID Tag
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: AppColors.primaryBlueTint,
                                    borderRadius: AppRadius.radiusXs,
                                  ),
                                  child: Text(
                                    req.requestCode,
                                    style: const TextStyle(
                                      color: AppColors.primaryBlue,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 10.5,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),

                                // Request Details
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        req.assetName,
                                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.textPrimary),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${req.department} • ${req.dates}',
                                        style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                // Live Status Badge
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
    Color bg;
    Color fg;
    String label;
    IconData icon;

    switch (status.toLowerCase()) {
      case 'approved':
        bg = AppColors.successBg;
        fg = AppColors.successGreen;
        label = isSwahili ? 'Imeidhinishwa (Stoo)' : 'Approved · Ready';
        icon = Icons.check_circle_rounded;
        break;
      case 'rejected':
        bg = AppColors.dangerBg;
        fg = AppColors.dangerRed;
        label = isSwahili ? 'Imekataliwa' : 'Rejected';
        icon = Icons.cancel_rounded;
        break;
      case 'checkedout':
        bg = AppColors.primaryBlueTint;
        fg = AppColors.primaryBlue;
        label = isSwahili ? 'Mkononi' : 'In Custody';
        icon = Icons.person_rounded;
        break;
      case 'pending':
      default:
        bg = AppColors.warningBg;
        fg = AppColors.warningAmber;
        label = isSwahili ? 'Inasubiri Idhini' : 'Pending Approval';
        icon = Icons.hourglass_top_rounded;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadius.radiusXs,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: fg),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        ],
      ),
    );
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
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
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
