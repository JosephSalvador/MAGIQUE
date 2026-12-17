import 'package:flutter/material.dart';
import 'package:magique_core/core/localization/app_strings.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/models/paged_response.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_core/core/services/csv_export_service.dart';
import 'package:magique_hardware/services/hardware_scanner_service.dart';
import 'package:magique_hardware/services/industrial_label_service.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_core/core/state/server_paged_controller.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/core/utils/responsive.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';
import 'package:magique_ops_ui/magique_ops_ui.dart';
import '../components/asset_data_table.dart';
import '../components/batch_print_dialog.dart';
import '../components/direct_network_print_dialog.dart';
import 'quick_register_tab.dart';

/// Screen 3.1: All Assets (Vifaa Vyote).
class AssetMasterTab extends StatefulWidget {
  final AppState state;
  final Function(AssetItem asset) onPrintLabel;
  final Function(AssetItem asset)? onQuickDispatch;
  final Function(AssetItem asset)? onRequest;
  final List<Widget>? actionButtons;

  const AssetMasterTab({
    super.key,
    required this.state,
    required this.onPrintLabel,
    this.onQuickDispatch,
    this.onRequest,
    this.actionButtons,
  });

  @override
  State<AssetMasterTab> createState() => _AssetMasterTabState();
}

class _AssetMasterTabState extends State<AssetMasterTab> {
  final TextEditingController _searchCtrl = TextEditingController();
  AssetClass _selectedClass = AssetClass.all;
  String _statusFilter = 'all'; // 'all', 'available', 'deployed', 'repair'
  // Null means adaptive default: Table View on Desktop/Tablet, Card View on Mobile
  bool? _userSelectedTableView;
  late final ServerPagedController<AssetItem> _pagedController;

  bool get _hasLiveAuth =>
      ApiService.authToken != null && ApiService.authToken!.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _pagedController = ServerPagedController<AssetItem>(
      initialPageSize: 10,
      initialSortBy: 'name',
      initialSortAscending: true,
      fetcher: ({
        required int page,
        required int pageSize,
        required String search,
        String? sortBy,
        required String sortDir,
      }) async {
        final raw = await ApiService.fetchPagedAssets(
          page: page,
          pageSize: pageSize,
          businessUnitId: widget.state.selectedBusinessUnitId,
          status: _statusFilter == 'available'
              ? 'Available'
              : (_statusFilter == 'deployed' ? 'InUse' : null),
          search: search,
          sortBy: sortBy,
          sortDir: sortDir,
        );
        if (raw == null) return null;
        return PagedResponse<AssetItem>.fromJson(raw, widget.state.assetFromApiJson);
      },
    )..addListener(_onPagedAssetsUpdated);

    if (_hasLiveAuth) {
      _pagedController.loadPage(page: 1);
    }

    // Zero-Click Hardware Barcode Gun Listener
    HardwareScannerService.instance.registerListener('asset_master_tab', (scannedBarcode) {
      if (!mounted) return;
      _handleSearchOrScanSubmission(scannedBarcode);
    });
  }

  void _onPagedAssetsUpdated() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _pagedController.removeListener(_onPagedAssetsUpdated);
    _pagedController.dispose();
    HardwareScannerService.instance.unregisterListener('asset_master_tab');
    _searchCtrl.dispose();
    super.dispose();
  }

  void _handleSearchOrScanSubmission(String query) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;

    final matched = widget.state.lookupAssetByScan(trimmed);
    if (matched != null) {
      final isSwahili = widget.state.isSwahili;
      final isForeign = matched.businessUnitId != widget.state.currentPersona.businessUnitId &&
          !widget.state.currentPersona.isGroupOwner;

      final isRequester = !widget.state.currentPersona.hasCapability(UserCapability.dispatchAssets) ||
          widget.state.currentRole == UserRole.employeeRequester;

      AssetDetailDrawer.show(
        context,
        asset: matched,
        state: widget.state,
        language: widget.state.currentLanguage,
        onPrintLabel: () => widget.onPrintLabel(matched),
        onQuickDispatch: widget.onQuickDispatch != null ? () => widget.onQuickDispatch!(matched) : null,
        onEdit: () => QuickRegisterTab.showAdaptive(context, widget.state, assetToEdit: matched),
        onRequest: (widget.onRequest != null || isRequester)
            ? () => (widget.onRequest != null
                ? widget.onRequest!(matched)
                : MobileRequestBottomSheet.show(context, widget.state, preselectedAsset: matched))
            : null,
        onQuickReceive: () {
          widget.state.checkInAsset(assetId: matched.id);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(isSwahili ? 'Kimepokelewa: ${matched.name}' : 'Returned: ${matched.name}'),
              backgroundColor: AppColors.successGreen,
            ),
          );
        },
      );

      if (isForeign) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.info_outline, color: Colors.white, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.state.isSwahili
                        ? 'Kifaa hiki kinamilikiwa na tawi la ${matched.businessUnitName} (${matched.officeLocation}).'
                        : 'This equipment is registered under ${matched.businessUnitName} (${matched.officeLocation}).',
                  ),
                ),
              ],
            ),
            backgroundColor: AppColors.primaryBlue,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } else {
      // Put scanned tag into search field for immediate discovery
      setState(() => _searchCtrl.text = trimmed);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.search_rounded, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  widget.state.isSwahili
                      ? 'Inatafuta barcode "$trimmed" kwenye orodha...'
                      : 'Searching catalog for barcode "$trimmed"...',
                ),
              ),
            ],
          ),
          backgroundColor: AppColors.primaryBlue,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  IconData _iconForClass(AssetClass ac) {
    switch (ac) {
      case AssetClass.all:
        return Icons.all_inclusive_rounded;
      case AssetClass.mediaAndProduction:
        return Icons.movie_creation_rounded;
      case AssetClass.itAndOffice:
        return Icons.laptop_mac_rounded;
      case AssetClass.hospitalityAndMachinery:
        return Icons.precision_manufacturing_rounded;
      case AssetClass.vehiclesAndFleet:
        return Icons.directions_car_rounded;
      case AssetClass.bulkAndConsumables:
        return Icons.inventory_2_rounded;
    }
  }

  void _resetAllFilters() {
    setState(() {
      _statusFilter = 'all';
      _selectedClass = AssetClass.all;
      _searchCtrl.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(widget.state.currentLanguage);
    final isSwahili = widget.state.isSwahili;
    final isMobile = Responsive.isMobile(context);
    final isRequester = !widget.state.currentPersona.hasCapability(UserCapability.dispatchAssets) ||
        widget.state.currentRole == UserRole.employeeRequester;
    final effectiveOnRequest = widget.onRequest ??
        (isRequester
            ? (AssetItem a) => MobileRequestBottomSheet.show(context, widget.state, preselectedAsset: a)
            : null);

    final isTableView = _userSelectedTableView ?? !isMobile;

    // Base scope assets
    final allScopeAssets = widget.state.visibleAssets;

    bool isAssetAvailable(AssetItem a) {
      if (a.isUnderRepair || a.damagePendingAssessment) return false;
      final st = a.status.toLowerCase();
      if (st == 'in use' ||
          st == 'in_use' ||
          st == 'deployed' ||
          st.contains('location') ||
          st.contains('custody') ||
          st.contains('loan') ||
          st.contains('repair') ||
          st == 'retired') {
        return false;
      }
      return st == 'available' || (a.isBulk && a.availableQuantity > 0);
    }

    bool isAssetDeployed(AssetItem a) {
      final st = a.status.toLowerCase();
      return st == 'in use' ||
          st == 'in_use' ||
          st == 'deployed' ||
          st.contains('location') ||
          st.contains('custody') ||
          st.contains('loan');
    }

    bool isAssetInRepair(AssetItem a) {
      return a.isUnderRepair || a.damagePendingAssessment;
    }

    // Real-time KPI Counts
    final totalCount = allScopeAssets.length;
    final availableCount = allScopeAssets.where(isAssetAvailable).length;
    final deployedCount = allScopeAssets.where(isAssetDeployed).length;
    final repairCount = allScopeAssets.where(isAssetInRepair).length;

    // Filter by Class
    var filteredList = widget.state.visibleAssetsByClass(_selectedClass);

    // Filter by Status (Interactive KPI Cards)
    if (_statusFilter == 'available') {
      filteredList = filteredList.where(isAssetAvailable).toList();
    } else if (_statusFilter == 'deployed') {
      filteredList = filteredList.where(isAssetDeployed).toList();
    } else if (_statusFilter == 'repair') {
      filteredList = filteredList.where(isAssetInRepair).toList();
    }

    // Filter by Universal Search Query
    final query = _searchCtrl.text.trim().toLowerCase();
    if (query.isNotEmpty) {
      filteredList = filteredList.where((a) {
        return a.displayTag.toLowerCase().contains(query) ||
            a.code.toLowerCase().contains(query) ||
            a.name.toLowerCase().contains(query) ||
            a.serialNumber.toLowerCase().contains(query) ||
            a.category.toLowerCase().contains(query) ||
            (a.assignedTo != null && a.assignedTo!.toLowerCase().contains(query)) ||
            (a.currentProjectName != null && a.currentProjectName!.toLowerCase().contains(query));
      }).toList();
    }

    final hasActiveFilters = _statusFilter != 'all' ||
        _selectedClass != AssetClass.all ||
        query.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Dedicated Master Screen Header (Breadcrumb, Title, Scope, Actions)
        _buildMasterHeader(s: s, isSwahili: isSwahili, isMobile: isMobile),

        const SizedBox(height: 12),

        // 2. Interactive 4-Card KPI Status Strip (Traffic-Light Semantics)
        _buildInteractiveKpiStrip(
          s: s,
          totalCount: totalCount,
          availableCount: availableCount,
          deployedCount: deployedCount,
          repairCount: repairCount,
        ),

        const SizedBox(height: 14),

        // 3. Universal Search & Tag Scan Command Bar
        _buildUniversalCommandBar(
          s: s,
          isSwahili: isSwahili,
          isMobile: isMobile,
          isTableView: isTableView,
          effectiveOnRequest: effectiveOnRequest,
        ),

        // 4. Active Filters Indicator & Quick Reset
        if (hasActiveFilters) ...[
          const SizedBox(height: 8),
          _buildActiveFilterIndicator(s: s, isSwahili: isSwahili, resultCount: filteredList.length),
        ],

        const SizedBox(height: 14),

        // 5. Adaptive Catalog View: Amazon-style Clean Table or Responsive Card Grid
        if (filteredList.isEmpty)
          _buildEmptyState(
            isSwahili: isSwahili,
            hasActiveFilters: hasActiveFilters,
            totalCount: totalCount,
          )
        else if (isTableView) ...[
          () {
            final useServer = _hasLiveAuth &&
                _pagedController.hasServerData &&
                _selectedClass == AssetClass.all &&
                _statusFilter != 'repair' &&
                query.isEmpty;
            return AssetDataTable(
              assets: useServer ? _pagedController.items : filteredList,
              state: widget.state,
              language: widget.state.currentLanguage,
              showHeader: false,
              showSearch: useServer,
              isLoading: _pagedController.isLoading,
              serverPagination: useServer
                  ? MagiqueServerPaginationConfig.fromController(_pagedController)
                  : null,
              onPrintLabel: widget.state.currentPersona.hasCapability(UserCapability.printLabels)
                  ? widget.onPrintLabel
                  : (_) {},
              onQuickDispatch: widget.state.currentPersona.hasCapability(UserCapability.dispatchAssets)
                  ? widget.onQuickDispatch
                  : null,
              onRequest: effectiveOnRequest,
              onViewAudit: (a) => AuditTimelineDialog.show(context, a, language: widget.state.currentLanguage),
              onBatchPrint: widget.state.currentPersona.hasCapability(UserCapability.printLabels)
                  ? (selected) => BatchPrintDialog.show(
                        context,
                        selected,
                        IndustrialLabelFormat.square50,
                        language: widget.state.currentLanguage,
                      )
                  : null,
              onLanPrint: widget.state.currentPersona.hasCapability(UserCapability.printLabels)
                  ? (selected) => DirectNetworkPrintDialog.show(
                        context,
                        assets: selected,
                        language: widget.state.currentLanguage,
                      )
                  : null,
              onClearFilters: hasActiveFilters ? _resetAllFilters : null,
            );
          }(),
        ]
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ResponsiveGrid(
                desktopColumns: 3,
                tabletColumns: 2,
                mobileColumns: 1,
                spacing: AppSpacing.base,
                runSpacing: AppSpacing.base,
                children: filteredList.map<Widget>((a) {
                  return AssetCardItem(
                    asset: a,
                    language: widget.state.currentLanguage,
                    onPrintLabel: () => widget.onPrintLabel(a),
                    onQuickDispatch:
                        widget.onQuickDispatch != null ? () => widget.onQuickDispatch!(a) : null,
                    onRequest: effectiveOnRequest != null ? () => effectiveOnRequest(a) : null,
                    onViewAudit: () => AssetDetailDrawer.show(
                      context,
                      asset: a,
                      state: widget.state,
                      language: widget.state.currentLanguage,
                      onPrintLabel: () => widget.onPrintLabel(a),
                      onQuickDispatch:
                          widget.onQuickDispatch != null ? () => widget.onQuickDispatch!(a) : null,
                      onEdit: () => QuickRegisterTab.showAdaptive(context, widget.state, assetToEdit: a),
                      onRequest: effectiveOnRequest != null ? () => effectiveOnRequest(a) : null,
                      onQuickReceive: () {
                        widget.state.checkInAsset(assetId: a.id);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(isSwahili ? 'Kimepokelewa: ${a.name}' : 'Returned: ${a.name}'),
                            backgroundColor: AppColors.successGreen,
                          ),
                        );
                      },
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              // Mobile / Card View Item Counter
              Center(
                child: Text(
                  '${filteredList.length} / $totalCount',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }

  /// 1. Standalone Screen 3.1 Header
  Widget _buildMasterHeader({
    required AppStrings s,
    required bool isSwahili,
    required bool isMobile,
  }) {
    final persona = widget.state.currentPersona;
    final isOnline = ApiService.hasActiveSession;

    final headerTextColumn = Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          s.assetMasterTitle,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w900,
            color: AppColors.textPrimary,
            letterSpacing: -0.4,
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: persona.isGroupOwner
                ? AppColors.primaryBlue.withValues(alpha: 0.08)
                : AppColors.warningAmber.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: (persona.isGroupOwner ? AppColors.primaryBlue : AppColors.warningAmber)
                  .withValues(alpha: 0.25),
            ),
          ),
          child: Text(
            persona.isGroupOwner
                ? s.allCompaniesHolding
                : (persona.businessUnitName ?? (isSwahili ? 'Tawi' : 'Branch')),
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: persona.isGroupOwner ? AppColors.primaryBlue : AppColors.warningAmber,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.borderLight),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: isOnline ? AppColors.successGreen : AppColors.textMuted,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 5),
              Text(
                isOnline ? 'Online' : 'Offline',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: isOnline ? AppColors.textPrimary : AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ],
    );

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          headerTextColumn,
          if (widget.actionButtons != null && widget.actionButtons!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: widget.actionButtons!,
            ),
          ],
        ],
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: headerTextColumn),
        if (widget.actionButtons != null && widget.actionButtons!.isNotEmpty) ...[
          const SizedBox(width: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: widget.actionButtons!,
          ),
        ],
      ],
    );
  }

  /// 2. Interactive 4-Card Status Bar (Traffic-Light Semantics)
  Widget _buildInteractiveKpiStrip({
    required AppStrings s,
    required int totalCount,
    required int availableCount,
    required int deployedCount,
    required int repairCount,
  }) {
    return ResponsiveGrid(
      desktopColumns: 4,
      tabletColumns: 4,
      mobileColumns: 2,
      spacing: 8,
      runSpacing: 8,
      children: [
        _buildKpiCard(
          filterKey: 'all',
          icon: Icons.inventory_2_outlined,
          color: AppColors.primaryBlue,
          label: s.assetMasterTitle,
          count: totalCount,
          isSelected: _statusFilter == 'all',
        ),
        _buildKpiCard(
          filterKey: 'available',
          icon: Icons.warehouse_outlined,
          color: AppColors.successGreen,
          label: s.statusInStore,
          count: availableCount,
          isSelected: _statusFilter == 'available',
        ),
        _buildKpiCard(
          filterKey: 'deployed',
          icon: Icons.local_shipping_outlined,
          color: AppColors.warningAmber,
          label: s.statusAtEvent,
          count: deployedCount,
          isSelected: _statusFilter == 'deployed',
        ),
        _buildKpiCard(
          filterKey: 'repair',
          icon: Icons.build_circle_outlined,
          color: repairCount > 0 ? AppColors.dangerRed : AppColors.successGreen,
          label: s.statusInRepair,
          count: repairCount,
          isSelected: _statusFilter == 'repair',
        ),
      ],
    );
  }

  Widget _buildKpiCard({
    required String filterKey,
    required IconData icon,
    required Color color,
    required String label,
    required int count,
    required bool isSelected,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: () {
          setState(() {
            _statusFilter = (_statusFilter == filterKey && filterKey != 'all') ? 'all' : filterKey;
          });
        },
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? color : AppColors.borderLight,
              width: isSelected ? 1.8 : 1.0,
            ),
            color: isSelected ? color.withValues(alpha: 0.04) : Colors.white,
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: color.withValues(alpha: 0.12),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.02),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ],
          ),
          child: Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Icon(icon, color: color, size: 15),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w600,
                        color: isSelected ? color : AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      '$count',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        color: AppColors.textPrimary,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ],
                ),
              ),
              if (isSelected && filterKey != 'all')
                Icon(Icons.check_circle_rounded, size: 14, color: color),
            ],
          ),
        ),
      ),
    );
  }

  /// 3. Universal Search & Filter Command Bar
  Widget _buildUniversalCommandBar({
    required AppStrings s,
    required bool isSwahili,
    required bool isMobile,
    required bool isTableView,
    required Function(AssetItem asset)? effectiveOnRequest,
  }) {
    final searchField = TextField(
      controller: _searchCtrl,
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        hintText: s.searchGunHint,
        prefixIcon: const Icon(Icons.search_rounded, size: 18, color: AppColors.textSecondary),
        suffixIcon: _searchCtrl.text.isNotEmpty
            ? IconButton(
                icon: const Icon(Icons.clear_rounded, size: 16),
                onPressed: () {
                  _searchCtrl.clear();
                  setState(() {});
                },
              )
            : null,
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.borderLight),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.borderLight),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.primaryBlue, width: 1.5),
        ),
        isDense: true,
      ),
    );

    final scanTagButton = Container(
      height: 38,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: TextButton.icon(
        style: TextButton.styleFrom(
          padding: EdgeInsets.symmetric(horizontal: isMobile ? 10 : 12),
          visualDensity: VisualDensity.compact,
          foregroundColor: AppColors.primaryBlue,
        ),
        icon: const Icon(
          Icons.qr_code_scanner_rounded,
          size: 17,
        ),
        label: Text(
          s.btnScanCamera,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
        ),
        onPressed: () => OpticalScannerModal.show(context, widget.state, (asset) {
          AssetDetailDrawer.show(
            context,
            asset: asset,
            state: widget.state,
            language: widget.state.currentLanguage,
            onPrintLabel: () => widget.onPrintLabel(asset),
            onQuickDispatch:
                widget.onQuickDispatch != null ? () => widget.onQuickDispatch!(asset) : null,
            onEdit: () => QuickRegisterTab.showAdaptive(context, widget.state, assetToEdit: asset),
            onRequest: effectiveOnRequest != null ? () => effectiveOnRequest(asset) : null,
            onQuickReceive: () {
              widget.state.checkInAsset(assetId: asset.id);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(isSwahili ? 'Kimepokelewa: ${asset.name}' : 'Returned: ${asset.name}'),
                  backgroundColor: AppColors.successGreen,
                ),
              );
            },
          );
        }),
      ),
    );

    final viewToggle = Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: Icon(
              Icons.grid_view_rounded,
              size: 17,
              color: !isTableView ? AppColors.primaryBlue : AppColors.textMuted,
            ),
            tooltip: s.tooltipCardView,
            visualDensity: VisualDensity.compact,
            onPressed: () => setState(() => _userSelectedTableView = false),
          ),
          IconButton(
            icon: Icon(
              Icons.table_chart_rounded,
              size: 17,
              color: isTableView ? AppColors.primaryBlue : AppColors.textMuted,
            ),
            tooltip: s.tooltipTableView,
            visualDensity: VisualDensity.compact,
            onPressed: () => setState(() => _userSelectedTableView = true),
          ),
        ],
      ),
    );

    final categoryChips = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final ac in [
            AssetClass.all,
            AssetClass.mediaAndProduction,
            AssetClass.itAndOffice,
            AssetClass.hospitalityAndMachinery,
            AssetClass.vehiclesAndFleet,
            AssetClass.bulkAndConsumables,
          ]) ...[
            if (ac == AssetClass.all ||
                widget.state.visibleAssets.any((a) => a.assetClass == ac)) ...[
              Builder(builder: (context) {
                final count = ac == AssetClass.all
                    ? widget.state.visibleAssets.length
                    : widget.state.visibleAssets.where((a) => a.assetClass == ac).length;
                final isSelected = _selectedClass == ac;

                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilterChip(
                    avatar: Icon(
                      _iconForClass(ac),
                      size: 13,
                      color: isSelected ? Colors.white : AppColors.primaryBlue,
                    ),
                    label: Text(
                      '${s.assetClassLabel(ac)} ($count)',
                      style: const TextStyle(fontSize: 11),
                    ),
                    selected: isSelected,
                    selectedColor: AppColors.primaryBlue,
                    backgroundColor: Colors.white,
                    labelStyle: TextStyle(
                      color: isSelected ? Colors.white : AppColors.textPrimary,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    ),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    side: BorderSide(color: isSelected ? AppColors.primaryBlue : AppColors.borderLight),
                    showCheckmark: false,
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                    onSelected: (val) {
                      if (val) setState(() => _selectedClass = ac);
                    },
                  ),
                );
              }),
            ],
          ],
        ],
      ),
    );

    final exportMenu = PopupMenuButton<String>(
      tooltip: isSwahili ? 'Hamisha' : 'Export',
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: AppColors.borderLight),
      ),
      color: Colors.white,
      elevation: 4,
      onSelected: (val) {
        if (val == 'csv') {
          final timestamp = DateTime.now().toIso8601String().split('T').first;
          CsvExportService.downloadAssetsCsv(
            widget.state.visibleAssets,
            'Magique_Assets_Registry_$timestamp.csv',
          );
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                isSwahili
                    ? 'Faili la CSV la vifaa limepakuliwa.'
                    : 'Exported assets to CSV.',
              ),
              backgroundColor: AppColors.successGreen,
            ),
          );
        } else if (val == 'excel') {
          final timestamp = DateTime.now().toIso8601String().split('T').first;
          CsvExportService.downloadFixedAssetRegisterCsv(
            widget.state.visibleAssets,
            'Magique_Asset_Inventory_Register_$timestamp.csv',
          );
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(isSwahili ? 'Orodha imepakuliwa' : 'List exported'),
              backgroundColor: AppColors.successGreen,
            ),
          );
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem(
          value: 'excel',
          child: Row(
            children: [
              const Icon(Icons.table_chart_rounded, size: 16, color: AppColors.tealAccent),
              const SizedBox(width: 8),
              Text(isSwahili ? 'Pakua Excel' : 'Export Excel'),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'csv',
          child: Row(
            children: [
              const Icon(Icons.download_rounded, size: 16, color: AppColors.textSecondary),
              const SizedBox(width: 8),
              Text(isSwahili ? 'Pakua CSV' : 'Download CSV'),
            ],
          ),
        ),
      ],
      child: Container(
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.borderLight),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.ios_share_rounded, size: 15, color: AppColors.textSecondary),
            const SizedBox(width: 6),
            Text(
              isSwahili ? 'Hamisha' : 'Export',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.keyboard_arrow_down_rounded, size: 15, color: AppColors.textSecondary),
          ],
        ),
      ),
    );

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: searchField),
              const SizedBox(width: 8),
              scanTagButton,
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: categoryChips),
              const SizedBox(width: 8),
              viewToggle,
            ],
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: searchField),
            const SizedBox(width: 8),
            scanTagButton,
            const SizedBox(width: 8),
            exportMenu,
            const SizedBox(width: 8),
            viewToggle,
          ],
        ),
        const SizedBox(height: 8),
        categoryChips,
      ],
    );
  }

  /// 4. Active Filters Indicator Bar
  Widget _buildActiveFilterIndicator({
    required AppStrings s,
    required bool isSwahili,
    required int resultCount,
  }) {
    String statusDesc = '';
    if (_statusFilter == 'available') {
      statusDesc = s.statusInStore;
    } else if (_statusFilter == 'deployed') {
      statusDesc = s.statusAtEvent;
    } else if (_statusFilter == 'repair') {
      statusDesc = s.statusInRepair;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.subtleSurface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Row(
        children: [
          const Icon(Icons.filter_alt_outlined, size: 15, color: AppColors.primaryBlue),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              isSwahili
                  ? '${statusDesc.isNotEmpty ? '$statusDesc · ' : ''}Vifaa $resultCount'
                  : '${statusDesc.isNotEmpty ? '$statusDesc · ' : ''}$resultCount shown',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          TextButton(
            onPressed: _resetAllFilters,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              isSwahili ? 'Futa' : 'Clear',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppColors.dangerRed,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 5. Empty State
  Widget _buildEmptyState({
    required bool isSwahili,
    required bool hasActiveFilters,
    required int totalCount,
  }) {
    if (totalCount == 0 && !hasActiveFilters) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.borderLight),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.02),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.primaryBlue.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.inventory_2_outlined,
                size: 24,
                color: AppColors.primaryBlue,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              isSwahili ? 'Hakuna vifaa' : 'No assets',
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 16,
                color: AppColors.textPrimary,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: () {
                widget.state.seedDemoAssets();
                setState(() {});
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Row(
                      children: [
                        const Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            isSwahili ? 'Vifaa 7 vimewekwa' : '7 demo items loaded',
                          ),
                        ),
                      ],
                    ),
                    backgroundColor: AppColors.successGreen,
                    duration: const Duration(seconds: 3),
                  ),
                );
              },
              icon: const Icon(Icons.inventory_2_outlined, size: 16, color: AppColors.primaryBlue),
              label: Text(
                isSwahili ? 'Weka Mfano' : 'Load Demo',
                style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.textPrimary, fontSize: 13),
              ),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                side: const BorderSide(color: AppColors.borderLight),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.inventory_2_outlined, size: 36, color: AppColors.textMuted),
          const SizedBox(height: 12),
          Text(
            isSwahili ? 'Hakuna vifaa' : 'No assets',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: AppColors.textPrimary),
          ),
          if (hasActiveFilters) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _resetAllFilters,
              icon: const Icon(Icons.clear_all_rounded, size: 15),
              label: Text(isSwahili ? 'Futa' : 'Clear'),
              style: OutlinedButton.styleFrom(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
