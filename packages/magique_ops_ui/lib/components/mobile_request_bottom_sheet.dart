import 'package:flutter/material.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_hardware/services/hardware_scanner_service.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';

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
  final TextEditingController _notesController = TextEditingController();
  final TextEditingController _qtyController = TextEditingController(text: '1');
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

    // Zero-click hardware barcode gun listener
    HardwareScannerService.instance.registerListener('mobile_request_sheet', (scannedTag) {
      if (!mounted) return;
      final matched = widget.state.lookupAssetByScan(scannedTag);
      if (matched != null && matched.isAvailableInStore) {
        setState(() {
          _selectedAssetId = matched.id;
          _isSearchingItem = false;
          _bulkQty = 1;
          _qtyController.text = '1';
        });
      }
    });
  }

  @override
  void dispose() {
    HardwareScannerService.instance.unregisterListener('mobile_request_sheet');
    _itemSearchController.dispose();
    _projectController.dispose();
    _notesController.dispose();
    _qtyController.dispose();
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
    final availableAssets = widget.state.visibleAssets.where((a) => a.isAvailableInStore).toList();
    final selectedAsset = availableAssets.where((a) => a.id == _selectedAssetId).firstOrNull;
    final isBulk = selectedAsset?.isBulk ?? false;

    // Filter available assets when searching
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
        margin: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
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
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Minimal Drag Handle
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
                const SizedBox(height: 14),

                // Classic Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        isSwahili ? 'Omba Kifaa cha Kazi' : 'Request Equipment',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.textSecondary),
                    ),
                  ],
                ),
                const Divider(height: 20, color: AppColors.borderLight),

                // 1. Equipment Selection Card (Classic & Clean)
                if (_isSearchingItem || selectedAsset == null) ...[
                  // Minimalist Search Input
                  Container(
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.cardSurface,
                      borderRadius: AppRadius.radiusMd,
                      border: Border.all(color: AppColors.primaryBlue),
                    ),
                    child: Row(
                      children: [
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 10),
                          child: Icon(Icons.search_rounded, size: 18, color: AppColors.primaryBlue),
                        ),
                        Expanded(
                          child: TextField(
                            controller: _itemSearchController,
                            autofocus: true,
                            decoration: InputDecoration(
                              hintText: isSwahili ? 'Andika jina la kifaa...' : 'Type equipment name...',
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
                            icon: const Icon(Icons.clear_rounded, size: 16, color: AppColors.textMuted),
                            onPressed: () {
                              _itemSearchController.clear();
                              setState(() {});
                            },
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Equipment List (Compact, Clean — Material ancestor prevents ListTile splash assertion)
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
                                  isSwahili ? 'Hakuna kifaa kilichopatikana.' : 'No available equipment found.',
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
                                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
                                title: Text(
                                  item.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                                ),
                                subtitle: Text(
                                  isReserved
                                      ? '${item.displayTag} · Reserved (${booking.dates})'
                                      : '${item.displayTag} · ${item.category}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: isReserved ? const Color(0xFFD97706) : AppColors.textMuted,
                                    fontWeight: isReserved ? FontWeight.w600 : FontWeight.normal,
                                  ),
                                ),
                                trailing: Text(
                                  isReserved
                                      ? (isSwahili ? 'Kimehifadhiwa' : 'Reserved')
                                      : (item.isBulk ? '${item.computedAvailableQuantity} stoo' : 'Available'),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: isReserved ? const Color(0xFFD97706) : AppColors.successGreen,
                                  ),
                                ),
                                onTap: () {
                                  setState(() {
                                    _selectedAssetId = item.id;
                                    _isSearchingItem = false;
                                    _bulkQty = 1;
                                    _qtyController.text = '1';
                                  });
                                },
                              );
                            },
                          ),
                    ),
                  ),
                ] else ...[
                  // Selected Equipment Row (Minimalist & Polished)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.cardSurface,
                      borderRadius: AppRadius.radiusMd,
                      border: Border.all(color: AppColors.borderLight),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                selectedAsset.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${selectedAsset.displayTag} · ${selectedAsset.category} (${selectedAsset.officeLocation})',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () => setState(() => _isSearchingItem = true),
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          child: Text(
                            isSwahili ? 'Badilisha' : 'Change',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.primaryBlue),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),

                // 2. Quantity (Only shown if bulk items like cables)
                if (isBulk && selectedAsset != null) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        isSwahili ? 'Idadi Inayohitajika' : 'Quantity Needed',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                      Text(
                        isSwahili ? 'Iliyopo: ${selectedAsset.computedAvailableQuantity}' : 'Available: ${selectedAsset.computedAvailableQuantity}',
                        style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Container(
                    height: 38,
                    decoration: BoxDecoration(
                      color: AppColors.cardSurface,
                      borderRadius: AppRadius.radiusMd,
                      border: Border.all(color: AppColors.borderLight),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.remove, size: 16),
                          visualDensity: VisualDensity.compact,
                          onPressed: _bulkQty > 1
                              ? () => setState(() {
                                    _bulkQty--;
                                    _qtyController.text = '$_bulkQty';
                                  })
                              : null,
                        ),
                        Text(
                          '$_bulkQty',
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                        ),
                        IconButton(
                          icon: const Icon(Icons.add, size: 16),
                          visualDensity: VisualDensity.compact,
                          onPressed: _bulkQty < selectedAsset.computedAvailableQuantity
                              ? () => setState(() {
                                    _bulkQty++;
                                    _qtyController.text = '$_bulkQty';
                                  })
                              : null,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // 3. Project / Purpose (Single clean input)
                Text(
                  isSwahili ? 'Mradi au Kazi' : 'Project / Reason for Use',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _projectController,
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: isSwahili ? 'Mfano: Vodacom Shoot au Matengenezo' : 'e.g. Media Shoot / Studio Recording',
                    hintStyle: const TextStyle(fontSize: 12.5, color: AppColors.textMuted),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: AppRadius.radiusMd,
                      borderSide: const BorderSide(color: AppColors.borderLight),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: AppRadius.radiusMd,
                      borderSide: const BorderSide(color: AppColors.borderLight),
                    ),
                  ),
                  style: const TextStyle(fontSize: 13),
                ),
                const SizedBox(height: 16),

                // 4. Expected Return Date (Single clean selector)
                Text(
                  isSwahili ? 'Tarehe ya Kurejesha' : 'Expected Return Date',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                InkWell(
                  onTap: _selectReturnDate,
                  borderRadius: AppRadius.radiusMd,
                  child: Container(
                    height: 38,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: AppColors.cardSurface,
                      borderRadius: AppRadius.radiusMd,
                      border: Border.all(color: AppColors.borderLight),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.calendar_today_outlined, size: 15, color: AppColors.textSecondary),
                        const SizedBox(width: 8),
                        Text(
                          _formatDate(_neededUntil),
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                        ),
                        const Spacer(),
                        const Icon(Icons.arrow_drop_down, color: AppColors.textMuted),
                      ],
                    ),
                  ),
                ),

                // Active Reservation Warning & Collision Alert
                if (selectedAsset != null) ...[
                  Builder(
                    builder: (context) {
                      final booking = widget.state.getApprovedBookingForAsset(selectedAsset.id);
                      if (booking == null) return const SizedBox.shrink();

                      final bStart = booking.startDate;
                      final bEnd = booking.endDate;
                      final hasDateOverlap = bStart != null && bEnd != null &&
                          _neededFrom.isBefore(bEnd) &&
                          bStart.isBefore(_neededUntil);

                      return Container(
                        margin: const EdgeInsets.only(top: 14),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: hasDateOverlap ? AppColors.dangerBg : const Color(0xFFFEF3C7),
                          borderRadius: AppRadius.radiusMd,
                          border: Border.all(
                            color: hasDateOverlap ? AppColors.dangerRed : const Color(0xFFD97706).withValues(alpha: 0.5),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              hasDateOverlap ? Icons.warning_amber_rounded : Icons.info_outline_rounded,
                              size: 16,
                              color: hasDateOverlap ? AppColors.dangerRed : const Color(0xFFD97706),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    hasDateOverlap
                                        ? (isSwahili ? 'Mgongano wa Tarehe (Date Conflict)!' : 'Schedule Conflict Detected!')
                                        : (isSwahili ? 'Kifaa Hiki Kimehifadhiwa' : 'Notice: Prior Reservation on Record'),
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                      color: hasDateOverlap ? AppColors.dangerRed : const Color(0xFF92400E),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    hasDateOverlap
                                        ? (isSwahili
                                            ? 'Kifaa kimeidhinishwa kwa ${booking.requesterName} (${booking.dates}). Huwezi kuomba kwa tarehe zinazogongana.'
                                            : 'Already approved for ${booking.requesterName} (${booking.dates}). Please select non-overlapping dates.')
                                        : (isSwahili
                                            ? 'Kimehifadhiwa kwa ${booking.requesterName} (${booking.dates}). Unaweza kuomba kwa tarehe nyingine.'
                                            : 'Booked by ${booking.requesterName} (${booking.dates}). You may request for dates outside this range.'),
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: hasDateOverlap ? AppColors.dangerRed : const Color(0xFF78350F),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
                const SizedBox(height: 22),

                // 5. Submit Request Action Button
                ElevatedButton(
                  onPressed: _selectedAssetId == null ? null : _submitRequest,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryBlue,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: AppRadius.radiusMd),
                  ),
                  child: Text(
                    isSwahili ? 'Tuma Ombi' : 'Submit Item Request',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, letterSpacing: 0.2),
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

    // Client-side date collision check for serialized gear
    if (!isBulk) {
      final booking = widget.state.getApprovedBookingForAsset(asset.id);
      if (booking != null && booking.startDate != null && booking.endDate != null) {
        final hasConflict = _neededFrom.isBefore(booking.endDate!) && booking.startDate!.isBefore(_neededUntil);
        if (hasConflict) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                widget.state.isSwahili
                    ? 'Tarehe zimegongana! Kifaa hiki tayari kimehifadhiwa kwa ${booking.requesterName} (${booking.dates}).'
                    : 'Schedule Conflict: Already approved for ${booking.requesterName} (${booking.dates}). Choose different dates.',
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
        : 'Official Work Duty';
    final notes = _notesController.text.trim();

    widget.state.submitAssetRequest(
      assetId: asset.id,
      assetName: qty > 1 ? '${asset.name} (${qty}x)' : asset.name,
      businessPurpose: notes.isNotEmpty ? notes : project,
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
              ? 'Ombi la "${asset.name}" limetumwa kwa Mweka Stoo.'
              : 'Request submitted for "${asset.name}". Storekeeper notified.',
        ),
        backgroundColor: AppColors.primaryBlue,
        duration: const Duration(seconds: 3),
      ),
    );
  }
}
