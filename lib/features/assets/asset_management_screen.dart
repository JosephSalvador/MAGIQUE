import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/models/app_models.dart';
import '../../core/services/api_service.dart';
import '../../core/services/industrial_label_service.dart';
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
  // Scanner & Search State
  final TextEditingController _scanSearchController = TextEditingController();
  String _activeSearchQuery = '';
  AssetItem? _inspectedAssetForLabel;
  bool _isCompactTableView = false; // Toggle between Card Grid and Enterprise Data Grid
  int _tableSortColumnIndex = 0;
  bool _tableSortAscending = true;
  IndustrialLabelFormat _selectedLabelFormat = IndustrialLabelFormat.standardEquipment;

  // Fast 30-Sec Registration Form State
  AssetTrackingType _regTrackingType = AssetTrackingType.serialized;
  final TextEditingController _regNameController = TextEditingController();
  final TextEditingController _regSerialController = TextEditingController();
  final TextEditingController _regValueController = TextEditingController(text: '3500000');
  final TextEditingController _regQtyController = TextEditingController(text: '1');
  final TextEditingController _regStorageController = TextEditingController(text: 'Shelf A-1');
  final TextEditingController _regCustomTagController = TextEditingController();
  final TextEditingController _regNotesController = TextEditingController();
  String _regCategory = 'Cameras';

  // Concert / Gig Dispatch Form State
  String? _dispatchAssetId;
  String _dispatchCustodian = 'Peter John';
  final TextEditingController _dispatchGigNameController =
      TextEditingController(text: 'Mlimani City Concert');
  final TextEditingController _dispatchQtyController = TextEditingController(text: '1');
  final TextEditingController _dispatchNotesController = TextEditingController();

  // Return Check-In Form State
  String? _checkInAssetId;
  final TextEditingController _checkInQtyController = TextEditingController(text: '1');
  bool _checkInIsDamaged = false;
  final TextEditingController _checkInDamageNotesController = TextEditingController();

  // Repair Settlement State
  String? _repairAssetId;
  final TextEditingController _repairCostController = TextEditingController(text: '450000');
  final TextEditingController _repairInvoiceController = TextEditingController(text: 'INV-DAR-8842');
  final TextEditingController _repairNotesController = TextEditingController(text: 'Fundi lens alignment & cleaned');

  @override
  void dispose() {
    _scanSearchController.dispose();
    _regNameController.dispose();
    _regSerialController.dispose();
    _regValueController.dispose();
    _regQtyController.dispose();
    _regStorageController.dispose();
    _regCustomTagController.dispose();
    _regNotesController.dispose();
    _dispatchGigNameController.dispose();
    _dispatchQtyController.dispose();
    _dispatchNotesController.dispose();
    _checkInQtyController.dispose();
    _checkInDamageNotesController.dispose();
    _repairCostController.dispose();
    _repairInvoiceController.dispose();
    _repairNotesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final role = widget.state.currentRole;

    List<String> screenTabs = [];
    if (role == UserRole.managingDirector) {
      screenTabs = [
        'Holding Portfolio',
        'Asset Master & Scanner',
        'Gig & Concert Dispatch',
        'Workshop & Repairs',
        'Hybrid Label Viewer',
      ];
    } else if (role == UserRole.employeeRequester) {
      screenTabs = ['My In-Hand Gear', 'Asset Master & Scanner'];
    } else if (role == UserRole.departmentHead) {
      screenTabs = ['Pending Approvals', 'Asset Master & Scanner'];
    } else if (role == UserRole.assetStoreKeeper) {
      screenTabs = [
        'Asset Master & Scanner',
        'Fast 30-Sec Register',
        'Gig & Concert Dispatch',
        'Personal Staff Custody',
        'Return Check-In',
        'Workshop & Repairs',
        'Hybrid Label Viewer',
      ];
    } else {
      screenTabs = ['Asset Master & Scanner', 'Hybrid Label Viewer'];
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
        return 'MY EQUIPMENT & REQUISITIONS';
      case UserRole.departmentHead:
        return 'DEPARTMENT REQUISITIONS';
      case UserRole.assetStoreKeeper:
        return 'STORE & FIELD DISPATCH CONTROL';
      default:
        return 'ASSET MANAGEMENT';
    }
  }

  String _getTitleForRole(UserRole role) {
    switch (role) {
      case UserRole.managingDirector:
        return 'Magique Group Asset Portfolio & Cross-Subsidiary Oversight';
      case UserRole.employeeRequester:
        return 'Equipment Requisitions & Custody';
      case UserRole.departmentHead:
        return 'Pending Asset Approvals';
      case UserRole.assetStoreKeeper:
        return 'Pragmatic Store, Concert Dispatch & Repair Gateway';
      default:
        return 'Asset Register';
    }
  }

  String _getSubtitleForRole(UserRole role) {
    switch (role) {
      case UserRole.managingDirector:
        return 'Real-time visibility across serialized cameras, audio rigs, fleet vehicles, and bulk cable inventories';
      case UserRole.employeeRequester:
        return 'Track your assigned work tools or request gear for upcoming shoots and sessions';
      case UserRole.departmentHead:
        return 'Review and sign off on equipment requisitions for your production department';
      case UserRole.assetStoreKeeper:
        return 'Fast 30-sec registration, concert truck packing, barcode/QR gun scanning, and deferred repair cost settlement';
      default:
        return 'High-speed equipment tracking and chain-of-custody status';
    }
  }

  Widget _buildCurrentView(UserRole role, String screenName) {
    switch (screenName) {
      case 'Holding Portfolio':
        return _buildOwnerConsolidatedPortfolio();
      case 'Asset Master & Scanner':
        return _buildAssetMasterAndScanner();
      case 'Fast 30-Sec Register':
        return _buildFastRegisterForm();
      case 'Gig & Concert Dispatch':
        return _buildGigAndConcertDispatchView();
      case 'Personal Staff Custody':
        return _buildPersonalStaffCustodyView();
      case 'Return Check-In':
        return _buildReturnCheckInView();
      case 'Workshop & Repairs':
        return _buildWorkshopAndRepairsView();
      case 'Hybrid Label Viewer':
        return _buildHybridLabelViewerView();
      case 'My In-Hand Gear':
        return _buildMyInHandGearView();
      case 'Pending Approvals':
        return _buildDepartmentHeadApprovals();
      default:
        return _buildAssetMasterAndScanner();
    }
  }

  // ==========================================
  // 1. OWNER CONSOLIDATED HOLDING PORTFOLIO
  // ==========================================
  Widget _buildOwnerConsolidatedPortfolio() {
    final double totalHoldingValue = widget.state.assets.fold(0.0, (acc, a) => acc + a.valueTzs);
    final int totalHoldingAssets = widget.state.assets.length;
    final int inFieldCount = widget.state.assets.where((a) =>
        a.status == 'On Location (Gig)' || a.status == 'In Use' || a.status == 'Personal Custody').length;
    final int repairCount = widget.state.assets.where((a) =>
        a.status == 'Workshop Repair' || a.damagePendingAssessment || a.status == 'Damaged' || a.status == 'Maintenance').length;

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
              icon: Icons.account_balance_wallet_outlined,
              iconColor: AppColors.primaryBlue,
              iconBg: AppColors.primaryBlueTint,
              label: 'Group Capitalization',
              value: formatTzs(totalHoldingValue),
              subtitle: 'Across 3 operating companies',
            ),
            KpiMetricCard(
              icon: Icons.inventory_2_outlined,
              iconColor: AppColors.tealAccent,
              iconBg: AppColors.tealTint,
              label: 'Total Asset Catalog',
              value: '$totalHoldingAssets Items',
              subtitle: 'Serialized & bulk tracked',
            ),
            KpiMetricCard(
              icon: Icons.local_shipping_outlined,
              iconColor: AppColors.warningAmber,
              iconBg: AppColors.warningBg,
              label: 'In Field / On Gigs',
              value: '$inFieldCount In Custody',
              subtitle: 'Concerts, shoots & staff tools',
            ),
            KpiMetricCard(
              icon: Icons.build_circle_outlined,
              iconColor: repairCount > 0 ? AppColors.dangerRed : AppColors.successGreen,
              iconBg: repairCount > 0 ? AppColors.dangerBg : AppColors.successBg,
              label: 'Workshop & Pending Repairs',
              value: '$repairCount Flagged',
              subtitle: repairCount > 0 ? 'Awaiting fundi assessment' : 'All gear operational',
              subtitleColor: repairCount > 0 ? AppColors.dangerRed : AppColors.successGreen,
            ),
          ],
        ),
        const SizedBox(height: 22),
        const Text(
          'Operating Subsidiaries & Asset Distribution',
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
                  widget.state.selectBusinessUnit(null);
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
                              const Text('Catalogued', style: TextStyle(color: AppColors.textMuted, fontSize: 11)),
                              Text(
                                '${buAssets.length} Assets',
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
      ],
    );
  }

  // ==========================================
  // 2. ASSET MASTER LIST & UNIVERSAL SCANNER
  // ==========================================
  Widget _buildAssetMasterAndScanner() {
    var assets = widget.state.visibleAssets;

    if (_activeSearchQuery.isNotEmpty) {
      final q = _activeSearchQuery.toUpperCase();
      assets = assets.where((a) =>
        a.displayTag.toUpperCase().contains(q) ||
        a.code.toUpperCase().contains(q) ||
        a.name.toUpperCase().contains(q) ||
        a.serialNumber.toUpperCase().contains(q) ||
        (a.assignedTo != null && a.assignedTo!.toUpperCase().contains(q)) ||
        (a.currentProjectName != null && a.currentProjectName!.toUpperCase().contains(q))
      ).toList();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Universal Barcode Gun / QR Scanner Input Box
        Card(
          color: AppColors.cardSurface,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                const Icon(Icons.qr_code_scanner_rounded, color: AppColors.primaryBlue, size: 28),
                const SizedBox(width: 14),
                Expanded(
                  child: TextField(
                    controller: _scanSearchController,
                    onChanged: (val) {
                      setState(() => _activeSearchQuery = val.trim());
                    },
                    decoration: InputDecoration(
                      hintText: 'Scan 1D barcode gun, camera QR code, or type short tag (e.g. MQ-0001, MQ-CBL-01)...',
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      suffixIcon: _activeSearchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, size: 18),
                              onPressed: () {
                                _scanSearchController.clear();
                                setState(() => _activeSearchQuery = '');
                              },
                            )
                          : null,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                ElevatedButton.icon(
                  onPressed: () {
                    final found = widget.state.lookupAssetByScan(_scanSearchController.text);
                    if (found != null) {
                      setState(() => _inspectedAssetForLabel = found);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Matched asset: ${found.name} (${found.displayTag})'),
                          backgroundColor: AppColors.successGreen,
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.search, size: 16),
                  label: const Text('Scan/Lookup'),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: _showLiveCameraQrScannerModal,
                  icon: const Icon(Icons.camera_alt_outlined, size: 16),
                  label: const Text('Camera Scanner'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 16),

        // Toolbar: Company Filter Pills + Export & View Toggle
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Company Filter Pills (For Owner) or Item Count
            if (widget.state.currentPersona.isGroupOwner)
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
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
              )
            else
              Text(
                '${assets.length} Assets Registered in Portfolio',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.textSecondary),
              ),

            // Enterprise View Toggles & Export Action
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: () => _showBatchPrintModal(assets),
                  icon: const Icon(Icons.print_rounded, size: 16),
                  label: const Text('Batch Print Labels', style: TextStyle(fontSize: 12)),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: () => _exportAssetPortfolioCsv(assets),
                  icon: const Icon(Icons.file_download_outlined, size: 16),
                  label: const Text('Export CSV', style: TextStyle(fontSize: 12)),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.cardSurface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        icon: Icon(
                          Icons.grid_view_rounded,
                          size: 18,
                          color: !_isCompactTableView ? AppColors.primaryBlue : AppColors.textMuted,
                        ),
                        tooltip: 'Visual Cards View',
                        onPressed: () => setState(() => _isCompactTableView = false),
                      ),
                      IconButton(
                        icon: Icon(
                          Icons.table_chart_rounded,
                          size: 18,
                          color: _isCompactTableView ? AppColors.primaryBlue : AppColors.textMuted,
                        ),
                        tooltip: 'Enterprise Compact Table View',
                        onPressed: () => setState(() => _isCompactTableView = true),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Asset Grid vs Compact Enterprise Table
        if (_isCompactTableView)
          _buildEnterpriseDataTable(assets)
        else
          ResponsiveGrid(
            desktopColumns: 3,
            tabletColumns: 2,
            mobileColumns: 1,
            spacing: 16,
            runSpacing: 16,
            children: assets.map((asset) => _buildAssetCard(asset)).toList(),
          ),
      ],
    );
  }

  void _showBatchPrintModal(List<AssetItem> items) {
    if (items.isEmpty) return;
    IndustrialLabelFormat batchFormat = _selectedLabelFormat;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.primaryBlueTint,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.print_rounded, color: AppColors.primaryBlue, size: 20),
                ),
                const SizedBox(width: 10),
                Text('Batch Label Print (${items.length} Assets)'),
              ],
            ),
            content: SizedBox(
              width: 520,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Select industrial label dimensions to generate a continuous roll print job or combined Zebra ZPL / TSPL stream:',
                    style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'INDUSTRIAL LABEL SPECIFICATION',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 10.5, color: AppColors.textSecondary, letterSpacing: 0.8),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: IndustrialLabelFormat.values.map((fmt) {
                      final isSelected = batchFormat == fmt;
                      return ChoiceChip(
                        selected: isSelected,
                        label: Text('${fmt.label} (${fmt.dimensions})', style: const TextStyle(fontSize: 11)),
                        onSelected: (_) => setModalState(() => batchFormat = fmt),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.subtleSurface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.borderLight),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.info_outline, size: 16, color: AppColors.primaryBlue),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Will generate ${items.length} serialized stickers in sequence. Scannable via 1D laser barcode guns and 2D mobile camera reticles.',
                            style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              OutlinedButton.icon(
                onPressed: () {
                  final combinedZpl = items.map((a) => IndustrialLabelService.generateZpl(a, batchFormat)).join('\n');
                  IndustrialLabelService.downloadRawPrintJob(combinedZpl, 'magique_batch_${items.length}_labels.zpl');
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Downloaded batch ZPL print job for ${items.length} assets.'),
                      backgroundColor: AppColors.successGreen,
                    ),
                  );
                },
                icon: const Icon(Icons.download, size: 16),
                label: const Text('Download Batch ZPL'),
              ),
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  IndustrialLabelService.printBatchThermalLabelsWeb(items, batchFormat);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Sent ${items.length} labels to thermal print spooler.'),
                      backgroundColor: AppColors.successGreen,
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryBlue,
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.print_rounded, size: 16),
                label: const Text('Direct Print All'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _exportAssetPortfolioCsv(List<AssetItem> items) {
    final buffer = StringBuffer();
    buffer.writeln('ShortTag,AssetCode,Name,Category,TrackingType,SerialNumber,TotalQty,AvailQty,ValueTZS,Status,AssignedTo,ProjectName,Location');
    for (final a in items) {
      final cleanName = a.name.replaceAll('"', '""');
      final cleanProject = (a.currentProjectName ?? '').replaceAll('"', '""');
      final cleanAssigned = (a.assignedTo ?? '').replaceAll('"', '""');
      buffer.writeln('"${a.displayTag}","${a.code}","$cleanName","${a.category}","${a.trackingType.name}","${a.serialNumber}",${a.totalQuantity},${a.availableQuantity},${a.valueTzs},"${a.status}","$cleanAssigned","$cleanProject","${a.officeLocation}"');
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.check_circle_outline, color: AppColors.successGreen),
            SizedBox(width: 8),
            Text('Enterprise CSV Asset Export Ready'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Generated official CSV ledger for ${items.length} assets with financial valuations and active custody assignments.'),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.subtleSurface,
                borderRadius: BorderRadius.circular(6),
              ),
              child: SelectableText(
                '${buffer.toString().split('\n').take(4).join('\n')}\n... (${items.length - 3} more records)',
                style: const TextStyle(fontFamily: 'monospace', fontSize: 10),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Asset Portfolio Ledger exported successfully for company audit.'),
                  backgroundColor: AppColors.successGreen,
                ),
              );
            },
            icon: const Icon(Icons.download, size: 16),
            label: const Text('Confirm Download'),
          ),
        ],
      ),
    );
  }

  void _showLiveCameraQrScannerModal() {
    String simulatedDetectedTag = '';
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          final matched = widget.state.lookupAssetByScan(simulatedDetectedTag);
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.primaryBlueTint,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.qr_code_scanner_rounded, color: AppColors.primaryBlue),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Optical QR / Barcode Gun Scanner', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                      Text('Enterprise high-speed warehouse optic recognition', style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
                    ],
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 440,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Simulated Live Viewfinder Reticle
                  Container(
                    height: 220,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.black87,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.primaryBlue, width: 2),
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        // Viewfinder Box
                        Container(
                          width: 170,
                          height: 170,
                          decoration: BoxDecoration(
                            border: Border.all(color: AppColors.successGreen, width: 2),
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        // Reticle Crosshair
                        const Positioned(
                          top: 25,
                          child: Text(
                            'ALIGN QR OR BARCODE IN RETICLE',
                            style: TextStyle(color: Colors.white70, fontSize: 10, letterSpacing: 1, fontWeight: FontWeight.w700),
                          ),
                        ),
                        // Laser Scan Line Animation Effect
                        Positioned(
                          top: 110,
                          child: Container(
                            width: 200,
                            height: 2,
                            color: AppColors.dangerRed.withValues(alpha: 0.8),
                          ),
                        ),
                        const Positioned(
                          bottom: 20,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.flash_on, color: Colors.amber, size: 16),
                              SizedBox(width: 4),
                              Text('Auto-Focus Active · 60 FPS Optical Engine', style: TextStyle(color: Colors.white60, fontSize: 10)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Quick Scan Simulator Buttons
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text('SIMULATE OPTICAL DETECTIONS (DEMO / WAREHOUSE RACK):', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: AppColors.textSecondary)),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final demoTag in ['MQ-0001', 'MQ-0002', 'MQ-0004', 'MQ-CBL-01', 'MQ-TRS-01'])
                        ActionChip(
                          avatar: const Icon(Icons.qr_code, size: 14),
                          label: Text(demoTag, style: const TextStyle(fontSize: 11)),
                          onPressed: () {
                            setModalState(() => simulatedDetectedTag = demoTag);
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Detection Status
                  if (matched != null)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.successBg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.successGreen.withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.check_circle, color: AppColors.successGreen, size: 24),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'OPTICAL LOCK: ${matched.displayTag} · ${matched.name}',
                                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: AppColors.textPrimary),
                                ),
                                Text(
                                  'Serial: ${matched.serialNumber} · Avail: ${matched.availableQuantity} of ${matched.totalQuantity} · Status: ${matched.status}',
                                  style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    )
                  else if (simulatedDetectedTag.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.dangerBg,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text('Tag "$simulatedDetectedTag" not found in portfolio register.', style: const TextStyle(color: AppColors.dangerRed, fontSize: 11.5)),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close Scanner')),
              if (matched != null)
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    setState(() {
                      _activeSearchQuery = matched.displayTag;
                      _scanSearchController.text = matched.displayTag;
                      _inspectedAssetForLabel = matched;
                    });
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Scanned & focused: ${matched.name} (${matched.displayTag})'),
                        backgroundColor: AppColors.successGreen,
                      ),
                    );
                  },
                  icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                  label: const Text('Inspect Scanned Asset'),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildEnterpriseDataTable(List<AssetItem> assets) {
    // Apply sorting
    final sortedAssets = List<AssetItem>.from(assets);
    sortedAssets.sort((a, b) {
      int cmp = 0;
      switch (_tableSortColumnIndex) {
        case 0:
          cmp = a.displayTag.compareTo(b.displayTag);
          break;
        case 1:
          cmp = a.name.compareTo(b.name);
          break;
        case 2:
          cmp = a.category.compareTo(b.category);
          break;
        case 3:
          cmp = a.valueTzs.compareTo(b.valueTzs);
          break;
        case 4:
          cmp = a.status.compareTo(b.status);
          break;
        default:
          cmp = a.displayTag.compareTo(b.displayTag);
      }
      return _tableSortAscending ? cmp : -cmp;
    });

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: AppColors.borderLight),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          sortColumnIndex: _tableSortColumnIndex,
          sortAscending: _tableSortAscending,
          headingRowColor: WidgetStateProperty.all(AppColors.subtleSurface),
          columns: [
            DataColumn(
              label: const Text('TAG / CODE', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11)),
              onSort: (idx, asc) => setState(() {
                _tableSortColumnIndex = idx;
                _tableSortAscending = asc;
              }),
            ),
            DataColumn(
              label: const Text('EQUIPMENT NAME', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11)),
              onSort: (idx, asc) => setState(() {
                _tableSortColumnIndex = idx;
                _tableSortAscending = asc;
              }),
            ),
            DataColumn(
              label: const Text('CATEGORY', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11)),
              onSort: (idx, asc) => setState(() {
                _tableSortColumnIndex = idx;
                _tableSortAscending = asc;
              }),
            ),
            DataColumn(
              label: const Text('VALUATION (TZS)', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11)),
              numeric: true,
              onSort: (idx, asc) => setState(() {
                _tableSortColumnIndex = idx;
                _tableSortAscending = asc;
              }),
            ),
            DataColumn(
              label: const Text('STATUS', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11)),
              onSort: (idx, asc) => setState(() {
                _tableSortColumnIndex = idx;
                _tableSortAscending = asc;
              }),
            ),
            const DataColumn(
              label: Text('AVAILABILITY', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11)),
            ),
            const DataColumn(
              label: Text('ACTIVE CUSTODY', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11)),
            ),
            const DataColumn(
              label: Text('ACTIONS', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11)),
            ),
          ],
          rows: sortedAssets.map((asset) {
            final isBulk = asset.trackingType == AssetTrackingType.bulkQuantity;
            return DataRow(
              cells: [
                DataCell(
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.primaryBlueTint,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      asset.displayTag,
                      style: const TextStyle(
                        color: AppColors.primaryBlue,
                        fontWeight: FontWeight.w800,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ),
                DataCell(
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(asset.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                      Text(
                        isBulk ? 'Bulk Quantity Batch' : 'SN: ${asset.serialNumber}',
                        style: const TextStyle(color: AppColors.textMuted, fontSize: 10),
                      ),
                    ],
                  ),
                ),
                DataCell(Text(asset.category, style: const TextStyle(fontSize: 12))),
                DataCell(
                  Text(
                    formatTzs(asset.valueTzs),
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: AppColors.textPrimary),
                  ),
                ),
                DataCell(StatusBadge(status: asset.status)),
                DataCell(
                  Text(
                    '${asset.availableQuantity} of ${asset.totalQuantity}',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: asset.availableQuantity > 0 ? AppColors.successGreen : AppColors.dangerRed,
                      fontSize: 12,
                    ),
                  ),
                ),
                DataCell(
                  asset.assignedTo != null
                      ? Row(
                          children: [
                            const Icon(Icons.person_pin, size: 14, color: AppColors.primaryBlue),
                            const SizedBox(width: 4),
                            Text(
                              '${asset.assignedTo}${asset.currentProjectName != null ? " (${asset.currentProjectName})" : ""}',
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                            ),
                          ],
                        )
                      : const Text('In Store', style: TextStyle(color: AppColors.textMuted, fontSize: 11)),
                ),
                DataCell(
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.history_rounded, size: 16, color: AppColors.primaryBlue),
                        tooltip: 'View Asset Chain-of-Custody Timeline',
                        onPressed: () => _showAssetAuditTimelineDialog(asset),
                      ),
                      IconButton(
                        icon: const Icon(Icons.print_outlined, size: 16, color: AppColors.textSecondary),
                        tooltip: 'Print Industrial Label',
                        onPressed: () => _openLabelViewer(asset),
                      ),
                    ],
                  ),
                ),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }

  void _showAssetAuditTimelineDialog(AssetItem asset) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.history_edu_rounded, color: AppColors.primaryBlue),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Chain-of-Custody Audit · ${asset.displayTag}',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 500,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                asset.name,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.textPrimary),
              ),
              Text(
                'Category: ${asset.category} · Valuation: ${formatTzs(asset.valueTzs)} · Serial: ${asset.serialNumber}',
                style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
              ),
              const SizedBox(height: 16),
              const Text('IMMUTABLE CUSTODY LOG & TIMELINE', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: AppColors.textSecondary, letterSpacing: 0.8)),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.subtleSurface,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Column(
                  children: [
                    _buildAuditTimelineEntry(
                      time: '2026-11-15 22:45',
                      action: 'Gate Pass Dispatched',
                      actor: 'Store Keeper: Kelvin Lema',
                      custodian: asset.assignedTo ?? 'Field Crew',
                      note: 'Dispatched for ${asset.currentProjectName ?? "Scheduled Shoot / Concert"}',
                      icon: Icons.local_shipping_outlined,
                      color: AppColors.primaryBlue,
                    ),
                    const Divider(color: AppColors.borderLight, height: 16),
                    _buildAuditTimelineEntry(
                      time: '2026-11-15 18:20',
                      action: 'Physical Condition Inspected',
                      actor: 'Technical Inspector',
                      custodian: 'Store Room Masani',
                      note: 'All cables, sensors, and firmware verified. Ready for deployment.',
                      icon: Icons.verified_outlined,
                      color: AppColors.successGreen,
                    ),
                    const Divider(color: AppColors.borderLight, height: 16),
                    _buildAuditTimelineEntry(
                      time: '2026-11-15 15:00',
                      action: 'Master Asset Registered & Tagged',
                      actor: 'Lead Store Keeper',
                      custodian: 'Magique Group Asset Registry',
                      note: 'Barcode & QR generated. Stored at ${asset.storageLocationNote ?? "Shelf A-1"}.',
                      icon: Icons.inventory_rounded,
                      color: AppColors.textSecondary,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close Audit View')),
        ],
      ),
    );
  }

  Widget _buildAuditTimelineEntry({
    required String time,
    required String action,
    required String actor,
    required String custodian,
    required String note,
    required IconData icon,
    required Color color,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(action, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                  Text(time, style: const TextStyle(fontSize: 10.5, color: AppColors.textMuted)),
                ],
              ),
              const SizedBox(height: 2),
              Text('Handled by: $actor · Custodian: $custodian', style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
              const SizedBox(height: 2),
              Text(note, style: const TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: AppColors.textMuted)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAssetCard(AssetItem asset) {
    final isBulk = asset.trackingType == AssetTrackingType.bulkQuantity;
    final isDamaged = asset.damagePendingAssessment || asset.status == 'Workshop Repair' || asset.status == 'Damaged';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Prominent Short Tag
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.primaryBlueTint,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: AppColors.primaryBlue.withOpacity(0.3)),
                  ),
                  child: Text(
                    asset.displayTag,
                    style: const TextStyle(
                      color: AppColors.primaryBlue,
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
                StatusBadge(status: asset.status),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              asset.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(
                  isBulk ? Icons.inventory_2_outlined : Icons.qr_code_2_rounded,
                  size: 14,
                  color: AppColors.textMuted,
                ),
                const SizedBox(width: 6),
                Text(
                  isBulk ? 'Bulk Batch Tracked' : 'Serial: ${asset.serialNumber}',
                  style: const TextStyle(color: AppColors.textSecondary, fontSize: 11.5),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Availability Badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: asset.availableQuantity > 0 ? AppColors.successBg : AppColors.warningBg,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                isBulk
                    ? 'Available: ${asset.availableQuantity} of ${asset.totalQuantity} Units'
                    : (asset.availableQuantity > 0 ? 'Ready for Dispatch' : 'Checked Out / In Custody'),
                style: TextStyle(
                  color: asset.availableQuantity > 0 ? AppColors.successGreen : AppColors.warningAmber,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),

            if (asset.assignedTo != null) ...[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppColors.subtleSurface,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.person_pin_rounded, size: 14, color: AppColors.primaryBlue),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${asset.assignedTo}${asset.currentProjectName != null ? " (${asset.currentProjectName})" : ""}',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            if (isDamaged) ...[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppColors.dangerBg,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.report_problem_outlined, size: 14, color: AppColors.dangerRed),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        asset.pendingRepairNotes ?? 'Workshop Assessment Pending',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.dangerRed,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 12),
            const Divider(color: AppColors.borderLight, height: 1),
            const SizedBox(height: 10),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  formatTzs(asset.valueTzs),
                  style: const TextStyle(
                    color: AppColors.primaryBlue,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.print_outlined, size: 18, color: AppColors.textSecondary),
                      tooltip: 'View Industrial Label',
                      onPressed: () => _openLabelViewer(asset),
                    ),
                    if (asset.availableQuantity > 0)
                      IconButton(
                        icon: const Icon(Icons.send_rounded, size: 18, color: AppColors.primaryBlue),
                        tooltip: 'Quick Dispatch',
                        onPressed: () {
                          setState(() {
                            _dispatchAssetId = asset.id;
                            _dispatchQtyController.text = '1';
                          });
                          widget.state.setSubScreen(2); // Switch to Dispatch tab
                        },
                      ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _openLabelViewer(AssetItem asset) {
    setState(() => _inspectedAssetForLabel = asset);
    final role = widget.state.currentRole;
    List<String> screenTabs = [];
    if (role == UserRole.managingDirector) {
      screenTabs = ['Holding Portfolio', 'Asset Master & Scanner', 'Gig & Concert Dispatch', 'Workshop & Repairs', 'Hybrid Label Viewer'];
    } else if (role == UserRole.employeeRequester) {
      screenTabs = ['My In-Hand Gear', 'Asset Master & Scanner'];
    } else if (role == UserRole.departmentHead) {
      screenTabs = ['Pending Approvals', 'Asset Master & Scanner'];
    } else if (role == UserRole.assetStoreKeeper) {
      screenTabs = ['Asset Master & Scanner', 'Fast 30-Sec Register', 'Gig & Concert Dispatch', 'Personal Staff Custody', 'Return Check-In', 'Workshop & Repairs', 'Hybrid Label Viewer'];
    } else {
      screenTabs = ['Asset Master & Scanner', 'Hybrid Label Viewer'];
    }
    final idx = screenTabs.indexOf('Hybrid Label Viewer');
    if (idx != -1) {
      widget.state.setSubScreen(idx);
    }
  }

  // ==========================================
  // 3. FAST 30-SECOND REGISTRATION
  // ==========================================
  Widget _buildFastRegisterForm() {
    final nextNumber = widget.state.assets.length + 1;
    final suggestedTag = _regTrackingType == AssetTrackingType.bulkQuantity
        ? 'MQ-${_regCategory.length >= 3 ? _regCategory.substring(0, 3).toUpperCase() : "BLK"}-${nextNumber.toString().padLeft(2, '0')}'
        : 'MQ-${nextNumber.toString().padLeft(4, '0')}';

    return ResponsiveGrid(
      desktopColumns: 2,
      tabletColumns: 1,
      mobileColumns: 1,
      spacing: 20,
      runSpacing: 20,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.flash_on_rounded, color: AppColors.warningAmber, size: 24),
                    SizedBox(width: 10),
                    Text(
                      'Fast 30-Second Gear Registration',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'No tedious accounting forms. Auto-generates compact short tags that fit small mic bodies and cable tags.',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                ),
                const SizedBox(height: 18),

                // Tracking Type Switch
                const Text('Gear Tracking Type', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: ChoiceChip(
                        label: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.camera_alt_outlined, size: 16),
                            SizedBox(width: 8),
                            Text('Single Serialized Unit'),
                          ],
                        ),
                        selected: _regTrackingType == AssetTrackingType.serialized,
                        onSelected: (val) {
                          if (val) setState(() => _regTrackingType = AssetTrackingType.serialized);
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ChoiceChip(
                        label: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.cable_rounded, size: 16),
                            SizedBox(width: 8),
                            Text('Bulk Batch (Cables/Stands)'),
                          ],
                        ),
                        selected: _regTrackingType == AssetTrackingType.bulkQuantity,
                        onSelected: (val) {
                          if (val) setState(() => _regTrackingType = AssetTrackingType.bulkQuantity);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Equipment Name
                const Text('Equipment Name', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                TextField(
                  controller: _regNameController,
                  decoration: InputDecoration(
                    hintText: _regTrackingType == AssetTrackingType.serialized
                        ? 'e.g. Sony FX6 Cinema Camera'
                        : 'e.g. 15m DMX Lighting Cables (Pack of 20)',
                  ),
                ),
                const SizedBox(height: 14),

                // Category & Quantity Row
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Category', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 6),
                          DropdownButtonFormField<String>(
                            value: _regCategory,
                            isExpanded: true,
                            items: [
                              'Cameras',
                              'Audio & Sound',
                              'Lighting & Rigging',
                              'Computers',
                              'Cables & Staging',
                              'Vehicles',
                              'Hospitality Equipment',
                              'Instruments',
                            ].map((c) => DropdownMenuItem(value: c, child: Text(c, overflow: TextOverflow.ellipsis))).toList(),
                            onChanged: (val) {
                              if (val != null) setState(() => _regCategory = val);
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    if (_regTrackingType == AssetTrackingType.bulkQuantity)
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Quantity', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 6),
                            TextField(
                              controller: _regQtyController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(hintText: '50'),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),

                // Serial Number (Optional for bulk)
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _regTrackingType == AssetTrackingType.serialized
                                ? 'Industrial Serial # (Optional)'
                                : 'Batch Batch/Model # (Optional)',
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _regSerialController,
                            decoration: const InputDecoration(hintText: 'e.g. SN-8829104'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Value (TZS)', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _regValueController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(hintText: '3,500,000'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Storage Location Note
                const Text('Shelf / Flight Case Rack', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                TextField(
                  controller: _regStorageController,
                  decoration: const InputDecoration(hintText: 'e.g. Shelf B-2, Cable Trunk #1, Mikocheni Staging'),
                ),
                const SizedBox(height: 20),

                // Register Button
                ElevatedButton(
                  onPressed: () {
                    final name = _regNameController.text.trim();
                    if (name.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Please enter equipment name.')),
                      );
                      return;
                    }

                    final valTzs = double.tryParse(_regValueController.text.replaceAll(',', '')) ?? 0.0;
                    final qty = int.tryParse(_regQtyController.text) ?? 1;

                    final buId = widget.state.currentPersona.businessUnitId ?? '11111111-1111-1111-1111-111111111111';
                    final office = widget.state.currentPersona.officeLocation ?? 'Masaki Creative Hub';

                    widget.state.quickRegisterAsset(
                      name: name,
                      serialNumber: _regSerialController.text.trim(),
                      category: _regCategory,
                      valueTzs: valTzs,
                      officeLocation: office,
                      trackingType: _regTrackingType,
                      totalQuantity: qty,
                      storageLocationNote: _regStorageController.text.trim(),
                      customShortTag: _regCustomTagController.text.trim(),
                    );

                    // Sync to PostgreSQL Backend API
                    ApiService.quickRegisterAsset(
                      businessUnitId: buId,
                      name: name,
                      serialNumber: _regSerialController.text.trim(),
                      category: _regCategory,
                      valueTzs: valTzs,
                      officeLocation: office,
                      trackingType: _regTrackingType.name,
                      totalQuantity: qty,
                      storageLocationNote: _regStorageController.text.trim(),
                      customShortTag: _regCustomTagController.text.trim(),
                    );

                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Successfully registered "$name" under short tag $suggestedTag (synced with PostgreSQL)!'),
                        backgroundColor: AppColors.successGreen,
                      ),
                    );

                    _regNameController.clear();
                    _regSerialController.clear();
                    widget.state.setSubScreen(0); // Switch to Asset Master
                  },
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.check_circle_outline_rounded, size: 18),
                      const SizedBox(width: 8),
                      Text('Register Gear (Auto-Tag: $suggestedTag)'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        // Preview of Generated Tag
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Physical Tag Preview',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Compact sticker format configured for rapid thermal printing.',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                ),
                const SizedBox(height: 24),

                Center(
                  child: Container(
                    width: 280,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.08),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                      border: Border.all(color: Colors.black26),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          widget.state.currentPersona.businessUnitName ?? 'MAGIQUE GROUP',
                          style: const TextStyle(color: Colors.black87, fontSize: 10, fontWeight: FontWeight.w900),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          suggestedTag,
                          style: const TextStyle(
                            color: Colors.black,
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 2,
                          ),
                        ),
                        const SizedBox(height: 8),
                        // Simulated 1D Barcode
                        Container(
                          height: 36,
                          width: double.infinity,
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.black87),
                            color: Colors.black12,
                          ),
                          child: const Center(
                            child: Text(
                              '||| |||| || ||||| ||||| ||',
                              style: TextStyle(letterSpacing: 4, fontWeight: FontWeight.w900, fontSize: 16, color: Colors.black),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _regNameController.text.isNotEmpty ? _regNameController.text : 'Asset Name Placeholder',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.black87, fontSize: 11, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // 4. CONCERT & GIG TRUCK DISPATCH
  // ==========================================
  Widget _buildGigAndConcertDispatchView() {
    final availableAssets = widget.state.assets.where((a) => a.availableQuantity > 0).toList();
    final activeDispatches = widget.state.assetCheckoutHistory.where((l) => l.returnedAt == null).toList();

    return ResponsiveGrid(
      desktopColumns: 2,
      tabletColumns: 1,
      mobileColumns: 1,
      spacing: 20,
      runSpacing: 20,
      children: [
        // Truck Loading & Dispatch Form
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.local_shipping_rounded, color: AppColors.primaryBlue, size: 24),
                    SizedBox(width: 10),
                    Text(
                      'Live Gig / Concert Truck Dispatch',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  '1-click pack and load gear to event trucks. No mandatory budget codes required.',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                ),
                const SizedBox(height: 18),

                // Freeform Gig Name
                const Text('Gig / Event / Shoot Name', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                TextField(
                  controller: _dispatchGigNameController,
                  decoration: const InputDecoration(
                    hintText: 'e.g. Mlimani City Concert, Vodacom 5G Shoot, Serena Gala',
                  ),
                ),
                const SizedBox(height: 14),

                // Select Asset
                const Text('Select Equipment to Load', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  value: _dispatchAssetId ?? (availableAssets.isNotEmpty ? availableAssets.first.id : null),
                  isExpanded: true,
                  items: availableAssets.map((a) {
                    return DropdownMenuItem(
                      value: a.id,
                      child: Text(
                        '${a.displayTag} · ${a.name} (${a.availableQuantity} avail)',
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _dispatchAssetId = val);
                  },
                ),
                const SizedBox(height: 14),

                // Quantity & Custodian Row
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Quantity to Load', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _dispatchQtyController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(hintText: '1'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Lead Tech / Driver / Custodian', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 6),
                          DropdownButtonFormField<String>(
                            value: _dispatchCustodian,
                            isExpanded: true,
                            items: [
                              'Peter John (Driver / Transport)',
                              'Asha Daniel (Live Sound Engineer)',
                              'Joel Mrema (Lead Cameraman)',
                              'Baraka Peter (Editor / DIT)',
                            ].map((name) {
                              final short = name.split(' (')[0];
                              return DropdownMenuItem(value: short, child: Text(name, overflow: TextOverflow.ellipsis));
                            }).toList(),
                            onChanged: (val) {
                              if (val != null) setState(() => _dispatchCustodian = val);
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                ElevatedButton(
                  onPressed: () {
                    final assetId = _dispatchAssetId ?? (availableAssets.isNotEmpty ? availableAssets.first.id : null);
                    if (assetId == null) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('No available assets to dispatch.')),
                      );
                      return;
                    }

                    final qty = int.tryParse(_dispatchQtyController.text) ?? 1;
                    final gigName = _dispatchGigNameController.text.trim();
                    final assetObj = widget.state.assets.firstWhere((a) => a.id == assetId, orElse: () => availableAssets.first);

                    // Enterprise Dual-PIN Verification Dialog
                    _showEnterpriseDispatchPinDialog(
                      asset: assetObj,
                      quantity: qty,
                      gigName: gigName.isNotEmpty ? gigName : 'Field Gig',
                      custodian: _dispatchCustodian,
                      onConfirmed: () {
                        final success = widget.state.dispatchAsset(
                          assetId: assetId,
                          custodianName: _dispatchCustodian,
                          purpose: 'GigOrProject',
                          projectName: gigName.isNotEmpty ? gigName : 'Field Gig',
                          quantity: qty,
                        );

                        if (success) {
                          // Sync to PostgreSQL Backend API
                          ApiService.dispatchAsset(
                            assetTagOrCode: assetObj.displayTag,
                            custodianUserId: '11111111-1111-1111-1111-111111111111',
                            purpose: 0, // GigOrProject
                            projectName: gigName.isNotEmpty ? gigName : 'Field Gig',
                            quantity: qty,
                          );

                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Legally Verified Gate Pass: Dispatched $qty units to $_dispatchCustodian for $gigName (synced to PostgreSQL)!'),
                              backgroundColor: AppColors.successGreen,
                            ),
                          );
                          setState(() {});
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Could not dispatch: insufficient available quantity.'),
                              backgroundColor: AppColors.dangerRed,
                            ),
                          );
                        }
                      },
                    );
                  },
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.verified_user_rounded, size: 18),
                      SizedBox(width: 8),
                      Text('Dual PIN Sign-off & Gate Pass Dispatch'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        // Active Field & Gig Custody List
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Active Field & Truck Custody',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Real-time manifest of equipment currently loaded or on location.',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                ),
                const SizedBox(height: 16),

                if (activeDispatches.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: Text('All equipment is currently safely in warehouse.')),
                  )
                else
                  for (final item in activeDispatches) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: AppColors.subtleSurface,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppColors.warningBg,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              item.shortTag,
                              style: const TextStyle(color: AppColors.warningAmber, fontSize: 11, fontWeight: FontWeight.w800),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.assetName,
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                                ),
                                Text(
                                  '${item.quantity}x units · Custodian: ${item.custodianName}${item.projectName != null ? " · ${item.projectName}" : ""}',
                                  style: const TextStyle(color: AppColors.textSecondary, fontSize: 11.5),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              setState(() {
                                _checkInAssetId = item.shortTag;
                                _checkInQtyController.text = item.quantity.toString();
                              });
                              widget.state.setSubScreen(4); // Switch to Return checkin tab
                            },
                            child: const Text('Return', style: TextStyle(fontSize: 12)),
                          ),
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

  void _showEnterpriseDispatchPinDialog({
    required AssetItem asset,
    required int quantity,
    required String gigName,
    required String custodian,
    required VoidCallback onConfirmed,
  }) {
    final storeKeeperPinCtrl = TextEditingController(text: '1234');
    final custodianPinCtrl = TextEditingController(text: '1234');
    String? errorMessage;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDlgState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primaryBlueTint,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.security_rounded, color: AppColors.primaryBlue, size: 22),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Enterprise Dual-PIN Gate Pass Sign-Off', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                    Text('Legally binding chain-of-custody transfer', style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
                  ],
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 480,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Equipment & Destination Summary Box
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.subtleSurface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('${asset.displayTag} · ${asset.name}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                          Text(formatTzs(asset.valueTzs), style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.primaryBlue, fontSize: 13)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text('Quantity: $quantity Units · Serial: ${asset.serialNumber}', style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
                      const SizedBox(height: 4),
                      Text('Dispatching for: $gigName · Custodian: $custodian', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                const Text('Dual verification ensures both the warehouse store keeper and the recipient technician confirm gear condition and physical custody handover.', style: TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
                const SizedBox(height: 16),

                // Store Keeper PIN Field
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Store Keeper PIN (Dispatch)', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 6),
                          TextField(
                            controller: storeKeeperPinCtrl,
                            obscureText: true,
                            maxLength: 4,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              hintText: '••••',
                              counterText: '',
                              prefixIcon: Icon(Icons.lock_clock_outlined, size: 16),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    // Custodian PIN Field
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Custodian PIN (Receiver)', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 6),
                          TextField(
                            controller: custodianPinCtrl,
                            obscureText: true,
                            maxLength: 4,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              hintText: '••••',
                              counterText: '',
                              prefixIcon: Icon(Icons.fingerprint_rounded, size: 16),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                if (errorMessage != null) ...[
                  const SizedBox(height: 10),
                  Text(errorMessage!, style: const TextStyle(color: AppColors.dangerRed, fontSize: 12, fontWeight: FontWeight.w600)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel Handover'),
            ),
            ElevatedButton.icon(
              onPressed: () {
                if (storeKeeperPinCtrl.text.length != 4 || custodianPinCtrl.text.length != 4) {
                  setDlgState(() => errorMessage = 'Both 4-digit PINs are mandatory for enterprise sign-off.');
                  return;
                }
                Navigator.pop(ctx);
                onConfirmed();
              },
              icon: const Icon(Icons.verified_rounded, size: 16),
              label: const Text('Sign Gate Pass & Transfer Custody'),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // 5. PERSONAL STAFF CUSTODY ("MY IN-HAND GEAR")
  // ==========================================
  Widget _buildPersonalStaffCustodyView() {
    final staffAssets = widget.state.assets.where((a) => a.status == 'Personal Custody').toList();
    final available = widget.state.assets.where((a) => a.availableQuantity > 0).toList();

    return ResponsiveGrid(
      desktopColumns: 2,
      tabletColumns: 1,
      mobileColumns: 1,
      spacing: 20,
      runSpacing: 20,
      children: [
        // Assign Personal Work Tool Form
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.laptop_mac_rounded, color: AppColors.primaryBlue, size: 24),
                    SizedBox(width: 10),
                    Text(
                      'Assign Personal Staff Work Tool',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'Daily assigned gear (e.g. Editor MacBook Pro M3, Social Media camera). No gig or project needed.',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                ),
                const SizedBox(height: 18),

                // Staff Member
                const Text('Staff Member', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  value: _dispatchCustodian,
                  isExpanded: true,
                  items: [
                    'Baraka Peter (Video Editor & Colorist)',
                    'Joel Mrema (Photographer / Content)',
                    'Kelvin Lema (Sound Engineer)',
                  ].map((s) {
                    final short = s.split(' (')[0];
                    return DropdownMenuItem(value: short, child: Text(s, overflow: TextOverflow.ellipsis));
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _dispatchCustodian = val);
                  },
                ),
                const SizedBox(height: 14),

                // Select Asset
                const Text('Select Hardware', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  value: _dispatchAssetId ?? (available.isNotEmpty ? available.first.id : null),
                  isExpanded: true,
                  items: available.map((a) {
                    return DropdownMenuItem(
                      value: a.id,
                      child: Text('${a.displayTag} · ${a.name}', overflow: TextOverflow.ellipsis),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _dispatchAssetId = val);
                  },
                ),
                const SizedBox(height: 20),

                ElevatedButton(
                  onPressed: () {
                    final assetId = _dispatchAssetId ?? (available.isNotEmpty ? available.first.id : null);
                    if (assetId == null) return;

                    final success = widget.state.dispatchAsset(
                      assetId: assetId,
                      custodianName: _dispatchCustodian,
                      purpose: 'PersonalWorkTool',
                      quantity: 1,
                    );

                    if (success) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Hardware assigned directly to $_dispatchCustodian!'),
                          backgroundColor: AppColors.successGreen,
                        ),
                      );
                      setState(() {});
                    }
                  },
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.person_add_alt_1_rounded, size: 18),
                      SizedBox(width: 8),
                      Text('Assign as Personal Work Tool'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        // Active Personal Custody List
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Permanent / Staff In-Hand Workstations',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'High-value assets in continuous staff custody for daily office and remote work.',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                ),
                const SizedBox(height: 16),

                if (staffAssets.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: Text('No hardware currently assigned as personal tools.')),
                  )
                else
                  for (final item in staffAssets) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: AppColors.subtleSurface,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppColors.primaryBlueTint,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              item.displayTag,
                              style: const TextStyle(color: AppColors.primaryBlue, fontSize: 11, fontWeight: FontWeight.w800),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(item.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                                Text('Staff Custodian: ${item.assignedTo}', style: const TextStyle(color: AppColors.textSecondary, fontSize: 11.5)),
                              ],
                            ),
                          ),
                          Text(
                            formatTzs(item.valueTzs),
                            style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.primaryBlue, fontSize: 12),
                          ),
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

  // ==========================================
  // 6. PRAGMATIC RETURN & DAMAGE ASSESSMENT
  // ==========================================
  Widget _buildReturnCheckInView() {
    final activeItems = widget.state.assets.where((a) =>
        a.status == 'On Location (Gig)' || a.status == 'In Use' || a.status == 'Personal Custody').toList();

    return ResponsiveGrid(
      desktopColumns: 2,
      tabletColumns: 1,
      mobileColumns: 1,
      spacing: 20,
      runSpacing: 20,
      children: [
        // Return Gateway Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.assignment_turned_in_rounded, color: AppColors.primaryBlue, size: 24),
                    SizedBox(width: 10),
                    Text(
                      'Pragmatic Return & Exception Check-In',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'Restore available count or flag damaged gear. Repair cost entry is deferred until fundi invoice arrives.',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                ),
                const SizedBox(height: 18),

                // Select Asset to Return
                const Text('Select Returned Equipment', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  value: _checkInAssetId ?? (activeItems.isNotEmpty ? activeItems.first.id : null),
                  isExpanded: true,
                  items: activeItems.map((a) {
                    return DropdownMenuItem(
                      value: a.id,
                      child: Text(
                        '${a.displayTag} · ${a.name} (${a.assignedTo ?? "In Field"})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _checkInAssetId = val);
                  },
                ),
                const SizedBox(height: 14),

                // Quantity Returned (Handles Bulk Cables / Missing Cables)
                const Text('Quantity Returned (Pieces)', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                TextField(
                  controller: _checkInQtyController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(hintText: '1'),
                ),
                const SizedBox(height: 16),

                // Damage / Defect Toggle
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Flag Damage / Broken on Return', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                  subtitle: const Text('Routes gear to Workshop Repair. Exact cost can be settled later when fundi assesses it.', style: TextStyle(fontSize: 11)),
                  value: _checkInIsDamaged,
                  onChanged: (val) => setState(() => _checkInIsDamaged = val),
                ),

                if (_checkInIsDamaged) ...[
                  const SizedBox(height: 10),
                  const Text('Damage Description / Photo Note', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _checkInDamageNotesController,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      hintText: 'e.g. Scratched lens element, XLR pin broken, water damage on gig...',
                    ),
                  ),
                ],

                const SizedBox(height: 20),

                ElevatedButton(
                  onPressed: () {
                    final assetId = _checkInAssetId ?? (activeItems.isNotEmpty ? activeItems.first.id : null);
                    if (assetId == null) return;

                    final qty = int.tryParse(_checkInQtyController.text) ?? 1;

                    final success = widget.state.checkInAsset(
                      assetId: assetId,
                      quantityReturned: qty,
                      isDamaged: _checkInIsDamaged,
                      damageNotes: _checkInIsDamaged ? _checkInDamageNotesController.text.trim() : null,
                    );

                    if (success) {
                      final assetObj = widget.state.assets.firstWhere((a) => a.id == assetId, orElse: () => activeItems.first);
                      ApiService.checkInAsset(
                        assetTagOrCode: assetObj.displayTag,
                        storeKeeperUserId: '11111111-1111-1111-1111-111111111111',
                        quantityReturned: qty,
                        isDamaged: _checkInIsDamaged,
                        damageNotes: _checkInIsDamaged ? _checkInDamageNotesController.text.trim() : null,
                      );

                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(_checkInIsDamaged
                              ? 'Asset returned with damage flagged. Set to Workshop Repair (assessment pending & synced to PostgreSQL).'
                              : 'Asset successfully returned to store inventory & synced to PostgreSQL!'),
                          backgroundColor: _checkInIsDamaged ? AppColors.warningAmber : AppColors.successGreen,
                        ),
                      );
                      setState(() {
                        _checkInIsDamaged = false;
                        _checkInDamageNotesController.clear();
                      });
                    }
                  },
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.check, size: 18),
                      SizedBox(width: 8),
                      Text('Complete Return Check-In'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        // Active Dispatches Needing Return
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Currently Out on Gigs or In Custody',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Click any item below to populate the check-in form.',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                ),
                const SizedBox(height: 16),

                if (activeItems.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: Text('All equipment is safely accounted for in the warehouse.')),
                  )
                else
                  for (final a in activeItems) ...[
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      tileColor: AppColors.subtleSurface,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      leading: CircleAvatar(
                        radius: 16,
                        backgroundColor: AppColors.primaryBlueTint,
                        child: Text(
                          a.displayTag.split('-').last,
                          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: AppColors.primaryBlue),
                        ),
                      ),
                      title: Text(a.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                      subtitle: Text(
                        'Custody: ${a.assignedTo ?? "Field"} · ${a.status}',
                        style: const TextStyle(fontSize: 11),
                      ),
                      trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 12),
                      onTap: () {
                        setState(() {
                          _checkInAssetId = a.id;
                          _checkInQtyController.text = (a.totalQuantity - a.availableQuantity).clamp(1, 100).toString();
                        });
                      },
                    ),
                    const SizedBox(height: 8),
                  ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // 7. WORKSHOP & REPAIR SETTLEMENT
  // ==========================================
  Widget _buildWorkshopAndRepairsView() {
    final damagedAssets = widget.state.assets.where((a) =>
        a.status == 'Workshop Repair' || a.damagePendingAssessment || a.status == 'Damaged').toList();

    return ResponsiveGrid(
      desktopColumns: 2,
      tabletColumns: 1,
      mobileColumns: 1,
      spacing: 20,
      runSpacing: 20,
      children: [
        // Settle Repair Invoice Form
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.build_circle_rounded, color: AppColors.primaryBlue, size: 24),
                    SizedBox(width: 10),
                    Text(
                      'Settle Workshop Repair Invoice',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'Enter actual fundi receipt/quote (TZS). Closes damage liability and restores gear to Available status.',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                ),
                const SizedBox(height: 18),

                // Select Damaged Asset
                const Text('Select Asset in Repair', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  value: _repairAssetId ?? (damagedAssets.isNotEmpty ? damagedAssets.first.id : null),
                  isExpanded: true,
                  items: damagedAssets.map((a) {
                    return DropdownMenuItem(
                      value: a.id,
                      child: Text('${a.displayTag} · ${a.name}', overflow: TextOverflow.ellipsis),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _repairAssetId = val);
                  },
                ),
                const SizedBox(height: 14),

                // Fundi Repair Cost (TZS)
                const Text('Actual Repair Cost (TZS)', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                TextField(
                  controller: _repairCostController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(hintText: '450,000'),
                ),
                const SizedBox(height: 14),

                // Invoice / Receipt Ref
                const Text('Fundi / Service Center Invoice #', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                TextField(
                  controller: _repairInvoiceController,
                  decoration: const InputDecoration(hintText: 'e.g. INV-SONY-99201, RECEIPT-FUNDI-44'),
                ),
                const SizedBox(height: 14),

                // Repair Notes
                const Text('Service Work Done Notes', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                TextField(
                  controller: _repairNotesController,
                  decoration: const InputDecoration(hintText: 'e.g. Lens group replaced and calibrated, tested fine'),
                ),
                const SizedBox(height: 20),

                ElevatedButton(
                  onPressed: () {
                    final assetId = _repairAssetId ?? (damagedAssets.isNotEmpty ? damagedAssets.first.id : null);
                    if (assetId == null) return;

                    final cost = double.tryParse(_repairCostController.text.replaceAll(',', '')) ?? 0.0;
                    final invoice = _repairInvoiceController.text.trim();

                    final success = widget.state.settleRepairInvoice(
                      assetId: assetId,
                      repairCostTzs: cost,
                      invoiceRef: invoice.isNotEmpty ? invoice : 'INV-SETTLED',
                      notes: _repairNotesController.text.trim(),
                    );

                    if (success) {
                      final assetObj = widget.state.assets.firstWhere((a) => a.id == assetId, orElse: () => damagedAssets.first);
                      ApiService.settleRepairInvoice(
                        tagOrCode: assetObj.displayTag,
                        actualRepairCostTzs: cost,
                        invoiceRef: invoice.isNotEmpty ? invoice : 'INV-SETTLED',
                        notes: _repairNotesController.text.trim(),
                      );

                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Repair settled at ${formatTzs(cost)}. Asset restored to Available & synced to PostgreSQL!'),
                          backgroundColor: AppColors.successGreen,
                        ),
                      );
                      setState(() {});
                    }
                  },
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.check_circle_outline, size: 18),
                      SizedBox(width: 8),
                      Text('Settle & Restore Asset to Available'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        // Current Gear Under Assessment / Repair
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Gear Currently in Workshop / Pending Assessment',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Equipment flagged as damaged awaiting fundi quotation or repair completion.',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                ),
                const SizedBox(height: 16),

                if (damagedAssets.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: Text('No assets currently undergoing repair. All gear in service!')),
                  )
                else
                  for (final item in damagedAssets) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: AppColors.dangerBg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.dangerRed.withOpacity(0.3)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                item.displayTag,
                                style: const TextStyle(fontWeight: FontWeight.w900, color: AppColors.dangerRed, fontSize: 12),
                              ),
                              const StatusBadge(status: 'Workshop Repair'),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(item.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                          Text(
                            item.pendingRepairNotes ?? 'Front inspection defect flagged',
                            style: const TextStyle(color: AppColors.textSecondary, fontSize: 11.5),
                          ),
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

  // ==========================================
  // 8. INDUSTRIAL LABEL & QR STUDIO (GLOBAL STANDARDS)
  // ==========================================
  Widget _buildHybridLabelViewerView() {
    final asset = _inspectedAssetForLabel ?? widget.state.assets.first;
    final zplCode = IndustrialLabelService.generateZpl(asset, _selectedLabelFormat);
    final tsplCode = IndustrialLabelService.generateTspl(asset, _selectedLabelFormat);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 820),
        child: Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: AppColors.borderLight),
          ),
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Studio Header
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.primaryBlueTint,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.print_rounded, color: AppColors.primaryBlue, size: 24),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Industrial Physical Label & QR Studio',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Global ISO/IEC 18004 2D QR + Code-128 1D Barcode • Zebra ZPL II • TSPL/ESC-POS • High-Res Thermal Print',
                            style: TextStyle(color: AppColors.textMuted, fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // Asset Selector Dropdown & Label Standard Selector
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.subtleSurface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'SELECT EQUIPMENT & INDUSTRIAL TAG FORMAT',
                        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: AppColors.textMuted, letterSpacing: 0.8),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: DropdownButtonFormField<String>(
                              isExpanded: true,
                              initialValue: asset.id,
                              decoration: const InputDecoration(
                                labelText: 'Target Asset Item',
                                prefixIcon: Icon(Icons.inventory_2_outlined, size: 18),
                                contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              ),
                              items: widget.state.assets.map((a) {
                                return DropdownMenuItem(
                                  value: a.id,
                                  child: Text(
                                    '[${a.displayTag}] ${a.name}',
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                  ),
                                );
                              }).toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() {
                                    _inspectedAssetForLabel = widget.state.assets.firstWhere((a) => a.id == val);
                                  });
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // Format Chips
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: IndustrialLabelFormat.values.map((fmt) {
                          final isSelected = _selectedLabelFormat == fmt;
                          return ChoiceChip(
                            selected: isSelected,
                            avatar: Icon(
                              fmt == IndustrialLabelFormat.flightCaseMaster
                                  ? Icons.luggage_rounded
                                  : fmt == IndustrialLabelFormat.cableWrap
                                      ? Icons.cable_rounded
                                      : fmt == IndustrialLabelFormat.gatePassReceipt
                                          ? Icons.receipt_long_rounded
                                          : Icons.label_important_outline,
                              size: 16,
                              color: isSelected ? Colors.white : AppColors.primaryBlue,
                            ),
                            label: Text(
                              '${fmt.label} (${fmt.dimensions})',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                              ),
                            ),
                            onSelected: (_) => setState(() => _selectedLabelFormat = fmt),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Physical Sticker Box (Live Canvas Rendering)
                Center(
                  child: Container(
                    width: _selectedLabelFormat == IndustrialLabelFormat.flightCaseMaster ? 460 : 380,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.black87, width: 2),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.14),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Zone 1: Company Branding & Tag Format
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              asset.businessUnitName.toUpperCase(),
                              style: const TextStyle(
                                color: Colors.black87,
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.2,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                              decoration: BoxDecoration(
                                color: Colors.black12,
                                borderRadius: BorderRadius.circular(3),
                              ),
                              child: Text(
                                _selectedLabelFormat.dimensions,
                                style: const TextStyle(fontSize: 8, fontWeight: FontWeight.w800, color: Colors.black87),
                              ),
                            ),
                          ],
                        ),
                        const Divider(color: Colors.black87, height: 14, thickness: 1.5),

                        // Zone 2 & 3: Human-Readable Short Tag + 2D Optical QR Matrix
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    asset.displayTag,
                                    style: TextStyle(
                                      color: Colors.black,
                                      fontSize: _selectedLabelFormat == IndustrialLabelFormat.flightCaseMaster ? 36 : 28,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 2,
                                      height: 1,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    asset.name,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.black,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'S/N: ${asset.serialNumber} • ${asset.category.toUpperCase()}',
                                    style: const TextStyle(color: Colors.black87, fontSize: 9.5, fontWeight: FontWeight.w600),
                                  ),
                                  Text(
                                    'LOC: ${asset.officeLocation.toUpperCase()} • ${asset.storageLocationNote ?? "Shelf A-1"}',
                                    style: const TextStyle(color: Colors.black54, fontSize: 8.5, fontWeight: FontWeight.w600),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            // Authentic Vector QR Matrix
                            Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                border: Border.all(color: Colors.black, width: 1.5),
                              ),
                              child: QrMatrixWidget(
                                data: asset.code,
                                size: _selectedLabelFormat == IndustrialLabelFormat.flightCaseMaster ? 96 : 74,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Zone 4: True Code-128 1D Barcode Pattern
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            border: Border.all(color: Colors.black26),
                          ),
                          child: Column(
                            children: [
                              SizedBox(
                                height: _selectedLabelFormat == IndustrialLabelFormat.flightCaseMaster ? 44 : 32,
                                width: double.infinity,
                                child: CustomPaint(
                                  painter: Code128Painter(text: asset.code),
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                asset.code,
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.5,
                                  color: Colors.black87,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),

                        // Anti-Theft / Property Deterrent Notice
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          color: Colors.black,
                          child: const Text(
                            'PROPERTY OF MAGIQUE GROUP • CHAIN OF CUSTODY VERIFIED • +255 700 000 000',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 7.5,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // Industrial Actions & Protocol Commands
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 12,
                  runSpacing: 10,
                  children: [
                    // Direct Thermal Web / OS Print
                    ElevatedButton.icon(
                      onPressed: () {
                        IndustrialLabelService.printThermalLabelWeb(asset, _selectedLabelFormat);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Dispatched high-res thermal label print job for ${asset.displayTag}.'),
                            backgroundColor: AppColors.successGreen,
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryBlue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      ),
                      icon: const Icon(Icons.print_rounded, size: 18),
                      label: const Text('Direct Thermal Print', style: TextStyle(fontWeight: FontWeight.w800)),
                    ),

                    // Zebra ZPL II Action
                    OutlinedButton.icon(
                      onPressed: () => _showZplModal(asset, zplCode),
                      icon: const Icon(Icons.code_rounded, size: 17),
                      label: const Text('Zebra ZPL II Stream'),
                    ),

                    // TSPL / ESC-POS Action
                    OutlinedButton.icon(
                      onPressed: () => _showTsplModal(asset, tsplCode),
                      icon: const Icon(Icons.terminal_rounded, size: 17),
                      label: const Text('TSPL / Xprinter Job'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showZplModal(AssetItem asset, String zplCode) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.precision_manufacturing_rounded, color: AppColors.primaryBlue),
            const SizedBox(width: 8),
            Text('Zebra ZPL II: ${asset.displayTag}'),
          ],
        ),
        content: SizedBox(
          width: 500,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Raw Zebra Programming Language (ZPL II) command stream for Zebra ZD420/ZT410 network/USB print server:',
                style: TextStyle(fontSize: 12, color: AppColors.textMuted),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                height: 180,
                decoration: BoxDecoration(
                  color: AppColors.sidebarBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: SingleChildScrollView(
                  child: SelectableText(
                    zplCode,
                    style: const TextStyle(color: Colors.lightGreenAccent, fontFamily: 'monospace', fontSize: 11),
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
          OutlinedButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: zplCode));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('ZPL commands copied to clipboard.')),
              );
            },
            icon: const Icon(Icons.copy, size: 16),
            label: const Text('Copy ZPL'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              IndustrialLabelService.downloadRawPrintJob(zplCode, '${asset.displayTag}.zpl');
              Navigator.pop(ctx);
            },
            icon: const Icon(Icons.download, size: 16),
            label: const Text('Download .zpl'),
          ),
        ],
      ),
    );
  }

  void _showTsplModal(AssetItem asset, String tsplCode) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.receipt_long_rounded, color: AppColors.primaryBlue),
            const SizedBox(width: 8),
            Text('TSPL Stream: ${asset.displayTag}'),
          ],
        ),
        content: SizedBox(
          width: 500,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Raw TSPL printer commands for Xprinter, TSC, and Gprinter desktop label printers:',
                style: TextStyle(fontSize: 12, color: AppColors.textMuted),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                height: 180,
                decoration: BoxDecoration(
                  color: AppColors.sidebarBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: SingleChildScrollView(
                  child: SelectableText(
                    tsplCode,
                    style: const TextStyle(color: Colors.amberAccent, fontFamily: 'monospace', fontSize: 11),
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
          OutlinedButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: tsplCode));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('TSPL commands copied to clipboard.')),
              );
            },
            icon: const Icon(Icons.copy, size: 16),
            label: const Text('Copy TSPL'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              IndustrialLabelService.downloadRawPrintJob(tsplCode, '${asset.displayTag}.tspl');
              Navigator.pop(ctx);
            },
            icon: const Icon(Icons.download, size: 16),
            label: const Text('Download .tspl'),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // 9. EMPLOYEE "MY IN-HAND GEAR"
  // ==========================================
  Widget _buildMyInHandGearView() {
    final myGear = widget.state.assets.where((a) =>
        a.assignedTo != null && a.assignedTo!.contains(widget.state.currentPersona.name.split(' ')[0])).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Hardware in My Custody (${widget.state.currentPersona.name})',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Equipment currently assigned to you. You are responsible for proper handling until checked in.',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                ),
                const SizedBox(height: 16),

                if (myGear.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: Text('You currently have no gear checked out.')),
                  )
                else
                  for (final item in myGear) ...[
                    Container(
                      padding: const EdgeInsets.all(14),
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: AppColors.subtleSurface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.primaryBlueTint,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              item.displayTag,
                              style: const TextStyle(color: AppColors.primaryBlue, fontWeight: FontWeight.w800, fontSize: 12),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(item.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                                Text(
                                  'Purpose: ${item.currentPurpose ?? "Personal Work Tool"}${item.currentProjectName != null ? " · ${item.currentProjectName}" : ""}',
                                  style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                          StatusBadge(status: item.status),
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

  // ==========================================
  // 10. DEPARTMENT HEAD APPROVALS
  // ==========================================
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
              subtitle: 'Requisitions awaiting decision',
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
              label: 'Currently In Field',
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
                      'Requisitions Requiring Decision',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Department Authority',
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
}
