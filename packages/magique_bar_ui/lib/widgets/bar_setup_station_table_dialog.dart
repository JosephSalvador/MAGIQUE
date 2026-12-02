import 'package:flutter/material.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import '../bar_ui_kit.dart';

/// Clean setup modal to create Bar Counters (Stations) or Floor Zones & Tables.
class BarSetupStationTableDialog extends StatefulWidget {
  final String businessUnitId;
  final bool isSwahili;
  final Future<void> Function() onSuccess;
  final void Function(String message, {bool isError}) onNotify;

  const BarSetupStationTableDialog({
    super.key,
    required this.businessUnitId,
    required this.isSwahili,
    required this.onSuccess,
    required this.onNotify,
  });

  static Future<void> show({
    required BuildContext context,
    required String businessUnitId,
    required bool isSwahili,
    required Future<void> Function() onSuccess,
    required void Function(String message, {bool isError}) onNotify,
  }) {
    return showDialog(
      context: context,
      builder: (_) => BarSetupStationTableDialog(
        businessUnitId: businessUnitId,
        isSwahili: isSwahili,
        onSuccess: onSuccess,
        onNotify: onNotify,
      ),
    );
  }

  @override
  State<BarSetupStationTableDialog> createState() => _BarSetupStationTableDialogState();
}

class _BarSetupStationTableDialogState extends State<BarSetupStationTableDialog> {
  int _tab = 0; // 0: Counter/Station, 1: Floor Zone & Tables

  // Counter fields
  final _stnNameCtrl = TextEditingController();
  final _stnCodeCtrl = TextEditingController();
  String _stationType = 'LocalBeerAndSoda';
  bool _tracksStock = true;
  bool _independentSettlement = false;

  // Zone/Tables fields
  final _zoneNameCtrl = TextEditingController(text: 'Main Lounge');
  final _zoneCodeCtrl = TextEditingController(text: 'ZN-MAIN');
  final _prefixCtrl = TextEditingController(text: 'T');
  final _tableCountCtrl = TextEditingController(text: '6');
  String _zonePaymentMode = 'PayFirst';

  bool _submitting = false;

  @override
  void dispose() {
    _stnNameCtrl.dispose();
    _stnCodeCtrl.dispose();
    _zoneNameCtrl.dispose();
    _zoneCodeCtrl.dispose();
    _prefixCtrl.dispose();
    _tableCountCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final sw = widget.isSwahili;
    setState(() => _submitting = true);

    Map<String, dynamic> res;
    if (_tab == 0) {
      final name = _stnNameCtrl.text.trim();
      if (name.isEmpty) {
        setState(() => _submitting = false);
        widget.onNotify(sw ? 'Weka jina la kaunta.' : 'Counter name is required.', isError: true);
        return;
      }
      final code = _stnCodeCtrl.text.trim().isNotEmpty
          ? _stnCodeCtrl.text.trim().toUpperCase()
          : 'STN-${DateTime.now().millisecondsSinceEpoch.toString().substring(8)}';

      res = await ApiService.createBarStation(
        businessUnitId: widget.businessUnitId,
        code: code,
        name: name,
        stationType: _stationType,
        tracksStock: _tracksStock,
        isIndependentSettlement: _independentSettlement,
      );
    } else {
      final name = _zoneNameCtrl.text.trim();
      if (name.isEmpty) {
        setState(() => _submitting = false);
        widget.onNotify(sw ? 'Weka jina la eneo (Zone).' : 'Zone name is required.', isError: true);
        return;
      }
      final code = _zoneCodeCtrl.text.trim().isNotEmpty
          ? _zoneCodeCtrl.text.trim().toUpperCase()
          : 'ZN-${DateTime.now().millisecondsSinceEpoch.toString().substring(8)}';

      res = await ApiService.createBarZone(
        businessUnitId: widget.businessUnitId,
        code: code,
        name: name,
        paymentMode: _zonePaymentMode,
        tableCount: int.tryParse(_tableCountCtrl.text.trim()) ?? 4,
        tablePrefix: _prefixCtrl.text.trim().isEmpty ? 'T' : _prefixCtrl.text.trim(),
      );
    }

    if (!mounted) return;
    setState(() => _submitting = false);

    if (res['success'] == true) {
      Navigator.pop(context);
      await widget.onSuccess();
      widget.onNotify(
        _tab == 0
            ? (sw ? 'Kaunta mpya imeongezwa!' : 'Bar counter station added!')
            : (sw ? 'Eneo na meza zimeongezwa!' : 'Floor zone & tables created!'),
      );
    } else {
      widget.onNotify(res['error']?.toString() ?? 'Setup failed', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;

    return AlertDialog(
      backgroundColor: BarClassic.surface,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.radiusMd,
        side: const BorderSide(color: BarClassic.border),
      ),
      title: Text(
        sw ? 'Mpangilio wa Kaunta & Meza' : 'Setup Counters & Floor Tables',
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
      ),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SegmentedButton<int>(
              segments: [
                ButtonSegment(value: 0, label: Text(sw ? 'Ongeza Kaunta' : 'Add Counter')),
                ButtonSegment(value: 1, label: Text(sw ? 'Eneo & Meza' : 'Zone & Tables')),
              ],
              selected: {_tab},
              onSelectionChanged: (s) => setState(() => _tab = s.first),
            ),
            const SizedBox(height: 16),
            if (_tab == 0) ...[
              TextField(
                controller: _stnNameCtrl,
                decoration: InputDecoration(
                  labelText: sw ? 'Jina la Kaunta *' : 'Counter Name *',
                  hintText: 'e.g. Main Bar, VIP Lounge Bar, Kitchen',
                  isDense: true,
                  border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _stnCodeCtrl,
                      decoration: InputDecoration(
                        labelText: sw ? 'Msimbo' : 'Code',
                        hintText: 'STN-MAIN',
                        isDense: true,
                        border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _stationType,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: sw ? 'Aina' : 'Station Type',
                        isDense: true,
                        border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'LocalBeerAndSoda', child: Text('Beer & Soda')),
                        DropdownMenuItem(value: 'Spirits', child: Text('Spirits & Wine')),
                        DropdownMenuItem(value: 'Cocktail', child: Text('Cocktail Bar')),
                        DropdownMenuItem(value: 'VipBar', child: Text('VIP Bar')),
                        DropdownMenuItem(value: 'Kitchen', child: Text('Kitchen / Jiko')),
                        DropdownMenuItem(value: 'Chipsi', child: Text('Chipsi / Grill')),
                        DropdownMenuItem(value: 'Shisha', child: Text('Shisha')),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _stationType = v);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(sw ? 'Fuatilia Stoo ya Kaunta Hii' : 'Track Counter Stock & Handover', style: const TextStyle(fontSize: 12.5)),
                value: _tracksStock,
                onChanged: (v) => setState(() => _tracksStock = v),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(sw ? 'Hesabu Zinajitegemea (Vendor/Kitchen)' : 'Independent Revenue Settlement', style: const TextStyle(fontSize: 12.5)),
                value: _independentSettlement,
                onChanged: (v) => setState(() => _independentSettlement = v),
              ),
            ] else ...[
              TextField(
                controller: _zoneNameCtrl,
                decoration: InputDecoration(
                  labelText: sw ? 'Jina la Eneo *' : 'Zone Name *',
                  hintText: 'e.g. Main Floor, VIP Lounge, Garden',
                  isDense: true,
                  border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _prefixCtrl,
                      decoration: InputDecoration(
                        labelText: sw ? 'Kiambishi Meza' : 'Table Prefix',
                        hintText: 'T or VIP',
                        isDense: true,
                        border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _tableCountCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: sw ? 'Idadi ya Meza' : 'Number of Tables',
                        isDense: true,
                        border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: _zonePaymentMode,
                decoration: InputDecoration(
                  labelText: sw ? 'Mfumo wa Malipo' : 'Payment Policy',
                  isDense: true,
                  border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
                ),
                items: [
                  DropdownMenuItem(value: 'PayFirst', child: Text(sw ? 'Pay-First (Lipa Kabla ya Mzigo)' : 'Pay-First (Cashier Gate)')),
                  DropdownMenuItem(value: 'OpenTab', child: Text(sw ? 'Open Tab (VIP / Lipa Baadae)' : 'Open Tab (Pay Later)')),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _zonePaymentMode = v);
                },
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.pop(context),
          child: Text(sw ? 'Ghairi' : 'Cancel'),
        ),
        ElevatedButton(
          onPressed: _submitting ? null : _submit,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primaryBlue,
            foregroundColor: Colors.white,
            elevation: 0,
          ),
          child: Text(_submitting ? '...' : (sw ? 'Hifadhi' : 'Save Setup')),
        ),
      ],
    );
  }
}
