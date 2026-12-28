import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:magique_core/magique_core.dart';
import '../../core/theme/app_theme.dart';

/// Non-intrusive update banner shown inside:
/// - Companion Android apps (via `/api/v1/downloads/apps`), AND
/// - Windows Office POS (via the local LAN Office Server `/api/v1/downloads/office-pos/latest`),
///   with full SHA-256 verification and zero internet requirement on POS workstations.
class AppUpdateBanner extends StatefulWidget {
  final String appId;
  final bool isSwahili;
  final bool darkMode;

  const AppUpdateBanner({
    super.key,
    required this.appId,
    required this.isSwahili,
    this.darkMode = false,
  });

  @override
  State<AppUpdateBanner> createState() => _AppUpdateBannerState();
}

class _AppUpdateBannerState extends State<AppUpdateBanner> {
  AppReleaseItem? _availableUpdate;
  OfficePosUpdateInfo? _officeUpdate;
  bool _dismissed = false;
  bool _downloading = false;
  double _progress = 0;

  @override
  void initState() {
    super.initState();
    _checkForUpdate();
  }

  Future<void> _checkForUpdate() async {
    if (kIsWeb) return;
    if (defaultTargetPlatform == TargetPlatform.windows && widget.appId == 'magique-pos') {
      final update = await checkOfficePosUpdate(
        serverBaseUrl: ApiService.baseUrl,
        currentVersion: AppVersion.version,
      );
      if (!mounted || update == null) return;
      setState(() => _officeUpdate = update);
      return;
    }
    if (defaultTargetPlatform != TargetPlatform.android) return;
    final catalog = await ApiService.fetchMobileAppReleases();
    if (!mounted) return;
    final match = catalog.findApp(widget.appId);
    if (match != null && match.available && match.isNewerThan(AppVersion.version)) {
      setState(() => _availableUpdate = match);
    }
  }

  void _showMsg(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _installOfficeUpdate(OfficePosUpdateInfo update) async {
    if (_downloading) return;
    final sw = widget.isSwahili;
    setState(() {
      _downloading = true;
      _progress = 0;
    });
    try {
      final file = await downloadAndVerifyOfficePosInstaller(
        serverBaseUrl: ApiService.baseUrl,
        update: update,
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
      );
      if (!mounted) return;
      _showMsg(sw
          ? 'Sasisho v${update.version} limethibitishwa (SHA-256). Programu inajisasisha...'
          : 'Update v${update.version} verified (SHA-256). Restarting to install...');
      await launchVerifiedOfficePosInstaller(file);
    } on FormatException {
      if (!mounted) return;
      setState(() => _downloading = false);
      _showMsg(sw
          ? 'Faili ya sasisho haijathibitika (SHA-256). Jaribu tena au mjulishe IT.'
          : 'Update failed SHA-256 integrity check. Please retry or notify IT.');
    } catch (e) {
      if (!mounted) return;
      setState(() => _downloading = false);
      _showMsg(sw
          ? 'Imeshindwa kupakua sasisho kutoka server ya ofisini: $e'
          : 'Could not download update from office server: $e');
    }
  }

  Future<void> _downloadAndInstall(AppReleaseItem item) async {
    if (_downloading) return;
    final sw = widget.isSwahili;

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      setState(() => _downloading = true);
      final result = await platformDownloadAndInstallApk(
        item.downloadUrl,
        fileName: '${item.appId}-${item.version}.apk',
      );
      if (!mounted) return;
      setState(() => _downloading = false);

      if (result == 'INSTALLER_LAUNCHED') {
        _showMsg(sw
            ? 'Sasisho linafunguliwa — bonyeza Update kukamilisha.'
            : 'Update ready — tap Update in the Android installer prompt.');
        return;
      }
      if (result == 'PERMISSION_REQUIRED') {
        _showMsg(sw
            ? 'Ruhusu "Install unknown apps" kwenye Mipangilio, kisha bonyeza Update tena.'
            : 'Allow "Install unknown apps" once in Settings, then tap Update again.');
        return;
      }

      final openedBrowser = await platformOpenAndroidUrl(item.downloadUrl);
      if (openedBrowser) return;
    } else {
      final launched = platformOpenExternalUrl(
        item.downloadUrl,
        downloadFileName: '${item.appId}.apk',
      );
      if (launched) return;
    }

    await Clipboard.setData(ClipboardData(text: item.downloadUrl));
    _showMsg(sw
        ? 'Kiungo kipya cha APK kimenakiliwa.'
        : 'New APK link copied to clipboard.');
  }

  @override
  Widget build(BuildContext context) {
    final office = _officeUpdate;
    final item = _availableUpdate;
    if (_dismissed || (office == null && item == null)) return const SizedBox.shrink();

    final sw = widget.isSwahili;
    final bg = widget.darkMode ? const Color(0xFF1E3A8A) : AppColors.primaryBlue.withValues(alpha: 0.1);
    final fg = widget.darkMode ? Colors.white : AppColors.primaryBlue;

    final pct = (_progress * 100).round();
    final label = office != null
        ? (_downloading
            ? (sw
                ? 'Inapakua v${office.version}... ${pct > 0 ? '$pct%' : ''}'
                : 'Downloading v${office.version}... ${pct > 0 ? '$pct%' : ''}')
            : (sw
                ? 'Toleo jipya la POS lipo (v${office.version} · ${office.formattedSize})'
                : 'POS update ready on server (v${office.version} · ${office.formattedSize})'))
        : (_downloading
            ? (sw ? 'Inapakua toleo v${item!.version}...' : 'Downloading update v${item!.version}...')
            : (sw
                ? 'Toleo jipya lipo (${item!.name} v${item.version} · ${item.formattedSize})'
                : 'Update ready (${item!.name} v${item.version} · ${item.formattedSize})'));

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        border: Border(
          bottom: BorderSide(color: AppColors.primaryBlue.withValues(alpha: 0.25)),
        ),
      ),
      child: Row(
        children: [
          _downloading
              ? SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: fg),
                )
              : Icon(Icons.system_update_rounded, size: 17, color: fg),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg),
            ),
          ),
          TextButton(
            onPressed: _downloading
                ? null
                : () => office != null ? _installOfficeUpdate(office) : _downloadAndInstall(item!),
            child: Text(
              _downloading ? '...' : (sw ? 'Sasisha Sasa' : 'Update Now'),
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: fg),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: _downloading ? null : () => setState(() => _dismissed = true),
            icon: Icon(Icons.close_rounded, size: 16, color: fg),
          ),
        ],
      ),
    );
  }
}
