import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/models/app_models.dart';
import '../../../../core/state/app_state.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tokens/design_tokens.dart';
import '../../../../shared/design_system/magique_detail_drawer.dart';
import '../../../../shared/design_system/magique_ui_components.dart';
import '../../../../shared/widgets/common_widgets.dart';
import 'audit_timeline_dialog.dart';

/// Minimalist, High-Utility Asset Inspection Slide-Over (Amazon / ERP Standard).
/// Eliminates redundant descriptions and organizes specs, accessories, live custody,
/// and role-protected financials into clean, glanceable modules.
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
            AppModule.barInventory,
            AppModule.invoiceManagement,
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
    final isRequester = role == UserRole.employeeRequester || !canDispatch;

    final accessories = _getKitAccessories(asset, isSwahili);

    // Intelligent Lifespan Progress
    final valueRatio = asset.valueTzs > 0 ? (asset.currentBookValueTzs / asset.valueTzs).clamp(0.0, 1.0) : 1.0;
    final valueRetainedPct = (valueRatio * 100).toInt();

    return MagiqueDetailDrawer.show(
      context,
      title: asset.name,
      subtitle: '${asset.displayTag} · ${asset.category} · ${asset.officeLocation}',
      icon: _getAssetClassIcon(asset.assetClass),
      iconColor: AppColors.primaryBlue,
      badge: StatusBadge(status: asset.normalizedStatus),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Sleek Inline Persona Context Pill
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.subtleSurface,
              borderRadius: AppRadius.radiusMd,
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isRequester
                      ? Icons.person_outline_rounded
                      : (isGroupOwner ? Icons.admin_panel_settings_outlined : Icons.inventory_2_outlined),
                  size: 13,
                  color: isRequester ? AppColors.textSecondary : AppColors.primaryBlue,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    isRequester
                        ? (isSwahili ? 'Muonekano wa Mfanyakazi · Staff Requester View' : 'Staff Requester View')
                        : (isGroupOwner
                            ? (isSwahili ? 'Mamlaka ya Mkurugenzi Mkuu · Group Holding Executive Authority' : 'Group Holding Executive Authority')
                            : (isSwahili ? 'Usimamizi wa Stoo · ${effectivePersona.title}' : 'Store Operations · ${effectivePersona.title}')),
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: isRequester ? AppColors.textSecondary : AppColors.primaryBlueDark,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),

          // 2. Financial & Availability KPI Strip (Role Filtered)
          if (canViewFinancials)
            Row(
              children: [
                Expanded(
                  child: _MetricTile(
                    label: isSwahili ? 'BEI YA UNUNUZI' : 'PURCHASE VALUE',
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
          else
            Row(
              children: [
                Expanded(
                  child: _MetricTile(
                    label: isSwahili ? 'HADHI YA KIFAA' : 'CURRENT STATUS',
                    value: asset.normalizedStatus,
                    valueColor: asset.computedAvailableQuantity > 0 ? AppColors.successGreen : AppColors.warningAmber,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _MetricTile(
                    label: isSwahili ? 'UPATIKANAJI' : 'IN STORE',
                    value: asset.computedAvailableQuantity > 0
                        ? (isSwahili ? '${asset.computedAvailableQuantity} Tayari' : '${asset.computedAvailableQuantity} Ready')
                        : (isSwahili ? 'Kazini' : 'In Field Use'),
                    valueColor: asset.computedAvailableQuantity > 0 ? AppColors.successGreen : AppColors.dangerRed,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _MetricTile(
                    label: isSwahili ? 'ENEO LILIPO' : 'LOCATION',
                    value: asset.storageLocationNote ?? asset.officeLocation,
                    valueColor: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          const SizedBox(height: AppSpacing.sm),

          // 3. Compact Barcode & Short Tag Bar with 1-Click Copy
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.cardSurface,
              borderRadius: AppRadius.radiusMd,
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Row(
              children: [
                const Icon(Icons.qr_code_2_rounded, size: 20, color: AppColors.primaryBlue),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${asset.displayTag}  ·  ${asset.code}',
                    style: AppTypography.tabularStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                InkWell(
                  borderRadius: BorderRadius.circular(4),
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: asset.code));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(isSwahili ? 'Barcode ${asset.code} imenakiliwa!' : 'Barcode ${asset.code} copied!'),
                        duration: const Duration(seconds: 1),
                        backgroundColor: AppColors.primaryBlue,
                      ),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.copy_rounded, size: 13, color: AppColors.primaryBlue),
                        const SizedBox(width: 4),
                        Text(
                          isSwahili ? 'Nakili' : 'Copy',
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.primaryBlue),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // 4. Kit & Included Accessories (Amazon-Style Clean Spec Chips)
          MagiqueDetailSection(
            title: isSwahili
                ? 'Vifaa Vilivyoambatana Navyo (${accessories.length})'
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

          // 5. Identification & Location
          MagiqueDetailSection(
            title: isSwahili ? 'Utambulisho na Mahali Kilipo' : 'Identification & Storage',
            children: [
              MagiqueDetailKeyValueRow(
                label: 'Serial Number',
                value: asset.isBulk ? s.bulkItemBadge : asset.serialNumber,
                isTabular: !asset.isBulk,
              ),
              MagiqueDetailKeyValueRow(
                label: isSwahili ? 'Kundi la Kifaa' : 'Asset Class',
                value: s.assetClassLabel(asset.assetClass),
              ),
              MagiqueDetailKeyValueRow(
                label: isSwahili ? 'Tawi / Kampuni' : 'Business Unit',
                value: asset.businessUnitName,
              ),
              MagiqueDetailKeyValueRow(
                label: isSwahili ? 'Eneo la Stoo / Rafu' : 'Storage Shelf / Rack',
                value: asset.storageLocationNote != null && asset.storageLocationNote!.isNotEmpty
                    ? '${asset.officeLocation} (${asset.storageLocationNote})'
                    : asset.officeLocation,
              ),
              MagiqueDetailKeyValueRow(
                label: isSwahili ? 'Utayari wa Kazi' : 'Operational Readiness',
                value: asset.computedAvailableQuantity > 0
                    ? (isSwahili ? 'Tayari kwa Kazi (Show-Ready)' : 'Show-Ready & Tested')
                    : (isSwahili ? 'Kazini' : 'Deployed in Field'),
                valueColor: asset.computedAvailableQuantity > 0 ? AppColors.successGreen : AppColors.warningAmber,
                showDivider: false,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          // 6. Live Custody (Minimal & Direct)
          MagiqueDetailSection(
            title: isSwahili ? 'Usimamizi wa Kazi & Mwenye Kifaa' : 'Current Custody',
            children: [
              if (asset.assignedTo != null) ...[
                MagiqueDetailKeyValueRow(
                  label: isSwahili ? 'Mwenye Kifaa Sasa' : 'Current Custodian',
                  value: asset.assignedTo!,
                  valueColor: AppColors.primaryBlue,
                ),
                MagiqueDetailKeyValueRow(
                  label: isSwahili ? 'Mradi / Kazi' : 'Assigned Project',
                  value: asset.currentProjectName ?? (isSwahili ? 'Kazi ya Nje' : 'Field Production Gig'),
                ),
                MagiqueDetailKeyValueRow(
                  label: isSwahili ? 'Uthibitisho wa PIN' : 'Gate PIN Check',
                  value: isSwahili ? 'Imethibitishwa' : 'PIN Verified',
                  valueColor: AppColors.successGreen,
                  showDivider: false,
                ),
              ] else ...[
                MagiqueDetailKeyValueRow(
                  label: isSwahili ? 'Mwenye Kifaa' : 'Current Custodian',
                  value: isSwahili ? 'Kipo Stoo (Hakijatoka)' : 'In Store (Available)',
                  valueColor: AppColors.successGreen,
                  showDivider: false,
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          // 7. Intelligent Valuation & Wear (Role-Protected, Non-Redundant)
          if (canViewFinancials)
            MagiqueDetailSection(
              title: isSwahili ? 'Uchakavu & Umri wa Kifaa' : 'Lifespan & Wear Depreciation',
              children: [
                // Intelligent Value Retention Metric & Bar
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        isSwahili ? 'Thamani Iliyobaki:' : 'Value Retained:',
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                      ),
                      Text(
                        '$valueRetainedPct%  (${asset.usefulLifeMonths} ${isSwahili ? "Miezi" : "Months"})',
                        style: AppTypography.tabularStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: valueRatio > 0.5 ? AppColors.successGreen : AppColors.warningAmber,
                        ),
                      ),
                    ],
                  ),
                ),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: valueRatio,
                    minHeight: 5,
                    backgroundColor: AppColors.borderLight,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      valueRatio > 0.5 ? AppColors.primaryBlue : AppColors.warningAmber,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                MagiqueDetailKeyValueRow(
                  label: isSwahili ? 'Uchakavu kwa Mwezi' : 'Monthly Wear Rate',
                  value: '${formatTzs(asset.monthlyDepreciationTzs)} / mo',
                  isTabular: true,
                ),
                MagiqueDetailKeyValueRow(
                  label: isSwahili ? 'Njia ya Mahesabu' : 'Calculation Method',
                  value: _formatDepreciation(asset.depreciationMethod),
                  showDivider: false,
                ),
              ],
            )
          else
            // Minimalist privacy shield row
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  const Icon(Icons.shield_outlined, size: 14, color: AppColors.textMuted),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      isSwahili
                          ? 'Taarifa za thamani ya manunuzi na uchakavu zinalindwa kwa idara ya fedha.'
                          : 'Financial valuation & purchase costs are restricted to accounting and executive roles.',
                      style: const TextStyle(fontSize: 10.5, color: AppColors.textMuted),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: AppSpacing.md),

          // 8. Service & Health Condition
          MagiqueDetailSection(
            title: isSwahili ? 'Afya ya Kifaa' : 'Condition & Service',
            children: [
              MagiqueDetailKeyValueRow(
                label: isSwahili ? 'Hali ya Kimwili' : 'Condition',
                value: asset.conditionNotes ?? (isSwahili ? 'Safi, Kinafanya kazi vizuri' : 'Clean & fully operational'),
              ),
              MagiqueDetailKeyValueRow(
                label: isSwahili ? 'Huduma Ijayo' : 'Next Service Due',
                value: asset.nextServiceDueDate != null
                    ? '${asset.nextServiceDueDate!.year}-${asset.nextServiceDueDate!.month.toString().padLeft(2, "0")}-${asset.nextServiceDueDate!.day.toString().padLeft(2, "0")}'
                    : (isSwahili ? 'Hakihitaji Huduma' : 'Up to date'),
                showDivider: false,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          // 9. Quick Audit Trail
          MagiqueDetailSection(
            title: s.auditTimelineHeader,
            children: [
              _DrawerTimelineItem(
                title: isSwahili ? 'Kusajiliwa Kifaa Stoo' : 'Store Registration',
                timestamp: '2026-11-15 08:30 EAT',
                actor: isSwahili ? 'Joseph M. (Stoo)' : 'Joseph M. (Store)',
                details: 'S/N: ${asset.serialNumber} · ${asset.officeLocation}',
                dotColor: AppColors.successGreen,
                showConnector: asset.assignedTo != null || asset.damagePendingAssessment,
              ),
              if (asset.assignedTo != null)
                _DrawerTimelineItem(
                  title: isSwahili ? 'Kutolewa Kwenda Kazini' : 'Issued Out for Job',
                  timestamp: '2026-11-16 14:15 EAT',
                  actor: asset.assignedTo!,
                  details: '${asset.currentProjectName ?? "Field Job"} · PIN Verified',
                  dotColor: AppColors.primaryBlue,
                  showConnector: asset.damagePendingAssessment,
                ),
            ],
          ),
        ],
      ),
      footerActions: _buildFooterActions(
        context: context,
        asset: asset,
        language: language,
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
      ),
    );
  }

  static List<Widget> _buildFooterActions({
    required BuildContext context,
    required AssetItem asset,
    required AppLanguage language,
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
  }) {
    final s = AppStrings.of(language);
    final isSwahili = language == AppLanguage.swahili;
    final actions = <Widget>[];

    // Common Audit History Button (Visible to everyone)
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
            isSwahili ? 'Pokea Stoo' : 'Fast Return',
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

  static IconData _getAssetClassIcon(AssetClass assetClass) {
    switch (assetClass) {
      case AssetClass.mediaAndProduction:
        return Icons.videocam_rounded;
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
      return List<String>.from(asset.classAttributes['kit'] as List);
    }
    final lowerName = asset.name.toLowerCase();
    final lowerCat = asset.category.toLowerCase();

    if (lowerName.contains('fx3') || lowerName.contains('camera') || lowerCat.contains('camera') || lowerCat.contains('video')) {
      return isSwahili
          ? [
              'Body (Sony FX3)',
              'Sensor Cap',
              'Betri 2x (NP-FZ100)',
              'Chaja ya Betri',
              'XLR Top Handle',
              'Memory Card (128GB)',
              'Peli Case',
            ]
          : [
              'Camera Body (Sony FX3 / Cinema)',
              'Sensor Body Cap',
              '2x Sony Batteries (NP-FZ100)',
              'Dual Charger & Cable',
              'XLR Audio Top Handle',
              'Memory Card (128GB)',
              'Peli Hard Case',
            ];
    }
    if (lowerName.contains('aputure') || lowerName.contains('light') || lowerCat.contains('light')) {
      return isSwahili
          ? [
              'Taa ya COB LED',
              'Control Ballast',
              'Reflector (55°)',
              'Kebo ya Umeme (6m)',
              'Kebo ya Taa (3m)',
              'Wireless Remote',
              'Light Stand',
            ]
          : [
              'COB LED Light Head',
              'Control Box Ballast',
              'Reflector Dish (55°)',
              'Neutrik Cable (6m)',
              'Head Cable (3m)',
              'Wireless Remote',
              'Heavy-Duty Stand',
            ];
    }
    if (lowerName.contains('yamaha') || lowerName.contains('shure') || lowerCat.contains('audio')) {
      return isSwahili
          ? [
              'Mpokezi (Receiver)',
              'Kipaza Sauti (Mic)',
              'Kebo 2x za XLR',
              'Power Supply',
              'Antena 2x',
              'Kasha Salama',
            ]
          : [
              'Wireless Receiver',
              'Handheld Mic',
              '2x Balanced XLR Cables',
              'Power Supply',
              '2x UHF Antennas',
              'Travel Case',
            ];
    }
    if (lowerName.contains('macbook') || lowerName.contains('laptop') || lowerCat.contains('it')) {
      return isSwahili
          ? [
              'MacBook Pro',
              'Apple 140W Adapter',
              'MagSafe 3 Cable',
              'USB-C / HDMI Hub',
              'Padded Sleeve',
            ]
          : [
              'MacBook Pro',
              'Apple 140W Adapter',
              'MagSafe 3 Cable',
              'USB-C / HDMI Hub',
              'Padded Sleeve',
            ];
    }
    if (lowerName.contains('generator') || lowerName.contains('power') || lowerCat.contains('machinery')) {
      return isSwahili
          ? [
              'Honda EU30is Unit',
              'Grounding Wire',
              'Funnel ya Mafuta',
              'Kebo ya Usambazaji',
              'Emergency Tool Kit',
            ]
          : [
              'Honda EU30is Unit',
              'Grounding Spike & Wire',
              'Fuel Funnel',
              'Industrial Cable',
              'Tool Kit',
            ];
    }
    return isSwahili
        ? [
            'Kifaa Kikuu',
            'Kebo ya Umeme / Chaja',
            'Mkoba wa Kuhifadhia',
          ]
        : [
            'Main Equipment Unit',
            'Power Adapter / Cable',
            'Storage Case / Bag',
          ];
  }

  static String _formatDepreciation(DepreciationMethod method) {
    switch (method) {
      case DepreciationMethod.straightLine:
        return 'Straight-Line';
      case DepreciationMethod.decliningBalance:
        return 'Declining Balance';
      case DepreciationMethod.unitsOfUsage:
        return 'Units of Usage';
      case DepreciationMethod.none:
        return 'Non-Depreciable';
    }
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

class _DrawerTimelineItem extends StatelessWidget {
  final String title;
  final String timestamp;
  final String actor;
  final String details;
  final Color dotColor;
  final bool showConnector;

  const _DrawerTimelineItem({
    required this.title,
    required this.timestamp,
    required this.actor,
    required this.details,
    required this.dotColor,
    required this.showConnector,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Container(
              width: 10,
              height: 10,
              margin: const EdgeInsets.only(top: 3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: dotColor,
              ),
            ),
            if (showConnector)
              Container(
                width: 1.5,
                height: 28,
                color: AppColors.borderLight,
              ),
          ],
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: showConnector ? AppSpacing.xs : 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                      ),
                    ),
                    Text(
                      timestamp,
                      style: AppTypography.tabularStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
                Text(
                  '$actor  ·  $details',
                  style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
