import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:magique_core/magique_core.dart';
import 'package:magique_core/core/services/bar_offline_till.dart';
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
  bool _updatingApp = false;
  bool _preparingOffline = false;
  String? _offlinePreparationStep;

  Future<void> _configureServer() async {
    final saved = await ApiService.savedPosServerAddress();
    if (!mounted) return;
    var address = saved ?? '';
    String? error;
    var testing = false;
    String? testResult;
    final sw = widget.state.isSwahili;
    final result = await showDialog<String>(context: context, builder: (dialog) => StatefulBuilder(
      builder: (context, update) => AlertDialog(
        title: Text(sw ? 'Server ya LAN' : 'LAN server'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextFormField(initialValue: address, onChanged: (v) { address = v; update(() { error = null; testResult = null; }); },
            decoration: InputDecoration(labelText: 'HTTPS URL', hintText: 'https://pos.example.local',
              helperText: sw ? 'Acha wazi kutumia cloud.' : 'Leave empty to use cloud.', errorText: error)),
          const SizedBox(height: 12),
          if (testResult != null) Text(testResult!),
        ]),
        actions: [TextButton(onPressed: () => Navigator.pop(dialog), child: Text(sw ? 'Ghairi' : 'Cancel')),
          TextButton(onPressed: testing ? null : () async {
            final candidate = address.trim();
            update(() { testing = true; testResult = null; });
            final failure = await ApiService.testPosServerAddress(candidate);
            if (!dialog.mounted) return;
            update(() { testing = false; testResult = failure ??
              (sw ? 'Server inapatikana.' : 'Server reachable.'); });
          }, child: Text(testing ? '...' : (sw ? 'Pima' : 'Test'))),
          FilledButton(onPressed: testing ? null : () {
            final value = address.trim();
            if (value.isNotEmpty && !ApiService.validPosServerAddress(value)) {
              update(() => error = sw ? 'Weka anwani sahihi ya HTTPS' : 'Enter a valid HTTPS address');
              return;
            }
            Navigator.pop(dialog, value);
          }, child: Text(sw ? 'Hifadhi' : 'Save'))],
      )));
    if (!mounted || result == null) return;
    await ApiService.savePosServerAddress(result);
    if (mounted) AppToast.info(context, sw ? 'Funga na ufungue POS tena kubadili server.' : 'Restart POS to change server.');
  }

  Future<void> _prepareOffline() async {
    if (_preparingOffline) return;
    final unit = widget.state.posBusinessUnitId ?? widget.state.selectedBusinessUnitId ??
        widget.state.currentPersona.businessUnitId;
    final sw = widget.state.isSwahili;
    if (unit == null || unit.isEmpty) {
      AppToast.error(context, sw ? 'Chagua lounge kwanza' : 'Select a lounge first');
      return;
    }
    final pin = await showDialog<String>(context: context, builder: (context) {
      var entered = '';
      return AlertDialog(
        title: Text(sw ? 'Thibitisha kwa PIN ya msimamizi' : 'Confirm with manager PIN'),
        content: TextField(
          autofocus: true, obscureText: true, keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
          onChanged: (value) => entered = value,
          onSubmitted: (value) { if (value.length == 4) Navigator.pop(context, value); },
          decoration: const InputDecoration(labelText: 'PIN'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(sw ? 'Ghairi' : 'Cancel')),
          FilledButton(onPressed: () { if (entered.length == 4) Navigator.pop(context, entered); },
            child: Text(sw ? 'Endelea' : 'Continue')),
        ],
      );
    });
    if (!mounted || pin == null) return;
    final state = widget.state;
    state.beginPosBackgroundOperation();
    setState(() {
      _preparingOffline = true;
      _offlinePreparationStep = sw ? 'Inapakua taarifa za POS…' : 'Downloading POS data…';
    });
    try {
      final result = await BarOfflineTill.instance.prepareOffline(unit, pin);
      if (mounted) setState(() => _offlinePreparationStep =
          sw ? 'Inahifadhi taarifa za wafanyakazi…' : 'Saving staff access…');
      await state.cachePreparedPosStaff(
        (result['roster'] as List).cast<Map<String, dynamic>>());
      if (!mounted) return;
      setState(() => _offlinePreparationStep =
          sw ? 'Inaandaa stock ya offline…' : 'Preparing offline stock…');
      await _allocateOfflineStock(unit, pin);
      if (!mounted) return;
      final n = result['enrolled'];
      AppToast.info(context, sw
        ? 'POS iko tayari offline. Wafanyakazi: $n.'
        : 'POS ready offline. Staff prepared: $n.');
    } catch (e) {
      if (mounted) AppToast.error(context, e.toString());
    } finally {
      state.endPosBackgroundOperation();
      if (mounted) setState(() {
        _preparingOffline = false;
        _offlinePreparationStep = null;
      });
    }
  }

  Future<void> _allocateOfflineStock(String unit, String pin) async {
    final response = await ApiService.offlineStockSources(unit);
    if (!mounted) return;
    final sources = (response['sources'] as List).cast<Map<String, dynamic>>();
    final quantities = <String, int>{};
    var query = '';
    final sw = widget.state.isSwahili;
    final selection = await showDialog<List<Map<String, dynamic>>>(context: context,
      builder: (dialog) => StatefulBuilder(builder: (context, update) {
        final visible = sources.where((s) => '${s['name']} ${s['stationName']}'.toLowerCase().contains(query)).toList();
        return AlertDialog(
          title: Text(sw ? 'Stock ya POS hii kwa offline' : 'Offline stock for this POS'),
          content: SizedBox(width: 650, height: 480, child: Column(children: [
            Text(sw ? 'Weka kiasi cha kuongeza. Stock iliyotengwa haitauzwa na POS nyingine.'
              : 'Enter quantities to add. Other terminals cannot sell this reserved stock.'),
            TextField(onChanged: (value) => update(() => query = value.toLowerCase()),
              decoration: InputDecoration(prefixIcon: const Icon(Icons.search), labelText: sw ? 'Tafuta bidhaa au kaunta' : 'Search product or counter')),
            Expanded(child: ListView.builder(itemCount: visible.length, itemBuilder: (_, index) {
              final row = visible[index];
              final id = row['sourceId'] as String;
              return ListTile(key: ValueKey(id), title: Text(row['name'] as String),
                subtitle: Text('${row['stationName']} · ${sw ? 'Inapatikana' : 'Available'} ${row['available']}'),
                trailing: SizedBox(width: 100, child: TextFormField(key: ValueKey('quantity-$id'),
                  initialValue: quantities[id]?.toString() ?? '', keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (value) => quantities[id] = int.tryParse(value) ?? 0,
                  decoration: InputDecoration(labelText: sw ? 'Ongeza' : 'Add'))));
            })),
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialog), child: Text(sw ? 'Baadaye' : 'Later')),
            TextButton(onPressed: () => Navigator.pop(dialog, <Map<String, dynamic>>[{'release': true}]),
              child: Text(sw ? 'Rudisha stock iliyobaki' : 'Release remaining stock')),
            FilledButton(onPressed: () => Navigator.pop(dialog, quantities.entries.where((e) => e.value > 0)
              .map((e) => <String, dynamic>{'sourceId': e.key, 'units': e.value}).toList()),
              child: Text(sw ? 'Hifadhi allocation' : 'Save allocation')),
          ],
        );
      }));
    if (selection == null) return;
    final release = selection.length == 1 && selection.first['release'] == true;
    await BarOfflineTill.instance.allocateStock(unit, pin, release ? [] : selection, release: release);
  }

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

  Future<void> _forceUpdateApp() async {
    if (_updatingApp) return;
    widget.state.beginPosBackgroundOperation();
    final sw = widget.state.isSwahili;
    setState(() => _updatingApp = true);
    try {
      // 1-Click Windows Desktop In-Place LAN Update (SHA-256 verified from Office Server)
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.windows) {
        final status = await platformForceUpdateDesktopPos(
          serverBaseUrl: ApiService.baseUrl,
          currentVersion: AppVersion.version,
        );
        if (!mounted) return;
        if (status == 'LAUNCHED') {
          AppToast.success(
            context,
            sw
                ? 'Sasisho limethibitishwa (SHA-256)... Programu itafunguka upya yenyewe.'
                : 'Update verified (SHA-256)... App will restart automatically.',
          );
          return;
        }
        if (status == 'UP_TO_DATE') {
          AppToast.info(
            context,
            sw ? 'POS tayari ina toleo jipya zaidi (v${AppVersion.version}).' : 'POS is already up to date (v${AppVersion.version}).',
          );
          return;
        }
        if (status == 'NO_UPDATE_ON_SERVER') {
          AppToast.info(
            context,
            sw ? 'Hakuna sasisho jipya kwenye server ya ofisini kwa sasa.' : 'No newer POS update is staged on the office server yet.',
          );
          return;
        }
        if (status != null && status.startsWith('ERROR:')) {
          AppToast.error(
            context,
            sw ? 'Sasisho limeshindikana: ${status.substring(6)}' : 'Update failed: ${status.substring(6)}',
          );
          return;
        }
        if (status == 'RESET_ONLY') {
          AppToast.info(
            context,
            sw
                ? 'Sasisho limewezeshwa — funga na ufungue tena Magique Bar POS.'
                : 'Update check unlocked — close and reopen Magique Bar POS.',
          );
          return;
        }
      }

      final catalog = await ApiService.fetchMobileAppReleases();
      final posRelease = catalog.apps.where((a) => a.appId == 'magique-pos').firstOrNull;
      final downloadUrl = (posRelease != null && posRelease.downloadUrl.isNotEmpty)
          ? posRelease.downloadUrl
          : '${ApiService.baseUrl}/api/v1/downloads/apk/magique-pos';

      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        final result = await platformDownloadAndInstallApk(
          downloadUrl,
          fileName: 'magique-pos-latest.apk',
        );
        if (!mounted) return;
        if (result == 'INSTALLER_LAUNCHED') {
          AppToast.success(
            context,
            sw ? 'Sasisho limepakuliwa — thibitisha usakinishaji' : 'Update downloaded — confirm install prompt',
          );
        } else if (result == 'PERMISSION_REQUIRED') {
          AppToast.warning(
            context,
            sw ? 'Ruhusu usakinishaji wa programu kwenye mipangilio ya Android' : 'Enable "Install unknown apps" permission in Android settings',
          );
        } else {
          await platformOpenAndroidUrl(downloadUrl);
          if (!mounted) return;
          AppToast.info(
            context,
            sw ? 'Inafungua kiungo cha kupakua sasisho...' : 'Opening update download link...',
          );
        }
      } else {
        final desktopUrl = 'https://app.magiquegroup.com/downloads/magique-pos-setup.exe';
        final targetUrl = kIsWeb ? 'https://app.magiquegroup.com' : desktopUrl;
        final opened = platformOpenExternalUrl(
          targetUrl,
          downloadFileName: kIsWeb ? null : 'magique-pos-setup.exe',
        );
        if (!opened) {
          await Clipboard.setData(ClipboardData(text: targetUrl));
        }
        if (!mounted) return;
        AppToast.success(
          context,
          opened
              ? (sw ? 'Inapakua toleo jipya la POS...' : 'Opening latest POS update...')
              : (sw
                  ? 'Kiungo cha sasisho kimenakiliwa: $targetUrl'
                  : 'Update installer link copied: $targetUrl'),
        );
      }
    } catch (_) {
      if (mounted) {
        AppToast.error(
          context,
          sw ? 'Imeshindwa kuangalia sasisho' : 'Failed to check for updates',
        );
      }
    } finally {
      widget.state.endPosBackgroundOperation();
      if (mounted) setState(() => _updatingApp = false);
    }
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
                      sw ? 'Mipangilio ya Mashine ya POS' : 'POS Terminal Settings',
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
              OutlinedButton.icon(onPressed: _configureServer, icon: const Icon(Icons.lan_outlined),
                label: Text(sw ? 'Server ya LAN' : 'LAN server')),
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
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: canvas,
                  borderRadius: AppRadius.radiusMd,
                  border: Border.all(color: border),
                ),
                child: Row(
                  children: [
                    Icon(Icons.system_update_alt_rounded, size: 18, color: accent),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            sw ? 'Toleo la Programu ya POS' : 'POS App Version',
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: ink),
                          ),
                          Text(
                            AppVersion.buildBadge,
                            style: TextStyle(fontSize: 11, color: muted),
                          ),
                        ],
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: _updatingApp ? null : _forceUpdateApp,
                      icon: _updatingApp
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Icon(Icons.refresh_rounded, size: 15, color: accent),
                      label: Text(
                        _updatingApp
                            ? '...'
                            : (sw ? 'Sasisha Sasa' : 'Force Update'),
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: accent),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(onPressed: _preparingOffline ? null : _prepareOffline,
                icon: _preparingOffline ? const SizedBox(width: 18, height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.cloud_sync_outlined),
                label: Text(_offlinePreparationStep ??
                    (sw ? 'Andaa POS kwa offline' : 'Prepare POS for offline'))),
              if (_preparingOffline) ...[
                const SizedBox(height: 8),
                const LinearProgressIndicator(),
              ],
              const SizedBox(height: 6),
              Text(sw
                ? 'Andaa mara moja ukiwa online. Data na ruhusa zitasasishwa kiotomatiki.'
                : 'Prepare once while online. Data and authorizations refresh automatically.',
                style: TextStyle(fontSize: 11, color: muted)),
              const SizedBox(height: 10),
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
