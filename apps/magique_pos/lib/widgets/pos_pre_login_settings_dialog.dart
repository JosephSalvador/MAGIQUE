import 'package:flutter/material.dart';
import 'package:magique_core/magique_core.dart';
import 'package:magique_hardware/magique_hardware.dart';
import '../pos_brand_theme.dart';

/// Basic pre-login device settings accessible directly from the POS sign-in
/// screen without requiring authentication (server URL, printer paper width,
/// language, and light/dark appearance).
class PosPreLoginSettingsDialog extends StatefulWidget {
  final AppState state;
  const PosPreLoginSettingsDialog({super.key, required this.state});

  static Future<void> show(BuildContext context, {required AppState state}) => showDialog<void>(
        context: context,
        builder: (_) => PosPreLoginSettingsDialog(state: state),
      );

  @override
  State<PosPreLoginSettingsDialog> createState() => _PosPreLoginSettingsDialogState();
}

class _PosPreLoginSettingsDialogState extends State<PosPreLoginSettingsDialog> {
  final _urlCtrl = TextEditingController();
  int _paperWidth = 80;
  String? _statusMsg;
  bool _statusOk = false;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    _urlCtrl.text = ApiService.baseUrl;
    _loadHardware();
  }

  Future<void> _loadHardware() async {
    final cfg = await WorkstationHardwareStore.instance.load();
    if (!mounted) return;
    setState(() => _paperWidth = cfg.receiptPaperWidthMm <= 60 ? 58 : 80);
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    super.dispose();
  }

  Future<void> _testServer() async {
    setState(() {
      _checking = true;
      _statusMsg = null;
    });
    final ok = await ApiService.apiReachable();
    if (!mounted) return;
    final sw = widget.state.isSwahili;
    setState(() {
      _checking = false;
      _statusOk = ok;
      _statusMsg = ok
          ? (sw ? 'Server inapatikana (Healthy)' : 'Server reachable (Healthy)')
          : (sw ? 'Server haifikiki. Kagua mtandao wa LAN.' : 'Server unreachable. Check LAN connection.');
    });
  }

  Future<void> _savePaperWidth(int width) async {
    final current = await WorkstationHardwareStore.instance.load();
    await WorkstationHardwareStore.instance.save(current.copyWith(receiptPaperWidthMm: width));
    if (!mounted) return;
    setState(() => _paperWidth = width);
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.state.isSwahili;
    final isDark = widget.state.isPosDarkMode;
    return AlertDialog(
      backgroundColor: PosBrandTheme.surface(isDark),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      title: Row(
        children: [
          const Icon(Icons.settings_outlined, color: Color(0xFF2563EB)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              sw ? 'Mipangilio ya Kifaa (Kabla ya Kuingia)' : 'Device Settings (Pre-Login)',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: PosBrandTheme.ink(isDark)),
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                sw ? 'Anwani ya Server ya Ofisi' : 'Office Server Endpoint',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: PosBrandTheme.muted(isDark)),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _urlCtrl,
                      readOnly: true,
                      decoration: InputDecoration(
                        isDense: true,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        prefixIcon: const Icon(Icons.dns_outlined, size: 18),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: _checking ? null : _testServer,
                    icon: _checking
                        ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.network_check_rounded, size: 18),
                    label: Text(sw ? 'Jaribu' : 'Test'),
                  ),
                ],
              ),
              if (_statusMsg != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: _statusOk ? const Color(0xFFECFDF5) : const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _statusOk ? const Color(0xFF6EE7B7) : const Color(0xFFFCA5A5)),
                  ),
                  child: Text(
                    _statusMsg!,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _statusOk ? const Color(0xFF065F46) : const Color(0xFF991B1B),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Text(
                sw ? 'Ukubwa wa Karatasi ya Risiti' : 'Thermal Receipt Paper Width',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: PosBrandTheme.muted(isDark)),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      label: const Center(child: Text('58mm Compact')),
                      selected: _paperWidth == 58,
                      onSelected: (_) => _savePaperWidth(58),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ChoiceChip(
                      label: const Center(child: Text('80mm Standard')),
                      selected: _paperWidth == 80,
                      onSelected: (_) => _savePaperWidth(80),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                sw ? 'Lugha na Mwonekano' : 'Language & Display',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: PosBrandTheme.muted(isDark)),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        widget.state.setLanguage(sw ? AppLanguage.english : AppLanguage.swahili);
                        setState(() {});
                      },
                      icon: const Icon(Icons.translate_rounded, size: 18),
                      label: Text(sw ? 'Badili: English' : 'Switch: Kiswahili'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        widget.state.togglePosDarkMode();
                        setState(() {});
                      },
                      icon: Icon(isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined, size: 18),
                      label: Text(isDark ? (sw ? 'Mwanga' : 'Light') : (sw ? 'Giza' : 'Dark')),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(sw ? 'Funga' : 'Close'),
        ),
      ],
    );
  }
}
