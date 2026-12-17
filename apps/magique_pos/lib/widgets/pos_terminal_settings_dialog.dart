import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:magique_core/magique_core.dart';
import 'package:magique_ui/magique_ui.dart';
import '../pos_brand_theme.dart';

/// Manager POS Terminal Settings Dialog:
/// - Mandatory Idle Auto-Lock Timeout (never blank, defaults to 60s)
/// - Auto-lock right after Muhudumu sends an order (optional)
/// - Unlink Terminal
class PosTerminalSettingsDialog extends StatefulWidget {
  final AppState state;

  const PosTerminalSettingsDialog({super.key, required this.state});

  static Future<void> show(BuildContext context, AppState state) {
    return showDialog<void>(
      context: context,
      builder: (_) => PosTerminalSettingsDialog(state: state),
    );
  }

  @override
  State<PosTerminalSettingsDialog> createState() => _PosTerminalSettingsDialogState();
}

class _PosTerminalSettingsDialogState extends State<PosTerminalSettingsDialog> {
  late int _selectedTimeout;
  late bool _lockAfterOrder;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _selectedTimeout = LocalFirstStorageService.sanitizePosIdleTimeout(
      widget.state.posIdleTimeoutSeconds,
    );
    _lockAfterOrder = widget.state.posLockAfterOrder;
  }

  String _labelForTimeout(int sec, bool sw) {
    switch (sec) {
      case 15:
        return '15s';
      case 30:
        return '30s';
      case 60:
        return '60s';
      case 120:
        return sw ? 'Dakika 2' : '2 min';
      case 300:
        return sw ? 'Dakika 5' : '5 min';
      case 0:
        return sw ? 'Zamu (Hakuna)' : 'Shift (Off)';
      default:
        return '60s';
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    await widget.state.setPosIdleTimeoutSeconds(_selectedTimeout);
    await widget.state.setPosLockAfterOrder(_lockAfterOrder);
    if (!mounted) return;
    final sw = widget.state.isSwahili;
    AppToast.success(
      context,
      sw ? 'Mipangilio ya POS imehifadhiwa' : 'POS terminal settings saved',
    );
    Navigator.of(context).pop();
  }

  Future<void> _unlinkTerminal() async {
    final sw = widget.state.isSwahili;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(sw ? 'Ondoa Muunganisho wa Mashine?' : 'Unlink This Terminal?'),
        content: Text(
          sw
              ? 'Mashine hii itahitaji kuingia kwa Barua Pepe ya Meneja tena kabla ya kuonyesha wahudumu.'
              : 'This terminal will require Manager Email/Password sign-in again before showing the staff grid.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(sw ? 'Ghairi' : 'Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.dangerRed, foregroundColor: Colors.white),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(sw ? 'Ondoa' : 'Unlink'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      Navigator.of(context).pop();
      await widget.state.unlinkPosTerminal();
    }
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.state.isSwahili;
    final isDark = widget.state.isPosDarkMode;
    final accent = PosBrandTheme.accent(isDark);
    final surface = PosBrandTheme.surface(isDark);
    final canvas = PosBrandTheme.canvas(isDark);
    final border = PosBrandTheme.border(isDark);
    final ink = PosBrandTheme.ink(isDark);
    final muted = PosBrandTheme.muted(isDark);

    return Dialog(
      backgroundColor: surface,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.radiusLg,
        side: BorderSide(color: border),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.timer_outlined, color: accent, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      sw ? 'Mipangilio ya Mashine ya POS' : 'POS Terminal Auto-Lock',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: ink),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close_rounded, color: muted),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                sw
                    ? 'Muda wa Kufunga Akaunti Kiotomatiki (haubaki wazi):'
                    : 'Idle Auto-Lock Timeout (never blank):',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: muted),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final sec in LocalFirstStorageService.allowedPosIdleTimeouts)
                    ChoiceChip(
                      selected: _selectedTimeout == sec,
                      onSelected: (_) => setState(() => _selectedTimeout = sec),
                      label: Text(
                        _labelForTimeout(sec, sw),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: _selectedTimeout == sec ? PosBrandTheme.onAccent(isDark) : ink,
                        ),
                      ),
                      selectedColor: accent,
                      backgroundColor: canvas,
                      side: BorderSide(color: border),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              SwitchListTile.adaptive(
                value: _lockAfterOrder,
                onChanged: (v) => setState(() => _lockAfterOrder = v),
                contentPadding: EdgeInsets.zero,
                activeTrackColor: accent,
                title: Text(
                  sw ? 'Funga baada ya Muhudumu kutuma oda' : 'Auto-lock right after Waiter sends order',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: ink),
                ),
                subtitle: Text(
                  sw ? 'Nzuri kwa mashine moja inayotumiwa na wengi' : 'Ideal when multiple staff share one POS',
                  style: TextStyle(fontSize: 11.5, color: muted),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  TextButton.icon(
                    onPressed: _saving ? null : _unlinkTerminal,
                    icon: const Icon(Icons.link_off_rounded, size: 16, color: Colors.redAccent),
                    label: Text(
                      sw ? 'Ondoa Mashine' : 'Unlink Terminal',
                      style: const TextStyle(color: Colors.redAccent, fontSize: 12),
                    ),
                  ),
                  const Spacer(),
                  ElevatedButton(
                    onPressed: _saving ? null : _save,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: PosBrandTheme.onAccent(isDark),
                    ),
                    child: Text(
                      sw ? 'Hifadhi' : 'Save',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Section 6: Customer QR Self-Order Table Hub Dialog.
class PosTableQrHubDialog extends StatelessWidget {
  final BarWorkspaceSnapshot snapshot;
  final bool isSwahili;
  final bool isDark;

  const PosTableQrHubDialog({
    super.key,
    required this.snapshot,
    required this.isSwahili,
    this.isDark = true,
  });

  static Future<void> show(
    BuildContext context, {
    required BarWorkspaceSnapshot snapshot,
    required bool isSwahili,
    bool isDark = true,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => PosTableQrHubDialog(snapshot: snapshot, isSwahili: isSwahili, isDark: isDark),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = PosBrandTheme.accent(isDark);
    final surface = PosBrandTheme.surface(isDark);
    final border = PosBrandTheme.border(isDark);
    final ink = PosBrandTheme.ink(isDark);
    final muted = PosBrandTheme.muted(isDark);
    final tables = snapshot.zones.expand((z) => z.tables).toList();

    return Dialog(
      backgroundColor: surface,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.radiusLg,
        side: BorderSide(color: border),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480, maxHeight: 520),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.qr_code_2_rounded, color: accent, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      isSwahili ? 'QR za Wateja (Kujihudumia)' : 'Customer QR Table Ordering',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: ink),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close_rounded, color: muted),
                  ),
                ],
              ),
              Text(
                isSwahili
                    ? 'Wateja wanaweza kuchanganua QR ya meza kuagiza moja kwa moja kwenda Ukarimu na Jikoni.'
                    : 'Customers scan their table QR to browse EN/SW menu and send orders directly to Hospitality & Kitchen.',
                style: TextStyle(fontSize: 12, color: muted),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: tables.isEmpty
                    ? Center(
                        child: Text(
                          isSwahili ? 'Hakuna meza zilizosajiliwa' : 'No venue tables configured yet',
                          style: TextStyle(color: muted),
                        ),
                      )
                    : ListView.separated(
                        itemCount: tables.length,
                        separatorBuilder: (_, __) => Divider(height: 1, color: border),
                        itemBuilder: (ctx, i) {
                          final t = tables[i];
                          final url = '${ApiService.baseUrl}/guest?token=${t.qrToken}';
                          return ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: CircleAvatar(
                              radius: 16,
                              backgroundColor: accent.withValues(alpha: 0.16),
                              child: Icon(Icons.table_restaurant_rounded, size: 16, color: accent),
                            ),
                            title: Text(
                              t.label,
                              style: TextStyle(fontWeight: FontWeight.w700, color: ink),
                            ),
                            subtitle: Text(
                              url,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11, color: muted),
                            ),
                            trailing: IconButton(
                              tooltip: isSwahili ? 'Nakili kiungo' : 'Copy QR Link',
                              icon: Icon(Icons.copy_rounded, size: 18, color: accent),
                              onPressed: () {
                                Clipboard.setData(ClipboardData(text: url));
                                AppToast.success(
                                  context,
                                  isSwahili ? 'Kiungo cha ${t.label} kimenakiliwa' : '${t.label} QR link copied',
                                );
                              },
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
