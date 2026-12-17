import 'package:flutter/material.dart';
import 'package:magique_core/core/localization/app_strings.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/services/csv_export_service.dart';
import 'package:magique_hardware/services/hardware_scanner_service.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ui/magique_ui.dart';

class AssetCycleCountDialog extends StatefulWidget {
  final AppState state;

  const AssetCycleCountDialog({super.key, required this.state});

  static Future<void> show(BuildContext context, AppState state) {
    return MagiqueFormPanel.show<void>(
      context: context,
      width: 720,
      barrierDismissible: false,
      builder: (_) => AssetCycleCountDialog(state: state),
    );
  }

  @override
  State<AssetCycleCountDialog> createState() => _AssetCycleCountDialogState();
}

class _AssetCycleCountDialogState extends State<AssetCycleCountDialog> {
  late String _selectedBusinessUnitId;
  final TextEditingController _scanInputController = TextEditingController();
  final Set<String> _scannedAssetIds = {};
  final List<String> _foreignScannedTags = [];
  int _activeViewTab = 0; // 0: Scanned & Verified, 1: Unaccounted / Missing, 2: Foreign / Misplaced

  @override
  void initState() {
    super.initState();
    _selectedBusinessUnitId = widget.state.selectedBusinessUnitId ?? widget.state.businessUnits.first.id;

    // Listen to laser gun scanner
    HardwareScannerService.instance.registerListener('stocktake_cycle_count', (barcode) {
      if (!mounted) return;
      _processBarcode(barcode);
    });
  }

  @override
  void dispose() {
    HardwareScannerService.instance.unregisterListener('stocktake_cycle_count');
    _scanInputController.dispose();
    super.dispose();
  }

  void _processBarcode(String barcode) {
    final query = barcode.trim();
    if (query.isEmpty) return;
    final sw = widget.state.isSwahili;

    final matched = widget.state.lookupAssetByScan(query);

    setState(() {
      if (matched != null) {
        if (matched.businessUnitId == _selectedBusinessUnitId) {
          if (!_scannedAssetIds.contains(matched.id)) {
            _scannedAssetIds.add(matched.id);
            _showScanFeedback('${sw ? 'Imethibitishwa' : 'Verified'}: ${matched.displayTag}', isSuccess: true);
          } else {
            _showScanFeedback('${sw ? 'Imeshaskaniwa' : 'Already scanned'}: ${matched.displayTag}', isSuccess: true);
          }
        } else {
          // Foreign item
          if (!_foreignScannedTags.contains(matched.displayTag)) {
            _foreignScannedTags.add('${matched.displayTag} - ${matched.name} (${matched.businessUnitName})');
            _showScanFeedback('${sw ? 'Mali ya kwingine' : 'Other branch'}: ${matched.displayTag}', isWarning: true);
          }
        }
      } else {
        if (!_foreignScannedTags.contains(query)) {
          _foreignScannedTags.add(query);
          _showScanFeedback('${sw ? 'Haijasajiliwa' : 'Unknown tag'}: $query', isWarning: true);
        }
      }
    });

    _scanInputController.clear();
  }

  void _showScanFeedback(String message, {bool isSuccess = false, bool isWarning = false}) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isWarning ? AppColors.warningAmber : (isSuccess ? AppColors.successGreen : AppColors.primaryBlue),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(widget.state.currentLanguage);
    final sw = widget.state.isSwahili;
    final targetBU = widget.state.businessUnits.firstWhere(
      (b) => b.id == _selectedBusinessUnitId,
      orElse: () => widget.state.businessUnits.first,
    );

    final expectedAssets = widget.state.assets.where((a) => a.businessUnitId == _selectedBusinessUnitId).toList();
    final verifiedAssets = expectedAssets.where((a) => _scannedAssetIds.contains(a.id)).toList();
    final missingAssets = expectedAssets.where((a) => !_scannedAssetIds.contains(a.id)).toList();

    final completionRatio = expectedAssets.isEmpty ? 1.0 : verifiedAssets.length / expectedAssets.length;

    return SafeArea(
      child: Container(
        color: AppColors.cardSurface,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            Container(
              padding: AppSpacing.paddingXl,
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: AppColors.borderLight)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: AppSpacing.paddingSm,
                    decoration: BoxDecoration(
                      color: AppColors.successGreenBg,
                      borderRadius: AppRadius.radiusMd,
                    ),
                    child: const Icon(Icons.fact_check_rounded, color: AppColors.successGreen, size: 24),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(
                      s.cycleCountTitle,
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, size: 22, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),

            // Controls & Scan Input
            Padding(
              padding: AppSpacing.paddingXl,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: _selectedBusinessUnitId,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: s.selectCompanyView,
                            isDense: true,
                          ),
                          items: widget.state.businessUnits.map((bu) {
                            return DropdownMenuItem(
                              value: bu.id,
                              child: Text(
                                '${bu.name} (${bu.officeLocation})',
                                overflow: TextOverflow.ellipsis,
                              ),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setState(() {
                                _selectedBusinessUnitId = val;
                                _scannedAssetIds.clear();
                                _foreignScannedTags.clear();
                              });
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: AppSpacing.base),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.successGreenBg,
                          borderRadius: AppRadius.radiusPill,
                          border: Border.all(color: AppColors.successGreen.withValues(alpha: 0.4)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.barcode_reader, size: 16, color: AppColors.successGreen),
                            const SizedBox(width: 6),
                            Text(
                              sw ? 'Skani Tayari' : 'Scanner Ready',
                              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: AppColors.successGreen),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),

                  // Scan Input Bar
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _scanInputController,
                          decoration: InputDecoration(
                            hintText: s.searchGunHint,
                            prefixIcon: const Icon(Icons.qr_code_scanner_rounded, size: 20),
                            suffixIcon: IconButton(
                              icon: const Icon(Icons.add_circle_outline_rounded, color: AppColors.primaryBlue),
                              onPressed: () => _processBarcode(_scanInputController.text),
                            ),
                            isDense: true,
                          ),
                          onSubmitted: _processBarcode,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.base),
                      ElevatedButton.icon(
                        onPressed: () => _processBarcode(_scanInputController.text),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryBlue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        ),
                        icon: const Icon(Icons.check_circle_outline_rounded, size: 16),
                        label: Text(sw ? 'Sajili' : 'Add Scan'),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),

                  // Progress & Metric Summary Strip
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  '${sw ? 'Hesabu' : 'Count'}: ${verifiedAssets.length} / ${expectedAssets.length} (${(completionRatio * 100).toStringAsFixed(0)}%)',
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                                ),
                                Text(
                                  '${sw ? 'Havipo' : 'Missing'}: ${missingAssets.length} · ${sw ? 'Vingine' : 'Other'}: ${_foreignScannedTags.length}',
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: AppColors.textSecondary),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: completionRatio,
                                minHeight: 7,
                                backgroundColor: AppColors.borderLight,
                                valueColor: const AlwaysStoppedAnimation(AppColors.successGreen),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Tab bar (Traffic-light Green / Red / Amber)
            Container(
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: AppColors.borderLight)),
              ),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildTabButton(0, '${sw ? 'Vipo' : 'Verified'} (${verifiedAssets.length})', Icons.check_circle_rounded, AppColors.successGreen),
                    _buildTabButton(1, '${sw ? 'Havipo' : 'Missing'} (${missingAssets.length})', Icons.warning_rounded, AppColors.dangerRed),
                    _buildTabButton(2, '${sw ? 'Vingine' : 'Other'} (${_foreignScannedTags.length})', Icons.swap_horiz_rounded, AppColors.warningAmber),
                  ],
                ),
              ),
            ),

            // Body List
            Expanded(
              child: _buildTabContent(verifiedAssets, missingAssets, sw),
            ),

            // Footer Actions
            Container(
              padding: AppSpacing.paddingBase,
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: AppColors.borderLight)),
                color: AppColors.subtleSurface,
              ),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  Text(
                    targetBU.name,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textMuted),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () {
                          final timestamp = DateTime.now().toIso8601String().split('T').first;
                          CsvExportService.downloadStocktakeReconciliationCsv(
                            businessUnitName: targetBU.name,
                            officeLocation: targetBU.officeLocation,
                            verifiedAssets: verifiedAssets,
                            missingAssets: missingAssets,
                            foreignScannedTags: _foreignScannedTags,
                            fileName: 'Stocktake_Reconciliation_${targetBU.code}_$timestamp.csv',
                          );
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(sw ? 'Ripoti imepakuliwa' : 'Report exported'),
                              backgroundColor: AppColors.successGreen,
                            ),
                          );
                        },
                        icon: const Icon(Icons.download_rounded, size: 16),
                        label: Text(sw ? 'Pakua CSV' : 'Export CSV'),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      ElevatedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryBlue,
                          foregroundColor: Colors.white,
                        ),
                        child: Text(sw ? 'Maliza' : 'Done'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabButton(int index, String label, IconData icon, Color activeColor) {
    final isSelected = _activeViewTab == index;
    return InkWell(
      onTap: () => setState(() => _activeViewTab = index),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: isSelected ? activeColor : Colors.transparent,
              width: 3,
            ),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: isSelected ? activeColor : AppColors.textMuted),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
                color: isSelected ? AppColors.textPrimary : AppColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabContent(List<AssetItem> verified, List<AssetItem> missing, bool sw) {
    if (_activeViewTab == 0) {
      if (verified.isEmpty) {
        return Center(
          child: Text(
            sw ? 'Skani stika kuanza' : 'Scan a tag to start',
            style: const TextStyle(color: AppColors.textMuted),
          ),
        );
      }
      return ListView.separated(
        padding: AppSpacing.paddingBase,
        itemCount: verified.length,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (context, i) {
          final a = verified[i];
          return ListTile(
            dense: true,
            leading: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(color: AppColors.successGreenBg, borderRadius: AppRadius.radiusXs),
              child: Text(a.displayTag, style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.successGreen, fontSize: 11)),
            ),
            title: Text(a.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            subtitle: Text(
              '${a.category} · ${(a.storageLocationNote != null && a.storageLocationNote!.trim().isNotEmpty) ? a.storageLocationNote : a.officeLocation}',
              style: const TextStyle(fontSize: 11.5),
            ),
            trailing: Text(formatTzs(a.currentBookValueTzs), style: AppTypography.tabularStyle(fontWeight: FontWeight.w700, fontSize: 12)),
          );
        },
      );
    } else if (_activeViewTab == 1) {
      if (missing.isEmpty) {
        return Center(
          child: Text(
            sw ? 'Vyote vimehakikiwa' : 'All verified',
            style: const TextStyle(color: AppColors.successGreen, fontWeight: FontWeight.w700),
          ),
        );
      }
      return ListView.separated(
        padding: AppSpacing.paddingBase,
        itemCount: missing.length,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (context, i) {
          final a = missing[i];
          return ListTile(
            dense: true,
            leading: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(color: AppColors.dangerRedBg, borderRadius: AppRadius.radiusXs),
              child: Text(a.displayTag, style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.dangerRed, fontSize: 11)),
            ),
            title: Text(a.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            subtitle: Text(
              '${a.officeLocation} · ${a.assignedTo ?? _localizedStatus(a.normalizedStatus, AppStrings.of(widget.state.currentLanguage))}',
              style: const TextStyle(fontSize: 11.5),
            ),
            trailing: Text(formatTzs(a.currentBookValueTzs), style: AppTypography.tabularStyle(fontWeight: FontWeight.w700, color: AppColors.dangerRed, fontSize: 12)),
          );
        },
      );
    } else {
      if (_foreignScannedTags.isEmpty) {
        return Center(
          child: Text(
            sw ? 'Hakuna vingine' : 'None found',
            style: const TextStyle(color: AppColors.textMuted),
          ),
        );
      }
      return ListView.separated(
        padding: AppSpacing.paddingBase,
        itemCount: _foreignScannedTags.length,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (context, i) {
          final tag = _foreignScannedTags[i];
          return ListTile(
            dense: true,
            leading: const Icon(Icons.warning_amber_rounded, color: AppColors.warningAmber),
            title: Text(tag, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            subtitle: Text(
              sw ? 'Mali ya tawi lingine' : 'Different branch or unassigned',
              style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
            ),
          );
        },
      );
    }
  }

  String _localizedStatus(String normalizedStatus, AppStrings s) {
    if (!s.isSwahili) return normalizedStatus;
    switch (normalizedStatus.toLowerCase()) {
      case 'available':
        return s.statusInStore;
      case 'on location (gig)':
      case 'in use':
        return s.statusAtEvent;
      case 'personal custody':
        return s.statusWithStaff;
      case 'workshop repair':
      case 'maintenance':
        return s.statusInRepair;
      case 'damaged':
        return 'Kimeharibika';
      case 'reserved':
        return 'Kimewekwa';
      case 'retired':
        return 'Kimestaafishwa';
      default:
        return normalizedStatus;
    }
  }
}
