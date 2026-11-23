import 'package:flutter/material.dart';
import '../../../../core/state/app_state.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tokens/design_tokens.dart';

class MobileRequestBottomSheet extends StatefulWidget {
  final AppState state;

  const MobileRequestBottomSheet({super.key, required this.state});

  static Future<void> show(BuildContext context, AppState state) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => MobileRequestBottomSheet(state: state),
    );
  }

  @override
  State<MobileRequestBottomSheet> createState() => _MobileRequestBottomSheetState();
}

class _MobileRequestBottomSheetState extends State<MobileRequestBottomSheet> {
  String? _selectedAssetId;
  final TextEditingController _purposeController = TextEditingController();
  final TextEditingController _projectController = TextEditingController();
  final TextEditingController _qtyController = TextEditingController(text: '1');
  final DateTime _neededFrom = DateTime.now();
  final DateTime _neededUntil = DateTime.now().add(const Duration(days: 3));

  @override
  void initState() {
    super.initState();
    final available = widget.state.assets.where((a) => a.availableQuantity > 0).toList();
    if (available.isNotEmpty) {
      _selectedAssetId = available.first.id;
    }
  }

  @override
  void dispose() {
    _purposeController.dispose();
    _projectController.dispose();
    _qtyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isSwahili = widget.state.isSwahili;
    final availableAssets = widget.state.assets.where((a) => a.availableQuantity > 0).toList();

    return Container(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Drag Handle
              Center(
                child: Container(
                  width: 40,
                  height: 4.5,
                  decoration: BoxDecoration(
                    color: AppColors.borderLight,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Header
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.primaryBlueTint,
                      borderRadius: AppRadius.radiusMd,
                    ),
                    child: const Icon(Icons.touch_app_rounded, color: AppColors.primaryBlue, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isSwahili ? 'Omba Kifaa cha Kazi' : 'Request Equipment for Work',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                        ),
                        Text(
                          isSwahili ? 'Tuma ombi kwa mweka stoo ili uidhinishiwe' : 'Submit request to storekeeper for authorization',
                          style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded, size: 20, color: AppColors.textSecondary),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // 1. Select Item
              Text(
                isSwahili ? 'Chagua Kifaa Unachohitaji' : 'Select Item Needed',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                value: _selectedAssetId,
                isExpanded: true,
                decoration: const InputDecoration(isDense: true),
                items: availableAssets.map((asset) {
                  return DropdownMenuItem(
                    value: asset.id,
                    child: Text(
                      '${asset.displayTag} · ${asset.name} (${asset.availableQuantity} stoo)',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13),
                    ),
                  );
                }).toList(),
                onChanged: (val) => setState(() => _selectedAssetId = val),
              ),
              const SizedBox(height: 14),

              // 2. Quantity & Project
              Row(
                children: [
                  SizedBox(
                    width: 90,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isSwahili ? 'Idadi' : 'Quantity',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _qtyController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(isDense: true),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isSwahili ? 'Mradi au Kazi' : 'Project / Department',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _projectController,
                          decoration: InputDecoration(
                            isDense: true,
                            hintText: isSwahili ? 'Mfano: Matangazo ya Vodacom' : 'e.g. Media Campaign',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // 3. Purpose
              Text(
                isSwahili ? 'Kazi Inayofanyika (Purpose)' : 'Business Purpose',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _purposeController,
                maxLines: 2,
                decoration: InputDecoration(
                  isDense: true,
                  hintText: isSwahili ? 'Maelezo mafupi ya matumizi ya kifaa...' : 'Brief notes on usage requirements...',
                ),
              ),
              const SizedBox(height: 20),

              // Submit Button
              ElevatedButton.icon(
                onPressed: _selectedAssetId == null ? null : _submitRequest,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryBlue,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: AppRadius.radiusMd),
                ),
                icon: const Icon(Icons.send_rounded, size: 18),
                label: Text(
                  isSwahili ? 'Tuma Ombi la Kifaa' : 'Submit Item Request',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _submitRequest() {
    final asset = widget.state.assets.firstWhere((a) => a.id == _selectedAssetId);
    final qty = int.tryParse(_qtyController.text) ?? 1;
    final project = _projectController.text.trim().isNotEmpty ? _projectController.text.trim() : 'Company Operations';
    final purpose = _purposeController.text.trim().isNotEmpty ? _purposeController.text.trim() : 'Official Duty';

    // Submit request to AppState
    widget.state.submitAssetRequest(
      assetName: qty > 1 ? '${asset.name} (${qty}x)' : asset.name,
      businessPurpose: purpose,
      department: project,
      dates: '${_neededFrom.day}/${_neededFrom.month} - ${_neededUntil.day}/${_neededUntil.month}',
      assetValue: asset.valueTzs * qty,
    );

    Navigator.pop(context);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Request submitted for ${asset.name}! Awaiting Storekeeper / Head approval.'),
        backgroundColor: AppColors.successGreen,
      ),
    );
  }
}
