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
          // 1. Role Context Banner
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.subtleSurface,
              borderRadius: AppRadius.radiusMd,
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Row(
              children: [
                Icon(
                  isRequester
                      ? Icons.person_outline_rounded
                      : (isGroupOwner ? Icons.admin_panel_settings_outlined : Icons.inventory_2_outlined),
                  size: 14,
                  color: isRequester ? AppColors.textSecondary : AppColors.primaryBlue,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    isRequester
                        ? (isSwahili
                            ? 'Muonekano wa Mfanyakazi · Unaweza kuomba kifaa hiki kwa ajili ya kazi yako.'
                            : 'Staff Requester View · You can request this item for upcoming field assignments.')
                        : (isGroupOwner
                            ? (isSwahili ? 'Mamlaka ya Mkurugenzi Mkuu' : 'Group Holding Executive Authority')
                            : (isSwahili
                                ? 'Usimamizi wa Stoo (${effectivePersona.title})'
                                : 'Store Operations (${effectivePersona.title})')),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: isRequester ? AppColors.textSecondary : AppColors.primaryBlueDark,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),

          // 2. Financial & Stock Quick Strip (Role Protected!)
          if (canViewFinancials)
            Row(
              children: [
                Expanded(
                  child: _MetricTile(
                    label: isSwahili ? 'THAMANI (TZS)' : 'PURCHASE VALUE',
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
            // Unprivileged Staff / Requester View (Hides purchase costs & financials for privacy)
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
                        : (isSwahili ? 'Kimetoka Kazini' : 'In Field Use'),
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
          const SizedBox(height: AppSpacing.md),

          // 3. Quick Barcode & Tag Bar with 1-Click Copy
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.cardSurface,
              borderRadius: AppRadius.radiusMd,
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Row(
              children: [
                const Icon(Icons.qr_code_2_rounded, size: 24, color: AppColors.primaryBlue),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isSwahili ? 'BARCODE & STIKA' : 'BARCODE & ASSET TAG',
                        style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: AppColors.textMuted),
                      ),
                      Text(
                        '${asset.displayTag} · ${asset.code}',
                        style: AppTypography.tabularStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.copy_rounded, size: 16, color: AppColors.primaryBlue),
                  tooltip: isSwahili ? 'Nakili Barcode' : 'Copy Barcode',
                  visualDensity: VisualDensity.compact,
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: asset.code));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(isSwahili ? 'Barcode ${asset.code} imenakiliwa!' : 'Barcode ${asset.code} copied!'),
                        duration: const Duration(seconds: 2),
                        backgroundColor: AppColors.primaryBlue,
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          // 4. Kit & Included Accessories Checklist
          MagiqueDetailSection(
            title: isSwahili
                ? 'Vifaa Vilivyoambatana Navyo (${accessories.length} Kamili)'
                : 'Kit & Included Accessories (${accessories.length} Items)',
            children: [
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.subtleSurface,
                  borderRadius: AppRadius.radiusMd,
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Column(
                  children: accessories.asMap().entries.map((entry) {
                    final isLast = entry.key == accessories.length - 1;
                    return Padding(
                      padding: EdgeInsets.only(bottom: isLast ? 0 : 6),
                      child: Row(
                        children: [
                          const Icon(Icons.check_circle_rounded, size: 14, color: AppColors.successGreen),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              entry.value,
                              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: AppColors.textPrimary),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),

          // 5. Identification & Custody
          MagiqueDetailSection(
            title: isSwahili ? 'Utambulisho na Mahali Kilipo' : 'Identification & Physical Location',
            children: [
              MagiqueDetailKeyValueRow(
                label: s.auditBarcodeLabel,
                value: asset.code,
                isTabular: true,
              ),
              MagiqueDetailKeyValueRow(
                label: isSwahili ? 'Namba ya Stika' : 'Short Tag',
                value: asset.displayTag,
                isTabular: true,
                valueColor: AppColors.primaryBlue,
              ),
              MagiqueDetailKeyValueRow(
                label: isSwahili ? 'Serial Number' : 'Serial Number',
                value: asset.isBulk ? s.bulkItemBadge : asset.serialNumber,
                isTabular: !asset.isBulk,
              ),
              MagiqueDetailKeyValueRow(
                label: isSwahili ? 'Kundi la Kifaa' : 'Asset Class',
                value: s.assetClassLabel(asset.assetClass),
              ),
              MagiqueDetailKeyValueRow(
                label: isSwahili ? 'Kampuni / Tawi' : 'Business Unit',
                value: asset.businessUnitName,
              ),
              MagiqueDetailKeyValueRow(
                label: isSwahili ? 'Ofisi & Rafu ya Stoo' : 'Office & Shelf Location',
                value: asset.storageLocationNote != null && asset.storageLocationNote!.isNotEmpty
                    ? '${asset.officeLocation} (${asset.storageLocationNote})'
                    : asset.officeLocation,
              ),
              MagiqueDetailKeyValueRow(
                label: isSwahili ? 'Utayari wa Kazi' : 'Operational Readiness',
                value: asset.computedAvailableQuantity > 0
                    ? (isSwahili ? 'Tayari kwa Kazi (Show-Ready)' : 'Show-Ready & Tested')
                    : (isSwahili ? 'Kinatumika Nje Kazini' : 'Deployed in Field'),
                valueColor: asset.computedAvailableQuantity > 0 ? AppColors.successGreen : AppColors.warningAmber,
                showDivider: false,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),

          // 6. Live Custody & Work Assignment
          MagiqueDetailSection(
            title: isSwahili ? 'Mtu Aliyenacho & Kazi Inayoendelea' : 'Current Custody & Work Assignment',
            children: [
              if (asset.assignedTo != null) ...[
                MagiqueDetailKeyValueRow(
                  label: isSwahili ? 'Msimamizi / Mpokeaji' : 'Current Custodian',
                  value: asset.assignedTo!,
                  valueColor: AppColors.primaryBlue,
                ),
                MagiqueDetailKeyValueRow(
                  label: isSwahili ? 'Kazi / Mradi' : 'Assigned Project',
                  value: asset.currentProjectName ?? (isSwahili ? 'Kazi ya Nje ya Kampuni' : 'Field Production Gig'),
                ),
                MagiqueDetailKeyValueRow(
                  label: isSwahili ? 'Kusudi la Matumizi' : 'Assignment Purpose',
                  value: asset.currentPurpose ?? (isSwahili ? 'Uzalishaji wa Sauti/Video' : 'Field Operations'),
                ),
                MagiqueDetailKeyValueRow(
                  label: isSwahili ? 'Uthibitisho wa Stoo' : 'Gate & PIN Verification',
                  value: isSwahili ? 'PIN ya Mpokeaji Imethibitishwa' : 'PIN Verified by Custodian',
                  valueColor: AppColors.successGreen,
                  showDivider: false,
                ),
              ] else ...[
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.successBg,
                    borderRadius: AppRadius.radiusMd,
                    border: Border.all(color: AppColors.successGreen.withValues(alpha: 0.2)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.check_circle_outline_rounded, size: 18, color: AppColors.successGreen),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          isSwahili
                              ? 'Kifaa kipo salama ndani ya stoo. Hakuna mtu au shughuli inayokitumia kwa sasa.'
                              : 'Item is secure inside the store. Not currently deployed to any field job.',
                          style: const TextStyle(fontSize: 11.5, color: AppColors.successGreen, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.lg),

          // 7. Health, Maintenance & Workshop Status
          MagiqueDetailSection(
            title: isSwahili ? 'Afya, Matengenezo & Huduma' : 'Health, Maintenance & Condition',
            children: [
              MagiqueDetailKeyValueRow(
                label: isSwahili ? 'Hali ya Kifaa' : 'Condition Inspection',
                value: asset.conditionNotes ?? (isSwahili ? 'Safi, Kinafanya Kazi Vizuri' : 'Clean & fully operational'),
              ),
              MagiqueDetailKeyValueRow(
                label: isSwahili ? 'Huduma Ijayo (Service Due)' : 'Next Service Due',
                value: asset.nextServiceDueDate != null
                    ? '${asset.nextServiceDueDate!.year}-${asset.nextServiceDueDate!.month.toString().padLeft(2, "0")}-${asset.nextServiceDueDate!.day.toString().padLeft(2, "0")}'
                    : (isSwahili ? 'Afya Nzuri (Hakihitaji Huduma)' : 'Up to date (No service required)'),
                showDivider: !asset.damagePendingAssessment,
              ),
              if (asset.damagePendingAssessment) ...[
                const SizedBox(height: AppSpacing.xs),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: AppColors.dangerBg,
                    borderRadius: AppRadius.radiusMd,
                    border: Border.all(color: AppColors.dangerRed.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.build_circle_rounded, size: 18, color: AppColors.dangerRed),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isSwahili ? 'Kina Hitilafu: Kiko Kwenye Matengenezo' : 'Fault Flagged: Workshop Repair',
                              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.dangerRed),
                            ),
                            Text(
                              asset.pendingRepairNotes ?? (isSwahili ? 'Inasubiri tathmini ya fundi' : 'Awaiting technician assessment'),
                              style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.lg),

          // 8. Financial & Depreciation Breakdown (STRICTLY ROLE-PROTECTED)
          if (canViewFinancials)
            MagiqueDetailSection(
              title: isSwahili ? 'Mchanganuo wa Thamani & Uchakavu' : 'Valuation & Wear Breakdown',
              children: [
                MagiqueDetailKeyValueRow(
                  label: isSwahili ? 'Gharama ya Kununua' : 'Original Purchase Cost',
                  value: formatTzs(asset.valueTzs),
                  isTabular: true,
                ),
                MagiqueDetailKeyValueRow(
                  label: isSwahili ? 'Muda wa Matumizi (Useful Life)' : 'Useful Lifespan',
                  value: isSwahili ? '${asset.usefulLifeMonths} Miezi' : '${asset.usefulLifeMonths} Months',
                  isTabular: true,
                ),
                MagiqueDetailKeyValueRow(
                  label: isSwahili ? 'Kiwango cha Uchakavu / Mwezi' : 'Monthly Wear Rate',
                  value: formatTzs(asset.monthlyDepreciationTzs),
                  isTabular: true,
                ),
                MagiqueDetailKeyValueRow(
                  label: isSwahili ? 'Thamani Halisi ya Sasa' : 'Current Book Value',
                  value: formatTzs(asset.currentBookValueTzs),
                  isTabular: true,
                  valueColor: AppColors.primaryBlue,
                ),
                MagiqueDetailKeyValueRow(
                  label: isSwahili ? 'Njia ya Hesabu' : 'Calculation Method',
                  value: _formatDepreciation(asset.depreciationMethod),
                  showDivider: false,
                ),
                const SizedBox(height: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.primaryBlueTint.withValues(alpha: 0.35),
                    borderRadius: AppRadius.radiusMd,
                    border: Border.all(color: AppColors.primaryBlue.withValues(alpha: 0.2)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.info_outline_rounded, size: 16, color: AppColors.primaryBlue),
                          const SizedBox(width: 6),
                          Text(
                            isSwahili ? 'Vigezo vya Thamani ya Sasa' : 'Valuation Criteria Explained',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.primaryBlueDark),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        isSwahili
                            ? 'Kifaa hiki kilinunuliwa kwa ${formatTzs(asset.valueTzs)}. Thamani yake hupungua kwa ${formatTzs(asset.monthlyDepreciationTzs)} kila mwezi kulingana na muda wa huduma (${asset.usefulLifeMonths} miezi). Thamani yake ya sasa kwenye vitabu vya kampuni ni ${formatTzs(asset.currentBookValueTzs)}.'
                            : 'Purchased for ${formatTzs(asset.valueTzs)}. Depreciates by ${formatTzs(asset.monthlyDepreciationTzs)}/month over ${asset.usefulLifeMonths} months of useful life. Resulting current company book value is ${formatTzs(asset.currentBookValueTzs)}.',
                        style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary, height: 1.4),
                      ),
                    ],
                  ),
                ),
              ],
            )
          else
            // Privacy Shield notice for staff roles
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.subtleSurface,
                borderRadius: AppRadius.radiusMd,
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Row(
                children: [
                  const Icon(Icons.shield_outlined, size: 18, color: AppColors.textMuted),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      isSwahili
                          ? 'Taarifa za thamani ya manunuzi na uchakavu zinalindwa kwa viongozi na idara ya fedha.'
                          : 'Financial valuation & purchase costs are restricted to accounting and executive roles.',
                      style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: AppSpacing.lg),

          // 9. Embedded Movement / Audit Timeline
          MagiqueDetailSection(
            title: s.auditTimelineHeader,
            children: [
              _DrawerTimelineItem(
                title: isSwahili ? 'Kusajiliwa Kifaa Stoo' : 'Initial Store Registration',
                timestamp: '2026-11-15 08:30 EAT',
                actor: isSwahili ? 'Joseph M. (Mweka Stoo)' : 'Joseph M. (Storekeeper)',
                details: isSwahili
                    ? 'Serial #: ${asset.serialNumber} · ${asset.officeLocation}'
                    : 'S/N: ${asset.serialNumber} · ${asset.officeLocation}',
                dotColor: AppColors.successGreen,
                showConnector: asset.assignedTo != null || asset.damagePendingAssessment,
              ),
              if (asset.assignedTo != null)
                _DrawerTimelineItem(
                  title: isSwahili ? 'Kutolewa Kwenda Kazini' : 'Issued Out for Job',
                  timestamp: '2026-11-16 14:15 EAT',
                  actor: asset.assignedTo!,
                  details:
                      '${isSwahili ? "Kazi" : "Job"}: ${asset.currentProjectName ?? (isSwahili ? "Kazi ya Nje" : "Field Job")} · ${isSwahili ? "PIN Imethibitishwa" : "PIN Verified"}',
                  dotColor: AppColors.primaryBlue,
                  showConnector: asset.damagePendingAssessment,
                ),
              if (asset.damagePendingAssessment)
                _DrawerTimelineItem(
                  title: isSwahili ? 'Kimerudi Kibovu: Kwa Fundi' : 'Returned Damaged: Fundi Queue',
                  timestamp: '2026-11-16 23:45 EAT',
                  actor: isSwahili ? 'Mkaguzi wa Stoo' : 'Store Inspector',
                  details: asset.pendingRepairNotes ?? s.repairPendingNote,
                  dotColor: AppColors.dangerRed,
                  showConnector: false,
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
        icon: const Icon(Icons.history_rounded, size: 16),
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
            icon: const Icon(Icons.touch_app_rounded, size: 15),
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
          icon: const Icon(Icons.print_outlined, size: 16),
          label: Text(s.tooltipPrint, style: const TextStyle(fontSize: 12)),
        ),
      );
    }

    // Quick Return Action: If item is deployed and storekeeper is looking at it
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
          icon: const Icon(Icons.input_rounded, size: 15),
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
          icon: const Icon(Icons.send_rounded, size: 15),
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
          icon: const Icon(Icons.touch_app_rounded, size: 15),
          label: Text(
            isSwahili ? 'Omba Kifaa Hiki' : 'Request Equipment',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
        ),
      );
    }

    // Send to Repair Action
    if (canSendToRepair && !asset.damagePendingAssessment && onSendToRepair != null) {
      actions.add(
        OutlinedButton.icon(
          onPressed: () {
            Navigator.of(context).pop();
            onSendToRepair();
          },
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.warningAmber,
            side: const BorderSide(color: AppColors.warningAmber),
          ),
          icon: const Icon(Icons.build_circle_outlined, size: 15),
          label: Text(
            isSwahili ? 'Peleka Gereji' : 'Send to Workshop',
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
              'Kamera Body (Sony FX3 / Cinema)',
              'Kifuniko cha Sensor (Body Cap)',
              'Betri 2x za Sony (NP-FZ100)',
              'Chaja Asili ya Betri na Kebo',
              'Kipini cha Juu cha Sauti (XLR Top Handle)',
              'Kadi ya Kasi (Sony Tough 128GB)',
              'Mkoba Mgumu wa Kuzuia Maji (Peli Case)',
            ]
          : [
              'Camera Body (Sony FX3 / Cinema)',
              'Sensor Body Cap',
              '2x Sony Rechargeable Batteries (NP-FZ100)',
              'Original Dual Charger & Cable',
              'XLR Audio Top Handle Unit',
              'High-Speed Memory Card (128GB)',
              'Waterproof Hard Case (Peli Case)',
            ];
    }
    if (lowerName.contains('aputure') || lowerName.contains('light') || lowerCat.contains('light')) {
      return isSwahili
          ? [
              'Kichwa cha Taa ya LED (COB Light Head)',
              'Kifaa cha Kudhibiti Umeme (Control Ballast)',
              'Kisahani cha Mwangaza (Standard Reflector 55°)',
              'Kebo ya Neutrik ya Umeme (Neutrik PowerCon 6m)',
              'Kebo ya Kuunganisha Taa (Head Cable 3m)',
              'Kidhibiti cha Mbali (Wireless Remote / Antenna)',
              'Stendi ya Chuma ya Taa (Heavy Duty Stand)',
            ]
          : [
              'COB LED Light Head',
              'Control Box / Power Ballast',
              'Standard Reflector Dish (55°)',
              'Neutrik Power Cable (6m)',
              'Head Connection Cable (3m)',
              'Wireless Remote / Antenna',
              'Heavy-Duty Stand with Grip Head',
            ];
    }
    if (lowerName.contains('yamaha') || lowerName.contains('shure') || lowerName.contains('sound') || lowerCat.contains('audio')) {
      return isSwahili
          ? [
              'Mpokezi wa Mawimbi (Wireless Receiver Unit)',
              'Kipaza Sauti cha Mkononi (Handheld Transmitter)',
              'Kebo 2x za Sauti (Shielded XLR Audio Cables)',
              'Kifaa cha Umeme (Dedicated AC Power Supply)',
              'Antena 2x za Masafa Marefu (Half-Wave Antennas)',
              'Kasha Salama la Sauti (Padded Travel Box)',
            ]
          : [
              'Wireless Receiver Unit',
              'Handheld Microphone Transmitter',
              '2x Shielded Balanced XLR Cables',
              'Dedicated AC Power Supply',
              '2x Half-Wave UHF Antennas',
              'Padded Travel Hard Case',
            ];
    }
    if (lowerName.contains('macbook') || lowerName.contains('laptop') || lowerCat.contains('it')) {
      return isSwahili
          ? [
              'Kifaa Kuu cha Kompyuta (MacBook Pro)',
              'Chaja ya Umeme (Apple 140W USB-C Adapter)',
              'Kebo ya MagSafe 3 ya Kuchaji (2m)',
              'Kebo ya HDMI / USB-C Hub ya Kazi',
              'Mkoba wa Kulinda Kifaa (Padded Sleeve)',
            ]
          : [
              'Laptop Unit (MacBook Pro)',
              'Apple 140W USB-C Power Adapter',
              'Braided MagSafe 3 Cable (2m)',
              'Multi-Port USB-C / HDMI Adapter Hub',
              'Protective Padded Sleeve',
            ];
    }
    if (lowerName.contains('generator') || lowerName.contains('power') || lowerCat.contains('machinery')) {
      return isSwahili
          ? [
              'Kizio Kuu cha Jenereta (Honda EU30is)',
              'Kebo ya Kinga Umeme (Earth Grounding Spike & Wire)',
              'Kizibo cha Mafuta na Funnel Safi',
              'Kebo Kuu ya Usambazaji (Heavy Duty Cable)',
              'Tool Kit ya Dharura ya Matengenezo',
            ]
          : [
              'Generator Main Unit (Honda EU30is)',
              'Earth Grounding Spike & Copper Cable',
              'Fuel Cap & Clean Fuel Funnel',
              'Heavy-Duty Industrial Extension Cable',
              'Emergency Maintenance Tool Kit',
            ];
    }
    return isSwahili
        ? [
            'Kifaa Chenyewe Kikuu (Main Equipment Unit)',
            'Kebo ya Umeme / Chaja Asili',
            'Kasha au Mkoba wa Kuhifadhia (Storage Case)',
          ]
        : [
            'Main Equipment Unit',
            'Power Adapter / Charging Cable',
            'Protective Storage Case or Bag',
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
      padding: AppSpacing.paddingMd,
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
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              color: AppColors.textMuted,
              letterSpacing: 0.6,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: AppTypography.tabularStyle(
              fontSize: 12.5,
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
              width: 12,
              height: 12,
              margin: const EdgeInsets.only(top: 3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: dotColor,
              ),
            ),
            if (showConnector)
              Container(
                width: 1.5,
                height: 36,
                color: AppColors.borderLight,
              ),
          ],
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: showConnector ? AppSpacing.sm : 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                      ),
                    ),
                    Text(
                      timestamp,
                      style: AppTypography.tabularStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  actor,
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.primaryBlue),
                ),
                Text(
                  details,
                  style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
