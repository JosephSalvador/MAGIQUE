import 'package:flutter/material.dart';
import 'package:magique_core/core/localization/app_strings.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_hardware/services/hardware_scanner_service.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';

class MobileRequestBottomSheet extends StatefulWidget {
  final AppState state;
  final AssetItem? preselectedAsset;

  const MobileRequestBottomSheet({
    super.key,
    required this.state,
    this.preselectedAsset,
  });

  static Future<void> show(
    BuildContext context,
    AppState state, {
    AssetItem? preselectedAsset,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => MobileRequestBottomSheet(
        state: state,
        preselectedAsset: preselectedAsset,
      ),
    );
  }

  @override
  State<MobileRequestBottomSheet> createState() => _MobileRequestBottomSheetState();
}

class _MobileRequestBottomSheetState extends State<MobileRequestBottomSheet> {
  String? _selectedAssetId;
  bool _isSearchingItem = false;
  final TextEditingController _itemSearchController = TextEditingController();
  final TextEditingController _projectController = TextEditingController();
  int _bulkQty = 1;

  final DateTime _neededFrom = DateTime.now();
  late DateTime _neededUntil;

  @override
  void initState() {
    super.initState();
    _neededUntil = _neededFrom.add(const Duration(days: 3));

    final available = widget.state.visibleAssets.where((a) => a.isAvailableInStore).toList();
    if (widget.preselectedAsset != null && widget.preselectedAsset!.isAvailableInStore) {
      _selectedAssetId = widget.preselectedAsset!.id;
      _isSearchingItem = false;
    } else if (available.isNotEmpty) {
      _selectedAssetId = available.first.id;
      _isSearchingItem = false;
    } else {
      _isSearchingItem = true;
    }

    HardwareScannerService.instance.registerListener('mobile_request_sheet', (scannedTag) {
      if (!mounted) return;
      final matched = widget.state.lookupAssetByScan(scannedTag);
      if (matched != null && matched.isAvailableInStore) {
        setState(() {
          _selectedAssetId = matched.id;
          _isSearchingItem = false;
          _bulkQty = 1;
        });
      }
    });
  }

  @override
  void dispose() {
    HardwareScannerService.instance.unregisterListener('mobile_request_sheet');
    _itemSearchController.dispose();
    _projectController.dispose();
    super.dispose();
  }

  Future<void> _selectReturnDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _neededUntil,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 90)),
    );
    if (picked != null) {
      setState(() => _neededUntil = picked);
    }
  }

  String _formatDate(DateTime d) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${d.day} ${months[d.month - 1]} ${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    final isSwahili = widget.state.isSwahili;
    final s = AppStrings.of(widget.state.currentLanguage);
    final availableAssets = widget.state.visibleAssets.where((a) => a.isAvailableInStore).toList();
    final selectedAsset = availableAssets.where((a) => a.id == _selectedAssetId).firstOrNull;
    final isBulk = selectedAsset?.isBulk ?? false;

    final searchQuery = _itemSearchController.text.trim().toLowerCase();
    final filteredAssets = availableAssets.where((a) {
      if (searchQuery.isEmpty) return true;
      return a.name.toLowerCase().contains(searchQuery) ||
          a.displayTag.toLowerCase().contains(searchQuery) ||
          a.category.toLowerCase().contains(searchQuery);
    }).toList();

    return Center(
      child: Container(
        constraints: BoxConstraints(
          maxWidth: 480,
          maxHeight: MediaQuery.sizeOf(context).height * 0.90,
        ),
        margin: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 20,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 32,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.borderLight,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        isSwahili ? 'Omba Vifaa' : 'Request Asset',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    IconButton(
                      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded, size: 20, color: AppColors.textSecondary),
                    ),
                  ],
                ),
                const Divider(height: 16, color: AppColors.borderLight),

                // 1. Gear Picker
                if (_isSearchingItem || selectedAsset == null) ...[
                  Container(
                    height: 48,
                    decoration: BoxDecoration(
                      color: AppColors.cardSurface,
                      borderRadius: AppRadius.radiusMd,
                      border: Border.all(color: AppColors.primaryBlue),
                    ),
                    child: Row(
                      children: [
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 12),
                          child: Icon(Icons.search_rounded, size: 18, color: AppColors.primaryBlue),
                        ),
                        Expanded(
                          child: TextField(
                            controller: _itemSearchController,
                            autofocus: true,
                            decoration: InputDecoration(
                              hintText: isSwahili ? 'Tafuta kifaa...' : 'Search asset...',
                              hintStyle: const TextStyle(fontSize: 13, color: AppColors.textMuted),
                              border: InputBorder.none,
                              isDense: true,
                              contentPadding: EdgeInsets.zero,
                            ),
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        if (_itemSearchController.text.isNotEmpty)
                          IconButton(
                            icon: const Icon(Icons.clear_rounded, size: 18, color: AppColors.textMuted),
                            onPressed: () {
                              _itemSearchController.clear();
                              setState(() {});
                            },
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 160),
                    child: Material(
                      color: AppColors.cardSurface,
                      shape: RoundedRectangleBorder(
                        borderRadius: AppRadius.radiusMd,
                        side: const BorderSide(color: AppColors.borderLight),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: filteredAssets.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.all(16),
                              child: Center(
                                child: Text(
                                  isSwahili ? 'Hakuna kifaa' : 'No asset found',
                                  style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                                ),
                              ),
                            )
                          : ListView.separated(
                              shrinkWrap: true,
                              itemCount: filteredAssets.length,
                              separatorBuilder: (_, __) => const Divider(height: 1, color: AppColors.borderLight),
                              itemBuilder: (context, idx) {
                                final item = filteredAssets[idx];
                                final booking = widget.state.getApprovedBookingForAsset(item.id);
                                final isReserved = booking != null;

                                return ListTile(
                                  dense: true,
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                                  title: Text(
                                    item.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                                  ),
                                  subtitle: Text(
                                    '${item.displayTag} · ${item.category}',
                                    style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                                  ),
                                  trailing: MagiqueStatusBadge.trafficLight(
                                    status: isReserved
                                        ? (isSwahili ? 'Limeombwa' : 'Reserved')
                                        : s.statusInStore,
                                    tone: isReserved ? TrafficLightTone.amber : TrafficLightTone.green,
                                  ),
                                  onTap: () {
                                    setState(() {
                                      _selectedAssetId = item.id;
                                      _isSearchingItem = false;
                                      _bulkQty = 1;
                                    });
                                  },
                                );
                              },
                            ),
                    ),
                  ),
                ] else ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.subtleSurface,
                      borderRadius: AppRadius.radiusMd,
                      border: Border.all(color: AppColors.borderLight),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: AppColors.successGreenBg,
                            borderRadius: AppRadius.radiusMd,
                          ),
                          child: const Icon(Icons.inventory_2_rounded, size: 20, color: AppColors.successGreen),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                selectedAsset.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
                              ),
                              Text(
                                '${selectedAsset.displayTag} · ${selectedAsset.officeLocation}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(
                          height: 48,
                          child: TextButton(
                            onPressed: () => setState(() => _isSearchingItem = true),
                            child: Text(
                              isSwahili ? 'Badili' : 'Change',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 14),

                // 2. Quick Stepper for Bulk Items
                if (isBulk && selectedAsset != null) ...[
                  MagiqueQuickStepper(
                    label: '${s.fieldQuantity} (${selectedAsset.computedAvailableQuantity} ${isSwahili ? 'stoo' : 'max'})',
                    value: _bulkQty.clamp(1, selectedAsset.computedAvailableQuantity),
                    min: 1,
                    max: selectedAsset.computedAvailableQuantity,
                    presets: const [1, 5, 10],
                    onChanged: (val) => setState(() => _bulkQty = val),
                  ),
                  const SizedBox(height: 14),
                ],

                // 3. Event / Job
                Text(s.fieldJobName, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                TextField(
                  controller: _projectController,
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: s.hintJobName,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                    border: OutlineInputBorder(borderRadius: AppRadius.radiusMd),
                  ),
                  style: const TextStyle(fontSize: 13),
                ),
                const SizedBox(height: 14),

                // 4. Return Duration & Date
                Text(
                  isSwahili ? 'Muda wa Kurudisha' : 'Return By',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    ActionChip(
                      label: Text(s.duration2Hours, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                      onPressed: () => setState(() => _neededUntil = DateTime.now().add(const Duration(hours: 2))),
                    ),
                    ActionChip(
                      label: Text(s.duration4Hours, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                      onPressed: () => setState(() => _neededUntil = DateTime.now().add(const Duration(hours: 4))),
                    ),
                    ActionChip(
                      label: Text(s.durationToday, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                      onPressed: () {
                        final now = DateTime.now();
                        setState(() => _neededUntil = DateTime(now.year, now.month, now.day, 17, 0));
                      },
                    ),
                    ActionChip(
                      label: Text(isSwahili ? 'Siku 3' : '3 days', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                      onPressed: () => setState(() => _neededUntil = DateTime.now().add(const Duration(days: 3))),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                InkWell(
                  onTap: _selectReturnDate,
                  borderRadius: AppRadius.radiusMd,
                  child: Container(
                    height: 48,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: AppColors.cardSurface,
                      borderRadius: AppRadius.radiusMd,
                      border: Border.all(color: AppColors.borderLight),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.calendar_today_outlined, size: 16, color: AppColors.textSecondary),
                        const SizedBox(width: 8),
                        Text(
                          _formatDate(_neededUntil),
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                        ),
                        const Spacer(),
                        const Icon(Icons.arrow_drop_down, color: AppColors.textMuted),
                      ],
                    ),
                  ),
                ),

                // Reservation Warning Banner
                if (selectedAsset != null) ...[
                  Builder(
                    builder: (context) {
                      final booking = widget.state.getApprovedBookingForAsset(selectedAsset.id);
                      if (booking == null) return const SizedBox.shrink();

                      final bStart = booking.startDate;
                      final bEnd = booking.endDate;
                      final hasDateOverlap = bStart != null &&
                          bEnd != null &&
                          _neededFrom.isBefore(bEnd) &&
                          bStart.isBefore(_neededUntil);

                      final tone = hasDateOverlap ? TrafficLightTone.red : TrafficLightTone.amber;
                      return Container(
                        margin: const EdgeInsets.only(top: 12),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: tone.background,
                          borderRadius: AppRadius.radiusMd,
                          border: Border.all(color: tone.foreground.withValues(alpha: 0.4)),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              hasDateOverlap ? Icons.warning_amber_rounded : Icons.event_busy_rounded,
                              size: 18,
                              color: tone.foreground,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                hasDateOverlap
                                    ? (isSwahili
                                        ? 'Tarehe zimegongana (${booking.dates})'
                                        : 'Date conflict (${booking.dates})')
                                    : (isSwahili
                                        ? 'Limehifadhiwa: ${booking.dates}'
                                        : 'Booked: ${booking.dates}'),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: tone.foreground,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
                const SizedBox(height: 18),

                SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    onPressed: _selectedAssetId == null ? null : _submitRequest,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryBlue,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: AppRadius.radiusMd),
                    ),
                    child: Text(
                      isSwahili ? 'Tuma Ombi' : 'Submit Item Request',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _submitRequest() {
    final asset = widget.state.assets.firstWhere((a) => a.id == _selectedAssetId);
    final isBulk = asset.isBulk;

    if (!isBulk) {
      final booking = widget.state.getApprovedBookingForAsset(asset.id);
      if (booking != null && booking.startDate != null && booking.endDate != null) {
        final hasConflict = _neededFrom.isBefore(booking.endDate!) && booking.startDate!.isBefore(_neededUntil);
        if (hasConflict) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                widget.state.isSwahili
                    ? 'Tarehe zimegongana (${booking.dates})'
                    : 'Date conflict (${booking.dates})',
              ),
              backgroundColor: AppColors.dangerRed,
            ),
          );
          return;
        }
      }
    }

    final qty = isBulk ? _bulkQty : 1;
    final project = _projectController.text.trim().isNotEmpty
        ? _projectController.text.trim()
        : (widget.state.isSwahili ? 'Kazi ya Kawaida' : 'Work Duty');

    widget.state.submitAssetRequest(
      assetId: asset.id,
      assetName: qty > 1 ? '${asset.name} (${qty}x)' : asset.name,
      businessPurpose: project,
      department: project,
      dates: '${_neededFrom.day}/${_neededFrom.month} - ${_neededUntil.day}/${_neededUntil.month}/${_neededUntil.year}',
      assetValue: asset.valueTzs * qty,
      startDate: _neededFrom,
      endDate: _neededUntil,
    );

    Navigator.pop(context);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          widget.state.isSwahili
              ? 'Ombi limetumwa: ${asset.name}'
              : 'Request sent: ${asset.name}',
        ),
        backgroundColor: AppColors.successGreen,
        duration: const Duration(seconds: 2),
      ),
    );
  }
}
