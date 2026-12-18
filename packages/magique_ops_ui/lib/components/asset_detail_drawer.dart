import 'package:flutter/material.dart';
import 'package:magique_core/core/localization/app_strings.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';
import 'audit_timeline_dialog.dart';

/// Ultra-Minimalist, Essential-Only Equipment Inspector.
/// Displays ONLY what is strictly necessary:
/// 1. Identity & Physical Location (Tag, Serial, Shelf, Custodian)
/// 2. Included Kit Components (What is in the box/bag)
/// 3. Essential Financials (Strictly for Boss/Accounting; hidden for Staff)
/// 4. Direct Action Buttons
class AssetDetailDrawer {
  static Future<void> show(
    BuildContext context, {
    required AssetItem asset,
    required AppLanguage language,
    AppState? state,
    RolePersona? persona,
    required VoidCallback onPrintLabel,
    VoidCallback? onQuickDispatch,
    VoidCallback? onRequest,
    VoidCallback? onQuickReceive,
    VoidCallback? onSendToRepair,
    VoidCallback? onEdit,
  }) {
    final s = AppStrings.of(language);
    final isSwahili = language == AppLanguage.swahili;

    // Resolve Persona & Role-Based Privileges
    final effectivePersona = persona ??
        state?.currentPersona ??
        const RolePersona(
          role: UserRole.managingDirector,
          title: 'Managing Director / Owner',
          name: 'Joseph Mutayoba',
          initials: 'JM',
          email: 'joseph@magiquegroup.com',
          department: 'Executive Governance',
          scope: UserScope.global,
          businessUnitName: 'Magique Group Holding',
          officeLocation: 'Group HQ, Masaki',
          authorizedModules: [
            AppModule.systemHub,
            AppModule.executiveDashboard,
            AppModule.assetManagement,
            AppModule.usersAccess,
            AppModule.settings,
          ],
        );
    final role = effectivePersona.role;
    final isGroupOwner = effectivePersona.isGroupOwner;

    // Granular Capability Checks
    final canViewFinancials = isGroupOwner || effectivePersona.hasCapability(UserCapability.viewAssetFinancials);
    final canDispatch = effectivePersona.hasCapability(UserCapability.dispatchAssets);
    final canCheckIn = effectivePersona.hasCapability(UserCapability.checkInAssets);
    final canPrintLabels = effectivePersona.hasCapability(UserCapability.printLabels);
    final canSendToRepair = effectivePersona.hasCapability(UserCapability.sendToRepair);
    final canEdit = state != null &&
        (effectivePersona.hasCapability(UserCapability.createAssets) ||
            isGroupOwner ||
            role == UserRole.assetStoreKeeper ||
            role == UserRole.mainStoreManager ||
            role == UserRole.systemAdministrator);
    final isRequester = role == UserRole.employeeRequester || !canDispatch;

    final accessories = _getKitAccessories(asset, isSwahili);

    final localizedStatus = _localizedStatus(asset.normalizedStatus, s);

    return MagiqueDetailDrawer.show(
      context,
      title: asset.name,
      subtitle: '${asset.displayTag} · ${asset.category}',
      icon: _getAssetClassIcon(asset.assetClass),
      iconColor: AppColors.primaryBlue,
      badge: MagiqueStatusBadge.trafficLight(
        status: localizedStatus,
        tone: MagiqueStatusBadge.toneForStatus(asset.normalizedStatus),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Role Authority Context Tag & Quick Edit Button
          Row(
            children: [
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.subtleSurface,
                    borderRadius: AppRadius.radiusSm,
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isRequester
                            ? Icons.person_outline_rounded
                            : (isGroupOwner ? Icons.admin_panel_settings_outlined : Icons.inventory_2_outlined),
                        size: 12,
                        color: isRequester ? AppColors.textSecondary : AppColors.primaryBlue,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          isRequester
                              ? (isSwahili ? 'Mfanyakazi' : 'Staff Requester View')
                              : (isGroupOwner
                                  ? (isSwahili ? 'Mkurugenzi' : 'Group Holding Executive Authority')
                                  : effectivePersona.title),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: isRequester ? AppColors.textSecondary : AppColors.primaryBlueDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (canEdit && onEdit != null)
                TextButton.icon(
                  onPressed: () {
                    Navigator.of(context).pop();
                    onEdit();
                  },
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    foregroundColor: AppColors.primaryBlue,
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  ),
                  icon: const Icon(Icons.edit_outlined, size: 14),
                  label: Text(
                    isSwahili ? 'Hariri Kifaa' : 'Edit Asset',
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),

          // 2. Essential Financial & Stock Cards (Role Filtered)
          if (canViewFinancials)
            Row(
              children: [
                Expanded(
                  child: _MetricTile(
                    label: isSwahili ? 'BEI YA KUNUNULIA' : 'PURCHASE VALUE',
                    value: formatTzs(asset.valueTzs),
                    valueColor: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _MetricTile(
                    label: isSwahili ? 'THAMANI SASA' : 'BOOK VALUE',
                    value: formatTzs(asset.currentBookValueTzs),
                    valueColor: AppColors.primaryBlue,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _MetricTile(
                    label: isSwahili ? 'STOO' : 'AVAILABLE',
                    value: '${asset.computedAvailableQuantity} / ${asset.totalQuantity}',
                    valueColor: asset.computedAvailableQuantity > 0 ? AppColors.successGreen : AppColors.dangerRed,
                  ),
                ),
              ],
            )
          else ...[
            Row(
              children: [
                Expanded(
                  child: _MetricTile(
                    label: isSwahili ? 'HADHI YA KIFAA' : 'CURRENT STATUS',
                    value: localizedStatus,
                    valueColor: asset.computedAvailableQuantity > 0 ? AppColors.successGreen : AppColors.warningAmber,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _MetricTile(
                    label: isSwahili ? 'UPATIKANAJI' : 'IN STORE',
                    value: asset.computedAvailableQuantity > 0
                        ? (isSwahili ? '${asset.computedAvailableQuantity} Tayari' : '${asset.computedAvailableQuantity} Available')
                        : (isSwahili ? 'Kazini' : 'In Field Use'),
                    valueColor: asset.computedAvailableQuantity > 0 ? AppColors.successGreen : AppColors.dangerRed,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              isSwahili
                  ? 'Taarifa za thamani ya manunuzi zinalindwa kwa idara ya fedha.'
                  : 'Financial valuation & purchase costs are restricted to accounting and executive roles.',
              style: const TextStyle(fontSize: 10, color: AppColors.textMuted),
            ),
          ],
          const SizedBox(height: AppSpacing.md),

          // 3. Essential Identification & Location
          MagiqueDetailSection(
            title: isSwahili ? 'Taarifa za Kifaa & Mahali Kilipo' : 'Equipment Details & Location',
            children: [
              // Barcode & Tag with 1-click copy
              MagiqueDetailKeyValueRow(
                label: isSwahili ? 'Msimbo na Stika' : 'Barcode & Tag',
                value: '${asset.displayTag} · ${asset.code}',
                isTabular: true,
                valueColor: AppColors.primaryBlue,
              ),
              MagiqueDetailKeyValueRow(
                label: isSwahili ? 'Namba ya Serial' : 'Serial Number',
                value: asset.isBulk ? s.bulkItemBadge : asset.serialNumber,
                isTabular: !asset.isBulk,
              ),
              MagiqueDetailKeyValueRow(
                label: isSwahili ? 'Mahali Kilipo' : 'Location / Area',
                value: asset.storageLocationNote != null && asset.storageLocationNote!.isNotEmpty
                    ? '${asset.officeLocation} (${asset.storageLocationNote})'
                    : asset.officeLocation,
              ),
              MagiqueDetailKeyValueRow(
                label: isSwahili ? 'Mwenye Kifaa Sasa' : 'Current Custodian',
                value: asset.assignedTo != null
                    ? '${asset.assignedTo}${asset.currentProjectName != null ? " · ${asset.currentProjectName}" : ""}'
                    : (isSwahili ? 'Kipo Stoo (Tayari kwa kazi)' : 'In Store (Available)'),
                valueColor: asset.assignedTo != null ? AppColors.primaryBlue : AppColors.successGreen,
                showDivider: false,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          // 4. Kit Components (Amazon-Style Clean Spec Chips - Auto-Hides when item has no kit)
          if (accessories.isNotEmpty)
            MagiqueDetailSection(
              title: isSwahili
                  ? 'Vifaa Vilivyomo Kwenye Mkoba (${accessories.length})'
                  : 'Kit & Included Accessories (${accessories.length})',
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: accessories.map((item) {
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.cardSurface,
                        borderRadius: AppRadius.radiusSm,
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.check_circle_rounded, size: 12, color: AppColors.successGreen),
                          const SizedBox(width: 5),
                          Text(
                            item,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          const SizedBox(height: AppSpacing.md),

          // 5. Amazon/Odoo Custody & Condition Timeline
          _AssetCustodyTimelineCard(
            asset: asset,
            isSwahili: isSwahili,
            localizedStatus: localizedStatus,
          ),
        ],
      ),
      footerActions: _buildFooterActions(
        context: context,
        asset: asset,
        language: language,
        state: state,
        canEdit: canEdit,
        isRequester: isRequester,
        canDispatch: canDispatch,
        canCheckIn: canCheckIn,
        canPrintLabels: canPrintLabels,
        canSendToRepair: canSendToRepair,
        onPrintLabel: onPrintLabel,
        onQuickDispatch: onQuickDispatch,
        onRequest: onRequest,
        onQuickReceive: onQuickReceive,
        onSendToRepair: onSendToRepair,
        onEdit: onEdit,
      ),
    );
  }

  static List<Widget> _buildFooterActions({
    required BuildContext context,
    required AssetItem asset,
    required AppLanguage language,
    AppState? state,
    required bool canEdit,
    required bool isRequester,
    required bool canDispatch,
    required bool canCheckIn,
    required bool canPrintLabels,
    required bool canSendToRepair,
    required VoidCallback onPrintLabel,
    VoidCallback? onQuickDispatch,
    VoidCallback? onRequest,
    VoidCallback? onQuickReceive,
    VoidCallback? onSendToRepair,
    VoidCallback? onEdit,
  }) {
    final s = AppStrings.of(language);
    final isSwahili = language == AppLanguage.swahili;
    final actions = <Widget>[];

    // Common Audit History Button (Opens full history dialog if needed)
    actions.add(
      OutlinedButton.icon(
        onPressed: () {
          Navigator.of(context).pop();
          AuditTimelineDialog.show(context, asset, language: language);
        },
        icon: const Icon(Icons.history_rounded, size: 15),
        label: Text(s.tooltipAudit, style: const TextStyle(fontSize: 12)),
      ),
    );

    // If Requester (Staff/Crew): Only show Request Button
    if (isRequester) {
      if (asset.isAvailableInStore && onRequest != null) {
        actions.add(
          ElevatedButton.icon(
            onPressed: () {
              Navigator.of(context).pop();
              onRequest();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryBlue,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.touch_app_rounded, size: 14),
            label: Text(
              isSwahili ? 'Omba Kifaa Hiki' : 'Request Equipment',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        );
      }
      return actions;
    }

    // Privileged Roles (Storekeeper, Manager, Admin)
    if (canEdit && onEdit != null) {
      actions.add(
        OutlinedButton.icon(
          onPressed: () {
            Navigator.of(context).pop();
            onEdit();
          },
          style: OutlinedButton.styleFrom(
            side: const BorderSide(color: AppColors.borderMedium),
            foregroundColor: AppColors.textPrimary,
          ),
          icon: const Icon(Icons.edit_outlined, size: 14, color: AppColors.primaryBlue),
          label: Text(isSwahili ? 'Hariri' : 'Edit', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        ),
      );
    }

    if (canEdit && state != null && asset.status != 'Retired') {
        actions.add(
          OutlinedButton.icon(
            onPressed: () => _confirmRetireAsset(context, state, asset, isSwahili),
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: AppColors.dangerRed.withValues(alpha: 0.5)),
              foregroundColor: AppColors.dangerRed,
            ),
            icon: const Icon(Icons.archive_outlined, size: 14),
            label: Text(isSwahili ? 'Staafisha' : 'Retire', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          ),
        );
      }

    if (canPrintLabels) {
      actions.add(
        OutlinedButton.icon(
          onPressed: () {
            Navigator.of(context).pop();
            onPrintLabel();
          },
          icon: const Icon(Icons.print_outlined, size: 15),
          label: Text(s.tooltipPrint, style: const TextStyle(fontSize: 12)),
        ),
      );
    }

    // Quick Return Action: If item is deployed and storekeeper is inspecting
    if (canCheckIn && !asset.isAvailableInStore && asset.assignedTo != null && onQuickReceive != null) {
      actions.add(
        ElevatedButton.icon(
          onPressed: () {
            Navigator.of(context).pop();
            onQuickReceive();
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.successGreen,
            foregroundColor: Colors.white,
          ),
          icon: const Icon(Icons.input_rounded, size: 14),
          label: Text(
            s.quickReturnLabel,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
        ),
      );
    }

    // Quick Dispatch Action: If available in store
    if (canDispatch && asset.isAvailableInStore && onQuickDispatch != null) {
      actions.add(
        ElevatedButton.icon(
          onPressed: () {
            Navigator.of(context).pop();
            onQuickDispatch();
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primaryBlue,
            foregroundColor: Colors.white,
          ),
          icon: const Icon(Icons.send_rounded, size: 14),
          label: Text(s.tooltipQuickDispatch, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
        ),
      );
    } else if (onRequest != null && asset.isAvailableInStore) {
      actions.add(
        ElevatedButton.icon(
          onPressed: () {
            Navigator.of(context).pop();
            onRequest();
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primaryBlue,
            foregroundColor: Colors.white,
          ),
          icon: const Icon(Icons.touch_app_rounded, size: 14),
          label: Text(
            isSwahili ? 'Omba Kifaa Hiki' : 'Request Equipment',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
        ),
      );
    }

    return actions;
  }

  static String _localizedStatus(String normalized, AppStrings s) {
    final lower = normalized.trim().toLowerCase();
    if (lower == 'in store' || lower == 'available') return s.statusInStore;
    if (lower == 'at event' || lower == 'on location (gig)' || lower == 'in use') return s.statusAtEvent;
    if (lower == 'with staff' || lower == 'personal custody') return s.statusWithStaff;
    if (lower == 'in repair' ||
        lower == 'workshop repair' ||
        lower == 'maintenance' ||
        lower == 'damaged') {
      return s.statusInRepair;
    }
    if (lower == 'reserved' || lower == 'booked') {
      return s.isSwahili ? 'Imehifadhiwa' : 'Reserved';
    }
    if (lower == 'retired') {
      return s.isSwahili ? 'Imestaafu' : 'Retired';
    }
    return normalized;
  }

  static IconData _getAssetClassIcon(AssetClass assetClass) {
    switch (assetClass) {
      case AssetClass.mediaAndProduction:
        return Icons.movie_creation_outlined;
      case AssetClass.hospitalityAndMachinery:
        return Icons.bolt_rounded;
      case AssetClass.itAndOffice:
        return Icons.laptop_mac_rounded;
      case AssetClass.vehiclesAndFleet:
        return Icons.local_shipping_rounded;
      case AssetClass.bulkAndConsumables:
        return Icons.inventory_2_rounded;
      case AssetClass.all:
        return Icons.category_rounded;
    }
  }

  static List<String> _getKitAccessories(AssetItem asset, bool isSwahili) {
    if (asset.classAttributes.containsKey('kit') && asset.classAttributes['kit'] is List) {
      final raw = asset.classAttributes['kit'] as List;
      return raw.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList();
    }
    // Genuine items registered without kit accessories have no phantom items.
    return const <String>[];
  }

  static void _confirmRetireAsset(BuildContext context, AppState state, AssetItem asset, bool isSwahili) {
    final reasonCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isSwahili ? 'Staafisha ${asset.displayTag}' : 'Retire ${asset.displayTag}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        content: SizedBox(
          width: 380,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              EnterpriseField(
                label: isSwahili ? 'Sababu ya Kustaafisha' : 'Decommission Reason',
                child: TextField(
                  controller: reasonCtrl,
                  decoration: enterpriseInputDecoration(
                    hintText: isSwahili ? 'Mf. Uharibifu, kizamani, kuuzwa' : 'e.g. Beyond repair, obsolete',
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(isSwahili ? 'Ghairi' : 'Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              Navigator.of(context).pop();
              state.retireAsset(asset.id, reason: reasonCtrl.text.trim().isEmpty ? null : reasonCtrl.text.trim());
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(isSwahili ? 'Kifaa kimestaafishwa kikamilifu' : 'Asset successfully retired')),
              );
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.dangerRed, foregroundColor: Colors.white),
            child: Text(isSwahili ? 'Staafisha' : 'Retire'),
          ),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  final String label;
  final String value;
  final Color valueColor;

  const _MetricTile({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.subtleSurface,
        borderRadius: AppRadius.radiusMd,
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w800,
              color: AppColors.textMuted,
              letterSpacing: 0.5,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: AppTypography.tabularStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: valueColor,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _AssetCustodyTimelineCard extends StatelessWidget {
  final AssetItem asset;
  final bool isSwahili;
  final String localizedStatus;

  const _AssetCustodyTimelineCard({
    required this.asset,
    required this.isSwahili,
    required this.localizedStatus,
  });

  @override
  Widget build(BuildContext context) {
    final isAssigned = asset.assignedTo != null && asset.assignedTo!.trim().isNotEmpty;
    final hasRepairAlert = asset.isUnderRepair || asset.damagePendingAssessment;

    final steps = [
      (
        title: isSwahili ? 'Imesajiliwa' : 'Registered',
        detail: '${asset.businessUnitName} · ${asset.displayTag}',
        color: TrafficLightTone.green.foreground,
        done: true,
      ),
      (
        title: isAssigned
            ? (isSwahili ? 'Kwa Mfanyakazi' : 'With Staff')
            : (isSwahili ? 'Kipo Stoo' : 'In Store'),
        detail: isAssigned
            ? '${asset.assignedTo}${asset.currentProjectName != null ? " · ${asset.currentProjectName}" : ""}'
            : asset.officeLocation,
        color: isAssigned ? TrafficLightTone.amber.foreground : TrafficLightTone.green.foreground,
        done: true,
      ),
      (
        title: hasRepairAlert
            ? (isSwahili ? 'Matengenezo' : 'In Repair')
            : (isSwahili ? 'Hali Sawa' : 'Good'),
        detail: hasRepairAlert
            ? (asset.conditionNotes?.isNotEmpty == true ? asset.conditionNotes! : (isSwahili ? 'Inahitaji fundi' : 'Needs repair'))
            : (asset.conditionNotes?.isNotEmpty == true ? asset.conditionNotes! : localizedStatus),
        color: hasRepairAlert ? TrafficLightTone.red.foreground : TrafficLightTone.green.foreground,
        done: !hasRepairAlert,
      ),
    ];

    return MagiqueDetailSection(
      title: isSwahili ? 'Historia' : 'Timeline',
      children: [
        for (int i = 0; i < steps.length; i++)
          Padding(
            padding: EdgeInsets.only(bottom: i == steps.length - 1 ? 0 : 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Column(
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      margin: const EdgeInsets.only(top: 3),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: steps[i].color,
                      ),
                    ),
                    if (i < steps.length - 1)
                      Container(
                        width: 1.5,
                        height: 22,
                        color: AppColors.borderLight,
                      ),
                  ],
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        steps[i].title,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        steps[i].detail,
                        style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
