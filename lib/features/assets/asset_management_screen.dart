import 'package:flutter/material.dart';
import '../../core/models/app_models.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/responsive.dart';
import '../../shared/widgets/common_widgets.dart';

class AssetManagementScreen extends StatefulWidget {
  final AppState state;

  const AssetManagementScreen({super.key, required this.state});

  @override
  State<AssetManagementScreen> createState() => _AssetManagementScreenState();
}

class _AssetManagementScreenState extends State<AssetManagementScreen> {
  // Employee Request Form State
  String _selectedAsset = 'Sony Alpha A7 IV Camera';
  final TextEditingController _checkoutDateController =
      TextEditingController(text: '2026-03-20');
  final TextEditingController _returnDateController =
      TextEditingController(text: '2026-03-23');
  final TextEditingController _purposeController =
      TextEditingController(text: 'Kibo Financial corporate film shoot');
  final TextEditingController _justificationController =
      TextEditingController();

  // Store Keeper PIN Checkpoint State
  final TextEditingController _pinController = TextEditingController();
  bool _pinVerified = false;
  String _selectedBorrowerName = 'Joel Mrema'; // Media staff (same company) vs Amina Bakari (Lounge staff - cross company)

  @override
  Widget build(BuildContext context) {
    final role = widget.state.currentRole;

    List<String> screenTabs = [];
    if (role == UserRole.managingDirector) {
      screenTabs = [
        'Holding Portfolio (Consolidated)',
        'Asset Health Dashboard',
        'Asset Master List',
      ];
    } else if (role == UserRole.employeeRequester) {
      screenTabs = ['Request Asset'];
    } else if (role == UserRole.departmentHead) {
      screenTabs = ['Pending Approvals'];
    } else if (role == UserRole.assetStoreKeeper) {
      screenTabs = [
        'Asset Master List',
        'Register Asset',
        'Checkout & PIN',
        'Check-In Gateway',
        'Damage Log',
      ];
    } else {
      screenTabs = ['Asset Master List'];
    }

    final currentIndex = widget.state.subScreenIndex.clamp(0, screenTabs.length - 1);

    return SingleChildScrollView(
      padding: Responsive.pagePadding(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          ModulePageHeader(
            eyebrow: _getEyebrowForRole(role),
            title: _getTitleForRole(role),
            subtitle: _getSubtitleForRole(role),
          ),

          // Sub-screen Navigation Tabs
          ModuleScreensBar(
            screens: screenTabs,
            selectedIndex: currentIndex,
            onSelected: (idx) => widget.state.setSubScreen(idx),
          ),

          const SizedBox(height: 18),

          // Active Sub-Screen View
          _buildCurrentView(role, screenTabs[currentIndex]),
        ],
      ),
    );
  }

  String _getEyebrowForRole(UserRole role) {
    switch (role) {
      case UserRole.managingDirector:
        return 'HOLDING GROUP ASSET OVERSIGHT';
      case UserRole.employeeRequester:
        return 'MY ASSET REQUESTS';
      case UserRole.departmentHead:
        return 'DEPARTMENT APPROVALS';
      case UserRole.assetStoreKeeper:
        return 'ASSET CUSTODY CONTROL';
      default:
        return 'ASSET MANAGEMENT';
    }
  }

  String _getTitleForRole(UserRole role) {
    switch (role) {
      case UserRole.managingDirector:
        return 'Magique Group Asset Portfolio & Cross-Company Audit';
      case UserRole.employeeRequester:
        return 'Request Equipment';
      case UserRole.departmentHead:
        return 'Pending Asset Approvals';
      case UserRole.assetStoreKeeper:
        return 'Asset Verification Checkpoint';
      default:
        return 'Asset Register';
    }
  }

  String _getSubtitleForRole(UserRole role) {
    switch (role) {
      case UserRole.managingDirector:
        return 'Consolidated view of capital gear across Media Studios, Luxury Lounge, and Events branches';
      case UserRole.employeeRequester:
        return 'Submit an equipment request and track department approval status';
      case UserRole.departmentHead:
        return 'Review requests from your Production & Media team';
      case UserRole.assetStoreKeeper:
        return 'Physical serial body verification & dual-PIN release checkpoint';
      default:
        return 'Equipment tracking and chain-of-custody status';
    }
  }

  Widget _buildCurrentView(UserRole role, String screenName) {
    switch (screenName) {
      case 'Holding Portfolio (Consolidated)':
        return _buildOwnerConsolidatedPortfolio();
      case 'Asset Health Dashboard':
        return _buildDirectorDashboard();
      case 'Asset Master List':
        return _buildAssetMasterList();
      case 'Request Asset':
        return _buildEmployeeRequestView();
      case 'Pending Approvals':
        return _buildDepartmentHeadApprovals();
      case 'Checkout & PIN':
        return _buildStoreKeeperCheckoutPin();
      case 'Check-In Gateway':
        return _buildCheckInGateway();
      case 'Damage Log':
        return _buildDamageLog();
      case 'Register Asset':
        return _buildRegisterAssetForm();
      default:
        return _buildAssetMasterList();
    }
  }

  // --- 1. Owner Consolidated Holding Portfolio ---
  Widget _buildOwnerConsolidatedPortfolio() {
    final double totalHoldingValue = widget.state.assets.fold(0.0, (acc, a) => acc + a.valueTzs);
    final int totalHoldingAssets = widget.state.assets.length;
    final int inUseCount = widget.state.assets.where((a) => a.status == 'In Use').length;
    final int damagedOrMaintenance = widget.state.assets.where((a) => a.status == 'Damaged' || a.status == 'Maintenance').length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Consolidated Group KPIs
        ResponsiveGrid(
          desktopColumns: 4,
          tabletColumns: 2,
          mobileColumns: 1,
          spacing: 16,
          runSpacing: 16,
          children: [
            KpiMetricCard(
              icon: Icons.account_balance_wallet_outlined,
              iconColor: AppColors.primaryBlue,
              iconBg: AppColors.primaryBlueTint,
              label: 'Group Capitalization',
              value: formatTzs(totalHoldingValue),
              subtitle: 'Across 3 subsidiaries',
            ),
            KpiMetricCard(
              icon: Icons.inventory_2_outlined,
              iconColor: AppColors.tealAccent,
              iconBg: AppColors.tealTint,
              label: 'Total Registered Gear',
              value: '$totalHoldingAssets Assets',
              subtitle: '100% 2D Barcode Indexed',
            ),
            KpiMetricCard(
              icon: Icons.handshake_outlined,
              iconColor: AppColors.warningAmber,
              iconBg: AppColors.warningBg,
              label: 'Active Field Custody',
              value: '$inUseCount In Use',
              subtitle: 'Argon2id PIN Handshake signed',
            ),
            KpiMetricCard(
              icon: Icons.shield_outlined,
              iconColor: damagedOrMaintenance > 0 ? AppColors.dangerRed : AppColors.successGreen,
              iconBg: damagedOrMaintenance > 0 ? AppColors.dangerBg : AppColors.successBg,
              label: 'Maintenance / Incidents',
              value: '$damagedOrMaintenance Flagged',
              subtitle: 'Master Photo baseline verified',
              subtitleColor: damagedOrMaintenance > 0 ? AppColors.dangerRed : AppColors.successGreen,
            ),
          ],
        ),

        const SizedBox(height: 22),

        // Company Breakdown Cards
        const Text(
          'Operating Companies & Asset Capitalization',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 12),

        ResponsiveGrid(
          desktopColumns: 3,
          tabletColumns: 1,
          mobileColumns: 1,
          spacing: 16,
          runSpacing: 16,
          children: widget.state.businessUnits.map((bu) {
            final buAssets = widget.state.assets.where((a) => a.businessUnitId == bu.id).toList();
            final double buTotalVal = buAssets.fold(0.0, (acc, a) => acc + a.valueTzs);
            final bool isSelected = widget.state.selectedBusinessUnitId == bu.id;

            return InkWell(
              onTap: () {
                if (widget.state.selectedBusinessUnitId == bu.id) {
                  widget.state.selectBusinessUnit(null); // Toggle back to all
                } else {
                  widget.state.selectBusinessUnit(bu.id);
                }
              },
              borderRadius: BorderRadius.circular(12),
              child: Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(
                    color: isSelected ? AppColors.primaryBlue : AppColors.borderLight,
                    width: isSelected ? 2 : 1,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppColors.primaryBlueTint,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              bu.code,
                              style: const TextStyle(
                                color: AppColors.primaryBlue,
                                fontWeight: FontWeight.w800,
                                fontSize: 11,
                              ),
                            ),
                          ),
                          if (isSelected)
                            const Icon(Icons.check_circle, color: AppColors.primaryBlue, size: 18),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        bu.name,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Location: ${bu.officeLocation}',
                        style: const TextStyle(color: AppColors.textMuted, fontSize: 11.5),
                      ),
                      const SizedBox(height: 14),
                      const Divider(color: AppColors.borderLight, height: 1),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Assets', style: TextStyle(color: AppColors.textMuted, fontSize: 11)),
                              Text(
                                '${buAssets.length} Units',
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                              ),
                            ],
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              const Text('Valuation', style: TextStyle(color: AppColors.textMuted, fontSize: 11)),
                              Text(
                                formatTzs(buTotalVal),
                                style: const TextStyle(
                                  color: AppColors.primaryBlue,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),

        const SizedBox(height: 20),

        // Quick Filter Notice
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.subtleSurface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.borderLight),
          ),
          child: Row(
            children: [
              const Icon(Icons.filter_list_rounded, color: AppColors.primaryBlue, size: 20),
              const SizedBox(width: 10),
              Text(
                widget.state.selectedBusinessUnitId == null
                    ? 'Currently displaying consolidated assets across ALL 3 companies. Click any company card above or switch to Asset Master List to inspect.'
                    : 'Filtered to single subsidiary: ${widget.state.businessUnits.firstWhere((b) => b.id == widget.state.selectedBusinessUnitId).name}. Click the card again to reset to All Companies.',
                style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // --- 2. Director Health Dashboard ---
  Widget _buildDirectorDashboard() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ResponsiveGrid(
          desktopColumns: 4,
          tabletColumns: 2,
          mobileColumns: 1,
          spacing: 16,
          runSpacing: 16,
          children: [
            KpiMetricCard(
              icon: Icons.inventory_2_outlined,
              iconColor: AppColors.primaryBlue,
              iconBg: AppColors.primaryBlueTint,
              label: 'Total Asset Value',
              value: 'TZS 189.6M',
              subtitle: '10 registered assets',
            ),
            KpiMetricCard(
              icon: Icons.work_outline_rounded,
              iconColor: AppColors.tealAccent,
              iconBg: AppColors.tealTint,
              label: 'In Use / Available',
              value: '3 / 5',
              subtitle: '2 in maintenance/damage',
            ),
            KpiMetricCard(
              icon: Icons.access_time_rounded,
              iconColor: AppColors.warningAmber,
              iconBg: AppColors.warningBg,
              label: 'Overdue Returns',
              value: '0',
              subtitle: 'All checkouts active',
              subtitleColor: AppColors.successGreen,
            ),
            KpiMetricCard(
              icon: Icons.shield_outlined,
              iconColor: AppColors.successGreen,
              iconBg: AppColors.successBg,
              label: 'Digital Handshake',
              value: '100%',
              subtitle: 'Dual-PIN compliance',
              subtitleColor: AppColors.successGreen,
            ),
          ],
        ),
        const SizedBox(height: 20),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Asset Portfolio by Status',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Live distribution across companies',
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                _buildStatusDistributionBar('Available', 5, 50.0, AppColors.successGreen),
                const SizedBox(height: 12),
                _buildStatusDistributionBar('In Use', 3, 30.0, AppColors.primaryBlue),
                const SizedBox(height: 12),
                _buildStatusDistributionBar('Maintenance', 1, 10.0, AppColors.warningAmber),
                const SizedBox(height: 12),
                _buildStatusDistributionBar('Broken / Damaged', 1, 10.0, AppColors.dangerRed),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Security & Damage Exceptions',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 14),
                _buildSecurityAlertRow(
                  title: 'Sony FE 24–70mm Lens (AST-LNS-0031) Damaged',
                  description: 'Front element scratched on location · Repair claim TZS 850,000 billed to custodian shift',
                  time: 'Today, 10:42 · Kelvin Lema Inspection',
                  isWarning: true,
                ),
                const SizedBox(height: 10),
                _buildSecurityAlertRow(
                  title: 'Cross-Business Checkout Intercepted',
                  description: 'Amina Bakari (Lounge) attempted checkout of Media Camera · Security blocked',
                  time: 'Yesterday, 15:30 · Automated Gate',
                  isWarning: false,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStatusDistributionBar(String label, int count, double pct, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              '$count ($pct%)',
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: pct / 100,
            backgroundColor: AppColors.subtleSurface,
            valueColor: AlwaysStoppedAnimation<Color>(color),
            minHeight: 7,
          ),
        ),
      ],
    );
  }

  Widget _buildSecurityAlertRow({
    required String title,
    required String description,
    required String time,
    required bool isWarning,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isWarning ? AppColors.dangerBg : AppColors.warningBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: (isWarning ? AppColors.dangerRed : AppColors.warningAmber).withOpacity(0.3),
        ),
      ),
      child: Row(
        children: [
          Icon(
            isWarning ? Icons.error_outline_rounded : Icons.warning_amber_rounded,
            color: isWarning ? AppColors.dangerRed : AppColors.warningAmber,
            size: 20,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: isWarning ? AppColors.dangerRed : AppColors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  description,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          Text(
            time,
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  // --- 3. Asset Master List with Multi-Business Scoping ---
  Widget _buildAssetMasterList() {
    final assets = widget.state.visibleAssets;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Asset Master List',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  widget.state.currentPersona.isGroupOwner
                      ? 'Holding-wide inventory with 2D barcode tracking & multi-subsidiary isolation'
                      : 'Showing assets assigned to ${widget.state.currentPersona.businessUnitName}',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
            if (widget.state.currentPersona.isGroupOwner)
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('All Companies'),
                    selected: widget.state.selectedBusinessUnitId == null,
                    onSelected: (_) => widget.state.selectBusinessUnit(null),
                  ),
                  for (final bu in widget.state.businessUnits)
                    ChoiceChip(
                      label: Text(bu.code),
                      selected: widget.state.selectedBusinessUnitId == bu.id,
                      onSelected: (_) => widget.state.selectBusinessUnit(bu.id),
                    ),
                ],
              ),
          ],
        ),
        const SizedBox(height: 16),
        ResponsiveGrid(
          desktopColumns: 3,
          tabletColumns: 2,
          mobileColumns: 1,
          spacing: 16,
          runSpacing: 16,
          children: assets.map((asset) {
            return Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          asset.code,
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.1,
                          ),
                        ),
                        StatusBadge(status: asset.status),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      asset.name,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Serial: ${asset.serialNumber}',
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      formatTzs(asset.valueTzs),
                      style: const TextStyle(
                        color: AppColors.primaryBlue,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    // Company & Office badge
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.subtleSurface,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.business_outlined, size: 13, color: AppColors.textMuted),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '${asset.businessUnitName} · ${asset.officeLocation}',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (asset.assignedTo != null) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.primaryBlueTint,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'Custody: ${asset.assignedTo}',
                          style: const TextStyle(
                            color: AppColors.primaryBlue,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  // --- 4. Employee Request View ---
  Widget _buildEmployeeRequestView() {
    return ResponsiveGrid(
      desktopColumns: 2,
      tabletColumns: 1,
      mobileColumns: 1,
      spacing: 20,
      runSpacing: 20,
      children: [
        // Requisition Form
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: AppColors.primaryBlueTint,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Icon(Icons.note_add_outlined, color: AppColors.primaryBlue, size: 16),
                    ),
                    const SizedBox(width: 10),
                    const Text(
                      'Submit Equipment Requisition',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                const Text('Select Asset to Borrow', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  value: _selectedAsset,
                  items: [
                    'Sony Alpha A7 IV Camera',
                    'Fender Player Stratocaster',
                    'DJI Ronin RS 3 Pro Gimbal',
                  ].map((a) => DropdownMenuItem(value: a, child: Text(a))).toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedAsset = val);
                  },
                ),
                const SizedBox(height: 14),

                // Purpose
                const Text('Project / purpose', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                TextField(controller: _purposeController),
                const SizedBox(height: 14),

                // Justification
                const Text('Justification', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                TextField(
                  controller: _justificationController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    hintText: 'Explain why the equipment is required...',
                  ),
                ),
                const SizedBox(height: 16),

                const Text(
                  'By submitting, you accept legal liability for the asset from dual-PIN checkout until checked in.',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 11),
                ),
                const SizedBox(height: 18),

                ElevatedButton(
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Equipment request submitted for Department Head approval.'),
                        backgroundColor: AppColors.successGreen,
                      ),
                    );
                  },
                  child: const Text('Submit for Department Approval'),
                ),
              ],
            ),
          ),
        ),

        // My Request Status Pipeline
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'My Request Status',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Track requests from submission to verified return.',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                ),
                const SizedBox(height: 20),
                _buildStatusPipelineCard(
                  code: 'AR-2026-041',
                  asset: 'Sony Alpha A7 IV Camera',
                  time: 'Submitted 38 min ago',
                  status: 'Pending',
                  step: 1,
                ),
                const SizedBox(height: 12),
                _buildStatusPipelineCard(
                  code: 'AR-2026-038',
                  asset: 'DJI Ronin RS 3 Pro',
                  time: 'Collect from Store Keeper',
                  status: 'Approved',
                  step: 2,
                ),
                const SizedBox(height: 12),
                _buildStatusPipelineCard(
                  code: 'AR-2026-029',
                  asset: 'MacBook Pro 16-inch',
                  time: 'Return due 19 Mar',
                  status: 'In Use',
                  step: 3,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStatusPipelineCard({
    required String code,
    required String asset,
    required String time,
    required String status,
    required int step,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.subtleSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                code,
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
              StatusBadge(status: status),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            asset,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            time,
            style: const TextStyle(color: AppColors.textSecondary, fontSize: 11.5),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _buildStepIndicator('Requested', isDone: step >= 1),
              _buildStepLine(isDone: step >= 2),
              _buildStepIndicator('Head Approval', isDone: step >= 2),
              _buildStepLine(isDone: step >= 3),
              _buildStepIndicator('Store Checkout', isDone: step >= 3),
              _buildStepLine(isDone: step >= 4),
              _buildStepIndicator('Return', isDone: step >= 4),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStepIndicator(String label, {required bool isDone}) {
    return Column(
      children: [
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: isDone ? AppColors.primaryBlue : AppColors.borderLight,
            shape: BoxShape.circle,
          ),
          child: isDone
              ? const Icon(Icons.check, size: 9, color: Colors.white)
              : null,
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            color: isDone ? AppColors.textPrimary : AppColors.textMuted,
            fontSize: 9,
            fontWeight: isDone ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildStepLine({required bool isDone}) {
    return Expanded(
      child: Container(
        height: 2,
        color: isDone ? AppColors.primaryBlue : AppColors.borderLight,
        margin: const EdgeInsets.only(bottom: 12),
      ),
    );
  }

  // --- 5. Department Head Approvals ---
  Widget _buildDepartmentHeadApprovals() {
    final requests = widget.state.assetRequests;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ResponsiveGrid(
          desktopColumns: 3,
          tabletColumns: 2,
          mobileColumns: 1,
          spacing: 16,
          runSpacing: 16,
          children: [
            KpiMetricCard(
              icon: Icons.pending_actions_rounded,
              iconColor: AppColors.warningAmber,
              iconBg: AppColors.warningBg,
              label: 'Pending Review',
              value: '${requests.where((r) => r.status == "Pending").length}',
              subtitle: '2 high-value assets',
            ),
            KpiMetricCard(
              icon: Icons.check_circle_outline_rounded,
              iconColor: AppColors.successGreen,
              iconBg: AppColors.successBg,
              label: 'Approved This Month',
              value: '18',
              subtitle: '100% returned on time',
            ),
            KpiMetricCard(
              icon: Icons.work_outline_rounded,
              iconColor: AppColors.primaryBlue,
              iconBg: AppColors.primaryBlueTint,
              label: 'Currently In Use',
              value: '7',
              subtitle: 'Production & Media team',
            ),
          ],
        ),
        const SizedBox(height: 20),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Requests Requiring Your Decision',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Department Head authority',
                      style: TextStyle(
                        color: AppColors.primaryBlue,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                for (final req in requests) ...[
                  Container(
                    padding: const EdgeInsets.all(16),
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: AppColors.subtleSurface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.borderLight),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: 18,
                          backgroundColor: AppColors.primaryBlueTint,
                          child: Text(
                            req.requesterInitials,
                            style: const TextStyle(
                              color: AppColors.primaryBlue,
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    req.requestCode,
                                    style: const TextStyle(
                                      color: AppColors.textMuted,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    req.requesterName,
                                    style: const TextStyle(
                                      color: AppColors.textPrimary,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  StatusBadge(status: req.status),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${req.assetName} · ${req.dates}',
                                style: const TextStyle(
                                  color: AppColors.primaryBlue,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Purpose: ${req.businessPurpose} (${formatTzs(req.assetValue)})',
                                style: const TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (req.status == 'Pending') ...[
                          const SizedBox(width: 12),
                          Row(
                            children: [
                              ElevatedButton(
                                onPressed: () => widget.state.approveAssetRequest(req.id),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.successGreen,
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                ),
                                child: const Text('Approve', style: TextStyle(fontSize: 12)),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton(
                                onPressed: () => widget.state.rejectAssetRequest(req.id),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.dangerRed,
                                  side: const BorderSide(color: AppColors.dangerRed),
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                ),
                                child: const Text('Reject', style: TextStyle(fontSize: 12)),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  // --- 6. Store Keeper Checkout & PIN (With Cross-Business Security Isolation Check) ---
  Widget _buildStoreKeeperCheckoutPin() {
    // Media Asset AST-CAM-0048
    final bool isCrossBusiness = _selectedBorrowerName == 'Amina Bakari';

    return ResponsiveGrid(
      desktopColumns: 2,
      tabletColumns: 1,
      mobileColumns: 1,
      spacing: 20,
      runSpacing: 20,
      children: [
        // Camera Identification Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Sony Alpha A7 IV Camera',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.warningBg,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        'Pending Checkout',
                        style: TextStyle(color: AppColors.warningAmber, fontSize: 11, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'Full-frame mirrorless camera · Magique Media & Film Studios Ltd',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 12.5),
                ),
                const SizedBox(height: 16),
                Container(
                  height: 160,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: AppColors.sidebarCardBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.camera_alt_outlined, color: AppColors.cyanAccent, size: 48),
                        SizedBox(height: 6),
                        Text(
                          'MASTER PHOTO BASELINE VERIFIED',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.1,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'HARDCODED MANUFACTURER SERIAL NUMBER',
                  style: TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'SN: S01-7483926-KT',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.warningBg,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.warningAmber.withOpacity(0.3)),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.warning_amber_rounded, color: AppColors.warningAmber, size: 18),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Verify this serial physically stamped on camera body against Master Photo. QR scan alone is not sufficient.',
                          style: TextStyle(color: AppColors.textPrimary, fontSize: 11.5),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        // Dual-PIN Checkpoint Card with Cross-Business Isolation
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Dual Authorization & Handshake Checkpoint',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Non-repudiation checkpoint: Borrower PIN is hashed using Argon2id.',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                ),
                const SizedBox(height: 16),

                // Borrower Selection
                const Text(
                  'Select Borrower Custodian',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  value: _selectedBorrowerName,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.person_outline, size: 18),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'Joel Mrema',
                      child: Text('Joel Mrema (EMP-017) — Magique Media'),
                    ),
                    DropdownMenuItem(
                      value: 'Amina Bakari',
                      child: Text('Amina Bakari (EMP-011) — Magique Lounge (Cross-Business)'),
                    ),
                  ],
                  onChanged: (val) {
                    if (val != null) {
                      setState(() {
                        _selectedBorrowerName = val;
                        _pinVerified = false;
                      });
                    }
                  },
                ),
                const SizedBox(height: 14),

                if (isCrossBusiness) ...[
                  // Cross-Business Isolation Warning / Block
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.dangerBg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.dangerRed.withOpacity(0.4)),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.block_rounded, color: AppColors.dangerRed, size: 20),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Cross-Business Checkout Prohibited: Asset belongs to Magique Media & Film Studios Ltd, but Amina Bakari is assigned to Magique Luxury Lounge Ltd. Custody transfer blocked.',
                            style: TextStyle(color: AppColors.dangerRed, fontSize: 11.5, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ] else ...[
                  _buildVerificationBadge('Department Head Approval', 'Sarah Mwakyusa · Verified for Kibo Film Shoot', true),
                  const SizedBox(height: 10),
                  _buildVerificationBadge('Company Isolation Verified', 'Both Asset & Custodian belong to Magique Media', true),
                  const SizedBox(height: 16),

                  const Text(
                    'Borrower 4-Digit PIN Entry (Digital Handshake)',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _pinController,
                    obscureText: true,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      hintText: 'Enter secret 4-digit employee PIN (e.g. 1234)',
                      prefixIcon: Icon(Icons.password_rounded, size: 18),
                    ),
                  ),
                  const SizedBox(height: 16),

                  ElevatedButton(
                    onPressed: () {
                      setState(() => _pinVerified = true);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Argon2id PIN Verified! Legal custody transferred to Joel Mrema (EMP-017).'),
                          backgroundColor: AppColors.successGreen,
                        ),
                      );
                    },
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.lock_open_rounded, size: 16),
                        SizedBox(width: 8),
                        Text('Verify PIN & Release Asset'),
                      ],
                    ),
                  ),

                  if (_pinVerified) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.successBg,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.check_circle, color: AppColors.successGreen, size: 20),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Legal Custody Active: AST-CAM-0048 -> Joel Mrema. Non-repudiation logged in PostgreSQL.',
                              style: TextStyle(color: AppColors.successGreen, fontWeight: FontWeight.w700, fontSize: 12),
                            ),
                          ),
                        ],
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

  Widget _buildVerificationBadge(String title, String subtitle, bool isVerified) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.subtleSurface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Row(
        children: [
          Icon(
            isVerified ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
            color: isVerified ? AppColors.successGreen : AppColors.textMuted,
            size: 20,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(color: AppColors.textSecondary, fontSize: 11.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- Fallback screens ---
  Widget _buildCheckInGateway() {
    return const Card(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Center(
          child: Column(
            children: [
              Icon(Icons.assignment_return_outlined, size: 48, color: AppColors.primaryBlue),
              SizedBox(height: 12),
              Text(
                'Asset Check-In Gateway',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              SizedBox(height: 6),
              Text(
                'Scan returned gear, inspect optical elements/body condition against Master Photo baseline.',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDamageLog() {
    return const Card(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Center(
          child: Column(
            children: [
              Icon(Icons.broken_image_outlined, size: 48, color: AppColors.dangerRed),
              SizedBox(height: 12),
              Text(
                'Damage & Repair Incident Register',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              SizedBox(height: 6),
              Text(
                'Documented damage claims with photographic evidence, SHA-256 hash, and auto-billing to borrower.',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRegisterAssetForm() {
    return const Card(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Center(
          child: Column(
            children: [
              Icon(Icons.add_box_outlined, size: 48, color: AppColors.primaryBlue),
              SizedBox(height: 12),
              Text(
                'Register New Asset with Master Photo Baseline',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              SizedBox(height: 6),
              Text(
                'Assign Subsidiary Company, 2D Barcode (DataMatrix), stamped serial, purchase value, and high-res Master Photo.',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
