import 'package:flutter/material.dart';
import '../../../../core/models/app_models.dart';
import '../../../../core/services/api_service.dart';
import '../../../../core/state/app_state.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tokens/design_tokens.dart';
import '../../../../core/utils/responsive.dart';

class QuickRegisterTab extends StatefulWidget {
  final AppState state;
  final VoidCallback onRegistrationSuccess;

  const QuickRegisterTab({
    super.key,
    required this.state,
    required this.onRegistrationSuccess,
  });

  @override
  State<QuickRegisterTab> createState() => _QuickRegisterTabState();
}

class _QuickRegisterTabState extends State<QuickRegisterTab> {
  AssetTrackingType _trackingType = AssetTrackingType.serialized;
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _serialController = TextEditingController();
  final TextEditingController _valueController = TextEditingController(text: '3500000');
  final TextEditingController _qtyController = TextEditingController(text: '1');
  final TextEditingController _storageController = TextEditingController(text: 'Shelf A-1');
  final TextEditingController _customTagController = TextEditingController();
  String _category = 'Cameras';
  bool _isRegistering = false;

  @override
  void dispose() {
    _nameController.dispose();
    _serialController.dispose();
    _valueController.dispose();
    _qtyController.dispose();
    _storageController.dispose();
    _customTagController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final nextNumber = widget.state.assets.length + 1;
    final suggestedTag = _trackingType == AssetTrackingType.bulkQuantity
        ? 'MQ-${_category.length >= 3 ? _category.substring(0, 3).toUpperCase() : "BLK"}-${nextNumber.toString().padLeft(2, '0')}'
        : 'MQ-${nextNumber.toString().padLeft(4, '0')}';

    return ResponsiveGrid(
      desktopColumns: 2,
      tabletColumns: 1,
      mobileColumns: 1,
      spacing: AppSpacing.lg,
      runSpacing: AppSpacing.lg,
      children: [
        // Registration Form Card
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadius.radiusLg,
            side: const BorderSide(color: AppColors.borderLight),
          ),
          child: Padding(
            padding: AppSpacing.paddingXl,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Row(
                  children: [
                    Icon(Icons.bolt_rounded, color: AppColors.primaryBlue, size: 22),
                    SizedBox(width: AppSpacing.sm),
                    Text(
                      'Fast 30-Second Hardware Registration',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xxs),
                const Text(
                  'Instantly adds high-value cameras, audio gear, or bulk cables into the company ledger.',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                ),
                const SizedBox(height: AppSpacing.lg),

                // Tracking Mode Selector
                Row(
                  children: [
                    Expanded(
                      child: ChoiceChip(
                        avatar: const Icon(Icons.qr_code_2_rounded, size: 16),
                        label: const Text('Serialized Gear'),
                        selected: _trackingType == AssetTrackingType.serialized,
                        onSelected: (val) {
                          if (val) setState(() => _trackingType = AssetTrackingType.serialized);
                        },
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: ChoiceChip(
                        avatar: const Icon(Icons.inventory_2_outlined, size: 16),
                        label: const Text('Bulk Gear / Cables'),
                        selected: _trackingType == AssetTrackingType.bulkQuantity,
                        onSelected: (val) {
                          if (val) setState(() => _trackingType = AssetTrackingType.bulkQuantity);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.base),

                // Name
                const Text('Equipment Name', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: AppSpacing.xxs),
                TextField(
                  controller: _nameController,
                  decoration: InputDecoration(
                    hintText: _trackingType == AssetTrackingType.serialized
                        ? 'e.g. Sony FX6 Cinema Camera'
                        : 'e.g. 15m DMX Lighting Cables (Pack of 20)',
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Category & Qty
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Category', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                          const SizedBox(height: AppSpacing.xxs),
                          DropdownButtonFormField<String>(
                            value: _category,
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
                              if (val != null) setState(() => _category = val);
                            },
                          ),
                        ],
                      ),
                    ),
                    if (_trackingType == AssetTrackingType.bulkQuantity) ...[
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Quantity', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                            const SizedBox(height: AppSpacing.xxs),
                            TextField(
                              controller: _qtyController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(hintText: '50'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: AppSpacing.md),

                // Serial & Valuation
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _trackingType == AssetTrackingType.serialized ? 'Industrial Serial #' : 'Batch Code (Opt)',
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: AppSpacing.xxs),
                          TextField(
                            controller: _serialController,
                            decoration: const InputDecoration(hintText: 'e.g. SN-8829104'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Valuation (TZS)', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                          const SizedBox(height: AppSpacing.xxs),
                          TextField(
                            controller: _valueController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(hintText: '3,500,000'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),

                // Storage Rack
                const Text('Shelf / Flight Case Rack', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: AppSpacing.xxs),
                TextField(
                  controller: _storageController,
                  decoration: const InputDecoration(hintText: 'e.g. Shelf B-2, Cable Trunk #1, Mikocheni Staging'),
                ),
                const SizedBox(height: AppSpacing.lg),

                // Register Action
                ElevatedButton(
                  onPressed: _isRegistering ? null : () => _handleRegister(suggestedTag),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryBlue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                  ),
                  child: _isRegistering
                      ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.check_circle_outline_rounded, size: 18),
                            const SizedBox(width: AppSpacing.sm),
                            Text('Register Gear (Auto-Tag: $suggestedTag)', style: const TextStyle(fontWeight: FontWeight.w700)),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ),

        // Physical Tag Preview Card
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadius.radiusLg,
            side: const BorderSide(color: AppColors.borderLight),
          ),
          child: Padding(
            padding: AppSpacing.paddingXl,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Physical Tag Preview',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: AppSpacing.xxs),
                const Text(
                  'Compact sticker format configured for rapid thermal printing.',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                ),
                const SizedBox(height: AppSpacing.xl),

                Container(
                  width: double.infinity,
                  padding: AppSpacing.paddingBase,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: AppRadius.radiusMd,
                    border: Border.all(color: Colors.black87, width: 2),
                  ),
                  child: Column(
                    children: [
                      Text(
                        (widget.state.currentPersona.businessUnitName ?? 'MAGIQUE GROUP').toUpperCase(),
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1.2),
                      ),
                      const Divider(color: Colors.black87, height: 16),
                      Text(
                        suggestedTag,
                        style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900, letterSpacing: 2),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _nameController.text.isNotEmpty ? _nameController.text : 'Sony Cinema Camera Body',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                      Text(
                        'CATEGORY: ${_category.toUpperCase()} • BASE: ${widget.state.currentPersona.officeLocation ?? "Masaki Hub"}',
                        style: const TextStyle(fontSize: 9, color: Colors.black54),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _handleRegister(String suggestedTag) async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter equipment name.')),
      );
      return;
    }

    setState(() => _isRegistering = true);
    final valTzs = double.tryParse(_valueController.text.replaceAll(',', '')) ?? 0.0;
    final qty = int.tryParse(_qtyController.text) ?? 1;
    final buId = widget.state.currentPersona.businessUnitId ?? '11111111-1111-1111-1111-111111111111';
    final office = widget.state.currentPersona.officeLocation ?? 'Masaki Creative Hub';

    widget.state.quickRegisterAsset(
      name: name,
      serialNumber: _serialController.text.trim(),
      category: _category,
      valueTzs: valTzs,
      officeLocation: office,
      trackingType: _trackingType,
      totalQuantity: qty,
      storageLocationNote: _storageController.text.trim(),
      customShortTag: _customTagController.text.trim(),
    );

    // Sync to PostgreSQL Backend API
    await ApiService.quickRegisterAsset(
      businessUnitId: buId,
      name: name,
      serialNumber: _serialController.text.trim(),
      category: _category,
      valueTzs: valTzs,
      officeLocation: office,
      trackingType: _trackingType.name,
      totalQuantity: qty,
      storageLocationNote: _storageController.text.trim(),
      customShortTag: _customTagController.text.trim(),
    );

    if (mounted) {
      setState(() => _isRegistering = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Registered "$name" under short tag $suggestedTag!'),
          backgroundColor: AppColors.successGreen,
        ),
      );
      widget.onRegistrationSuccess();
    }
  }
}
