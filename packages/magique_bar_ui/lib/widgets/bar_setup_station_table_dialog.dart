import 'package:flutter/material.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';
import 'package:magique_ui/shared/design_system/magique_ui_components.dart';
import '../bar_ui_kit.dart';

/// Step-by-step Right Panel setup form for Counters or Floor Zones & Tables.
class BarSetupStationTableDialog extends StatefulWidget {
  final String businessUnitId;
  final bool isSwahili;
  final int initialTab;
  final bool lockTab;
  final Future<void> Function() onSuccess;
  final void Function(String message, {bool isError}) onNotify;

  const BarSetupStationTableDialog({
    super.key,
    required this.businessUnitId,
    required this.isSwahili,
    this.initialTab = 0,
    this.lockTab = false,
    required this.onSuccess,
    required this.onNotify,
  });

  static Future<void> show({
    required BuildContext context,
    required String businessUnitId,
    required bool isSwahili,
    int initialTab = 0,
    bool lockTab = false,
    required Future<void> Function() onSuccess,
    required void Function(String message, {bool isError}) onNotify,
  }) {
    return MagiqueFormPanel.show<void>(
      context: context,
      width: 540,
      builder: (_) => BarSetupStationTableDialog(
        businessUnitId: businessUnitId,
        isSwahili: isSwahili,
        initialTab: initialTab,
        lockTab: lockTab,
        onSuccess: onSuccess,
        onNotify: onNotify,
      ),
    );
  }

  @override
  State<BarSetupStationTableDialog> createState() =>
      _BarSetupStationTableDialogState();
}

class _BarSetupStationTableDialogState
    extends State<BarSetupStationTableDialog> {
  int _step = 0;
  String? _error;
  late int _tab; // 0: Counter/Station, 1: Zone & Tables

  @override
  void initState() {
    super.initState();
    _tab = widget.initialTab;
  }

  // Counter fields
  final _stnNameCtrl = TextEditingController();
  String _stationType = 'LocalBeerAndSoda';
  bool _tracksStock = true;
  bool _independentSettlement = false;

  // Zone/Tables fields
  final _zoneNameCtrl = TextEditingController(text: 'VIP Lounge');
  final _prefixCtrl = TextEditingController(text: 'VIP');
  String _zoneMode = 'TableTracked';
  String _zonePaymentMode = 'OpenTab';
  String _tablePrefix = 'VIP';
  int _tableCount = 6;

  bool _submitting = false;

  @override
  void dispose() {
    _stnNameCtrl.dispose();
    _zoneNameCtrl.dispose();
    _prefixCtrl.dispose();
    super.dispose();
  }

  void _applyPreset(
      String name, String prefix, String zoneMode, String payMode, int count) {
    setState(() {
      _zoneNameCtrl.text = name;
      _tablePrefix = prefix;
      _prefixCtrl.text = prefix;
      _zoneMode = zoneMode;
      _zonePaymentMode = payMode;
      _tableCount = count;
    });
  }

  void _handleNext() {
    final sw = widget.isSwahili;
    if (_tab == 0 && _stnNameCtrl.text.trim().isEmpty) {
      setState(() => _error =
          sw ? 'Weka jina la kaunta kwanza.' : 'Please enter counter name.');
      return;
    }
    if (_tab == 1 && _zoneNameCtrl.text.trim().isEmpty) {
      setState(() =>
          _error = sw ? 'Weka jina la eneo kwanza.' : 'Please enter zone name.');
      return;
    }
    setState(() {
      _error = null;
      _step = 1;
    });
  }

  Future<void> _submit() async {
    final sw = widget.isSwahili;
    setState(() {
      _submitting = true;
      _error = null;
    });

    Map<String, dynamic> res;
    if (_tab == 0) {
      final code =
          'STN-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
      res = await ApiService.createBarStation(
        businessUnitId: widget.businessUnitId,
        code: code,
        name: _stnNameCtrl.text.trim(),
        stationType: _stationType,
        tracksStock: _tracksStock,
        isIndependentSettlement: _independentSettlement,
      );
    } else {
      final code =
          'ZN-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
      res = await ApiService.createBarZone(
        businessUnitId: widget.businessUnitId,
        code: code,
        name: _zoneNameCtrl.text.trim(),
        paymentMode: _zonePaymentMode,
        tableCount: _zoneMode == 'TableFree' ? 0 : _tableCount,
        tablePrefix: _tablePrefix,
        zoneMode: _zoneMode,
      );
    }

    if (!mounted) return;
    setState(() => _submitting = false);

    if (res['success'] == true) {
      await widget.onSuccess();
      if (!mounted) return;
      setState(() => _step = 2);
      widget.onNotify(sw ? 'Imehifadhiwa' : 'Saved');
    } else {
      setState(() {
        _error = res['error']?.toString() ??
            (sw ? 'Imeshindwa kuhifadhi.' : 'Setup failed.');
      });
    }
  }

  Widget _policyCard({
    required String value,
    required String icon,
    required String title,
  }) {
    final active = _zonePaymentMode == value;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _zonePaymentMode = value),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          constraints: const BoxConstraints(minHeight: 50),
          padding: const EdgeInsets.all(12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? AppColors.primaryBlueTint : BarClassic.subtleSurface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: active ? AppColors.primaryBlue : BarClassic.border,
              width: active ? 1.8 : 1,
            ),
          ),
          child: Text('$icon  $title',
              style:
                  const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;

    return MagiqueStepFormScaffold(
      title: widget.lockTab
          ? (_tab == 0
              ? (sw ? 'Ongeza Kaunta / Jiko' : 'Add Counter / Kitchen')
              : (sw ? 'Ongeza Eneo, Meza / Vyumba' : 'Add Dining Area & Tables'))
          : (sw ? 'Ongeza Kaunta / Meza' : 'Setup Counter & Tables'),
      subtitle: sw
          ? 'Sanidi vituo vya mauzo au maeneo ya wageni na QR'
          : 'Configure selling counters or guest zones & tables',
      icon: Icons.storefront_rounded,
      iconColor: AppColors.primaryBlue,
      steps: sw
          ? const ['Chagua & Jina', 'Mipangilio', 'Tayari']
          : const ['Type & Name', 'Settings', 'Done'],
      nextLabel: sw ? 'Endelea' : 'Next',
      backLabel: sw ? 'Nyuma' : 'Back',
      currentStep: _step,
      errorMessage: _error,
      isSubmitting: _submitting,
      submitLabel: sw ? 'Hifadhi' : 'Save',
      addAnotherLabel: sw ? 'Ongeza Nyingine' : 'Add Another',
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
      onResetForAnother: () => setState(() {
        _step = 0;
        _error = null;
        _stnNameCtrl.clear();
      }),
      child: _buildStepBody(sw),
    );
  }

  Widget _buildStepBody(bool sw) {
    if (_step == 0) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!widget.lockTab) ...[
            SegmentedButton<int>(
              segments: [
                ButtonSegment(
                  value: 0,
                  label: Text(sw ? 'Ongeza Kaunta' : 'Add Counter'),
                ),
                ButtonSegment(
                  value: 1,
                  label: Text(sw ? 'Eneo & Meza' : 'Zone & Tables'),
                ),
              ],
              selected: {_tab},
              onSelectionChanged: (sel) => setState(() {
                _tab = sel.first;
                _error = null;
              }),
            ),
            const SizedBox(height: 18),
          ],
          if (_tab == 0) ...[
            TextField(
              controller: _stnNameCtrl,
              decoration: InputDecoration(
                labelText: sw ? 'Jina la Kaunta *' : 'Counter Name *',
                hintText: 'Main Bar, VIP, Jiko',
                border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
              ),
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              value: _stationType,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: sw ? 'Aina ya Kaunta' : 'Counter Type',
                border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
              ),
              items: [
                DropdownMenuItem(
                    value: 'LocalBeerAndSoda',
                    child: Text(sw ? '🍺 Bia & Soda' : '🍺 Beer & Soda')),
                DropdownMenuItem(
                    value: 'Spirits',
                    child: Text(sw ? '🥃 Vikali & Mvinyo' : '🥃 Spirits & Wine')),
                DropdownMenuItem(
                    value: 'Cocktail',
                    child: Text(sw ? '🍹 Kokteli' : '🍹 Cocktail')),
                DropdownMenuItem(
                    value: 'VipBar',
                    child: Text(sw ? '👑 Baa ya VIP' : '👑 VIP Bar')),
                DropdownMenuItem(
                    value: 'Kitchen', child: Text(sw ? '🍖 Jiko' : '🍖 Kitchen')),
                DropdownMenuItem(
                    value: 'Chipsi',
                    child: Text(sw ? '🍟 Chipsi' : '🍟 Fries')),
                const DropdownMenuItem(value: 'Shisha', child: Text('💨 Shisha')),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _stationType = v);
              },
            ),
          ] else ...[
            Text(
              sw ? 'Chagua Haraka' : 'Quick Preset',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: BarClassic.muted,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ActionChip(
                  label: Text(sw ? '🛋️ VIP (Meza 6)' : '🛋️ VIP (6 Tables)'),
                  onPressed: () =>
                      _applyPreset('VIP Lounge', 'VIP', 'TableTracked', 'OpenTab', 6),
                ),
                ActionChip(
                  label: Text(sw ? '🚶 Kaunta' : '🚶 Walk-In'),
                  onPressed: () =>
                      _applyPreset('Main Floor', 'T', 'TableFree', 'PayFirst', 0),
                ),
                ActionChip(
                  label: Text(sw ? '🌿 Garden (Meza 8)' : '🌿 Garden (8 Tables)'),
                  onPressed: () =>
                      _applyPreset('Garden', 'G', 'TableTracked', 'OpenTab', 8),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _zoneNameCtrl,
              decoration: InputDecoration(
                labelText: sw ? 'Jina la Eneo *' : 'Zone Name *',
                border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
              ),
            ),
          ],
        ],
      );
    }

    if (_step == 1) {
      if (_tab == 0) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: Text(sw ? 'Fuatilia Stoo ya Kaunta' : 'Track Counter Stock',
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
              subtitle: Text(
                sw
                    ? 'Punguza stoo moja kwa moja mauzo yakifanyika'
                    : 'Auto-deduct stock on every sale',
                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              value: _tracksStock,
              onChanged: (v) => setState(() => _tracksStock = v),
            ),
            const Divider(),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: Text(sw ? 'Hesabu Binafsi ya Fedha' : 'Separate Cash Settlement',
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
              subtitle: Text(
                sw
                    ? 'Kaunta hii itafunga zamu na hesabu yake pekee'
                    : 'This counter reconciles its own cash drawer',
                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              value: _independentSettlement,
              onChanged: (v) => setState(() => _independentSettlement = v),
            ),
          ],
        );
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: Text(
              sw ? 'Tumia Meza / Vyumba' : 'Use Tables / Rooms',
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              _zoneMode == 'TableFree'
                  ? (sw ? 'Huduma ya Kaunta / Walk-In' : 'Walk-In Mode')
                  : (sw ? 'Kadi za meza / vyumba kwenye ramani ya ukumbi' : 'Table / room cards on floor map'),
              style: const TextStyle(fontSize: 12, color: BarClassic.muted),
            ),
            value: _zoneMode == 'TableTracked',
            onChanged: (tracked) => setState(
                () => _zoneMode = tracked ? 'TableTracked' : 'TableFree'),
          ),
          if (_zoneMode == 'TableTracked') ...[
            const SizedBox(height: 12),
            TextField(
              controller: _prefixCtrl,
              textCapitalization: TextCapitalization.characters,
              onChanged: (v) {
                final clean = v.trim().toUpperCase();
                setState(() => _tablePrefix = clean.isEmpty ? 'T' : clean);
              },
              decoration: InputDecoration(
                labelText: sw ? 'Herufi za Meza / Chumba (mf. T, VIP, VVIP, R)' : 'Table / Room Prefix (e.g. T, VIP, VVIP, R)',
                hintText: 'VVIP',
                isDense: true,
                border: OutlineInputBorder(borderRadius: AppRadius.radiusSm),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final p in const ['T', 'VIP', 'VVIP', 'G', 'R'])
                  ChoiceChip(
                    showCheckmark: false,
                    label: Text(p, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                    selected: _tablePrefix.toUpperCase() == p,
                    selectedColor: AppColors.primaryBlue,
                    labelStyle: TextStyle(
                      color: _tablePrefix.toUpperCase() == p ? Colors.white : AppColors.textPrimary,
                    ),
                    onSelected: (_) => setState(() {
                      _tablePrefix = p;
                      _prefixCtrl.text = p;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            MagiqueQuickStepper(
              value: _tableCount,
              min: 1,
              max: 50,
              presets: const [4, 6, 10],
              additivePresets: false,
              label: sw ? 'Meza za mwanzo' : 'Initial tables',
              onChanged: (v) => setState(() => _tableCount = v),
            ),
            Text(sw ? 'Meza nyingine zitajitengeneza ukiandika namba wakati wa kuuza.' : 'More tables are created by number during service.'),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: BarClassic.subtleSurface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: BarClassic.border),
              ),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (int i = 1; i <= _tableCount && i <= 12; i++)
                    MagiqueStatusBadge.trafficLight(
                      status: '$_tablePrefix-${i.toString().padLeft(2, '0')}',
                      tone: TrafficLightTone.green,
                    ),
                  if (_tableCount > 12)
                    Text('+${_tableCount - 12}',
                        style: const TextStyle(
                            fontSize: 11, color: BarClassic.muted)),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          Text(
            sw ? 'Mtindo wa Malipo' : 'Payment Style',
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _policyCard(
                value: 'OpenTab',
                icon: '🧾',
                title: sw ? 'Fungua Bili' : 'Open Tab',
              ),
              const SizedBox(width: 8),
              _policyCard(
                value: 'PayFirst',
                icon: '💰',
                title: sw ? 'Lipa Kwanza' : 'Pay First',
              ),
            ],
          ),
        ],
      );
    }

    return MagiqueStepDoneView(
      title: _tab == 0
          ? (sw ? 'Kaunta Imeongezwa!' : 'Counter Added!')
          : (sw ? 'Eneo & Meza Zimeongezwa!' : 'Zone & Tables Added!'),
      subtitle: sw
          ? 'Sasa unaweza kuona na kuchapisha QR kwenye tab ya Kaunta, Meza & QR.'
          : 'Ready to use and print QR codes in the Counters & Tables tab.',
      summaryItems: _tab == 0
          ? [
              MapEntry(sw ? 'Kaunta' : 'Counter', _stnNameCtrl.text.trim()),
              MapEntry(sw ? 'Aina' : 'Type', _stationType),
            ]
          : [
              MapEntry(sw ? 'Eneo' : 'Zone', _zoneNameCtrl.text.trim()),
              MapEntry(sw ? 'Meza' : 'Tables',
                  _zoneMode == 'TableFree' ? 'Walk-In' : '$_tableCount'),
              MapEntry(
                sw ? 'Malipo' : 'Payment',
                _zonePaymentMode == 'OpenTab'
                    ? (sw ? 'Fungua Bili' : 'Open Tab')
                    : (sw ? 'Lipa Kwanza' : 'Pay First'),
              ),
            ],
    );
  }
}
