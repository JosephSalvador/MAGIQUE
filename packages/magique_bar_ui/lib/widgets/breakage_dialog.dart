import 'package:flutter/material.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_core/core/models/bar_models.dart';
import '../bar_ui_kit.dart';

/// Modal dialog for logging spillage / broken bottle incidents
class BreakageReportDialog extends StatefulWidget {
  final List<BarCatalogItem> stationItems;
  final String stationId;
  final bool isSwahili;
  final Future<void> Function() onRefresh;
  final void Function(String message, {bool isError}) onNotify;

  const BreakageReportDialog({
    super.key,
    required this.stationItems,
    required this.stationId,
    required this.isSwahili,
    required this.onRefresh,
    required this.onNotify,
  });

  static Future<void> show({
    required BuildContext context,
    required List<BarCatalogItem> stationItems,
    required String stationId,
    required bool isSwahili,
    required Future<void> Function() onRefresh,
    required void Function(String message, {bool isError}) onNotify,
  }) {
    return showDialog(
      context: context,
      builder: (ctx) => BreakageReportDialog(
        stationItems: stationItems,
        stationId: stationId,
        isSwahili: isSwahili,
        onRefresh: onRefresh,
        onNotify: onNotify,
      ),
    );
  }

  @override
  State<BreakageReportDialog> createState() => _BreakageReportDialogState();
}

class _BreakageReportDialogState extends State<BreakageReportDialog> {
  late String _selectedProductId;
  final TextEditingController _qtyCtrl = TextEditingController(text: '1');
  final TextEditingController _reasonCtrl = TextEditingController();
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _selectedProductId = widget.stationItems.first.id;
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _reasonCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_reasonCtrl.text.trim().isEmpty || _submitting) return;
    setState(() => _submitting = true);

    final res = await ApiService.reportBarBreakage(
      barStationId: widget.stationId,
      barProductId: _selectedProductId,
      quantity: int.tryParse(_qtyCtrl.text.trim()) ?? 1,
      reason: _reasonCtrl.text.trim(),
    );

    if (!mounted) return;
    setState(() => _submitting = false);

    if (res['success'] == true) {
      Navigator.pop(context);
      await widget.onRefresh();
      widget.onNotify(
        widget.isSwahili ? 'Ripoti ya kuvunjika imetumwa kwa Meneja.' : 'Breakage logged — awaiting Manager PIN approval.',
      );
    } else {
      widget.onNotify(res['error']?.toString() ?? 'Breakage failed', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;

    return AlertDialog(
      backgroundColor: BarClassic.surface,
      shape: RoundedRectangleBorder(borderRadius: AppRadius.radiusMd, side: const BorderSide(color: BarClassic.border)),
      title: Text(
        sw ? 'Ripoti Chupa Iliyovunjika / Kumwagika' : 'Report Breakage / Spillage',
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
      ),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              value: _selectedProductId,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: sw ? 'Bidhaa' : 'Product',
                isDense: true,
                border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
              ),
              items: widget.stationItems
                  .map((p) => DropdownMenuItem(value: p.id, child: Text(p.name, style: const TextStyle(fontSize: 12.5))))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _selectedProductId = v);
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _qtyCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: sw ? 'Idadi ya Chupa' : 'Quantity',
                isDense: true,
                border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _reasonCtrl,
              decoration: InputDecoration(
                labelText: sw ? 'Sababu (Lazima)' : 'Reason / Circumstance',
                isDense: true,
                border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(sw ? 'Ghairi' : 'Cancel')),
        ElevatedButton(
          onPressed: _submitting ? null : _submit,
          style: ElevatedButton.styleFrom(backgroundColor: AppColors.dangerRed, foregroundColor: Colors.white, elevation: 0),
          child: Text(sw ? 'Tuma Ripoti' : 'Submit Claim'),
        ),
      ],
    );
  }
}
