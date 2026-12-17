import 'package:flutter/material.dart';
import 'package:magique_core/core/models/bar_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';

/// Step-by-step Right Panel form for logging spillage / broken bottle incidents.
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
    return MagiqueFormPanel.show<void>(
      context: context,
      width: 500,
      builder: (_) => BreakageReportDialog(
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
  int _step = 0;
  String? _error;
  late String _selectedProductId;
  int _quantity = 1;
  final TextEditingController _reasonCtrl = TextEditingController();
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _selectedProductId =
        widget.stationItems.isNotEmpty ? widget.stationItems.first.id : '';
  }

  @override
  void dispose() {
    _reasonCtrl.dispose();
    super.dispose();
  }

  String get _selectedItemName {
    final found = widget.stationItems
        .where((p) => p.id == _selectedProductId)
        .firstOrNull;
    return found?.name ?? '—';
  }

  void _handleNext() {
    final sw = widget.isSwahili;
    if (_selectedProductId.isEmpty) {
      setState(() =>
          _error = sw ? 'Chagua bidhaa kwanza.' : 'Select a product first.');
      return;
    }
    setState(() {
      _error = null;
      _step = 1;
    });
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final sw = widget.isSwahili;
    if (_reasonCtrl.text.trim().isEmpty) {
      setState(() => _error = sw
          ? 'Weka sababu ya kuvunjika / kumwagika.'
          : 'Please enter a breakage reason.');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });

    final res = await ApiService.reportBarBreakage(
      barStationId: widget.stationId,
      barProductId: _selectedProductId,
      quantity: _quantity,
      reason: _reasonCtrl.text.trim(),
    );

    if (!mounted) return;
    setState(() => _submitting = false);

    if (res['success'] == true) {
      await widget.onRefresh();
      if (!mounted) return;
      setState(() => _step = 2);
      widget.onNotify(sw ? 'Ripoti imetumwa' : 'Breakage logged');
    } else {
      setState(() {
        _error = res['error']?.toString() ??
            (sw ? 'Imeshindwa kutuma ripoti.' : 'Failed to submit report.');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;

    return MagiqueStepFormScaffold(
      title: sw ? 'Ripoti Kuvunjika / Hasara' : 'Log Breakage',
      subtitle: sw
          ? 'Rekodi chupa iliyovunjika au kinywaji kilichomwagika'
          : 'Record damaged or spilled stock',
      icon: Icons.broken_image_outlined,
      iconColor: AppColors.dangerRed,
      steps: sw
          ? const ['Bidhaa & Idadi', 'Sababu', 'Tayari']
          : const ['Item & Qty', 'Reason', 'Done'],
      currentStep: _step,
      errorMessage: _error,
      isSubmitting: _submitting,
      submitLabel: sw ? 'Tuma Ripoti' : 'Submit Report',
      onClose: () => Navigator.of(context).pop(),
      onBack: () => setState(() {
        _error = null;
        _step = (_step - 1).clamp(0, 2);
      }),
      onStepTap: (idx) => setState(() {
        _error = null;
        _step = idx;
      }),
      onNext: _handleNext,
      onSubmit: _submit,
      child: _buildStepBody(sw),
    );
  }

  Widget _buildStepBody(bool sw) {
    if (_step == 0) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonFormField<String>(
            value: _selectedProductId.isEmpty ? null : _selectedProductId,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: sw ? 'Bidhaa *' : 'Item *',
              border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
            ),
            items: widget.stationItems
                .map((p) => DropdownMenuItem(
                    value: p.id,
                    child: Text(p.name, style: const TextStyle(fontSize: 13))))
                .toList(),
            onChanged: (v) {
              if (v != null) setState(() => _selectedProductId = v);
            },
          ),
          const SizedBox(height: 16),
          MagiqueQuickStepper(
            value: _quantity,
            min: 1,
            presets: const [1, 2, 5],
            label: sw ? 'Idadi Iliyoharibika' : 'Damaged Quantity',
            onChanged: (v) => setState(() => _quantity = v),
          ),
        ],
      );
    }

    if (_step == 1) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _reasonCtrl,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: sw ? 'Sababu *' : 'Reason *',
              hintText:
                  sw ? 'mf. Chupa imeanguka wakati wa huduma' : 'e.g. Dropped bottle during service',
              border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
            ),
          ),
        ],
      );
    }

    return MagiqueStepDoneView(
      title: sw ? 'Ripoti Imetumwa!' : 'Breakage Logged!',
      subtitle: sw
          ? 'Taarifa imewekwa kwenye kumbukumbu za ukaguzi.'
          : 'Recorded in the shift audit log.',
      summaryItems: [
        MapEntry(sw ? 'Bidhaa' : 'Item', _selectedItemName),
        MapEntry(sw ? 'Idadi' : 'Quantity', '$_quantity'),
        MapEntry(sw ? 'Sababu' : 'Reason', _reasonCtrl.text.trim()),
      ],
    );
  }
}
