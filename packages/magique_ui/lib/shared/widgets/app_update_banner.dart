import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:magique_core/magique_core.dart';
import '../../core/theme/app_theme.dart';

/// Non-intrusive banner shown inside companion Android apps (POS / Field Ops / Client)
/// when `/api/v1/downloads/apps` publishes a newer APK build, with direct in-app Android installer.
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
  bool _dismissed = false;
  bool _downloading = false;

  @override
  void initState() {
    super.initState();
    _checkForUpdate();
  }

  Future<void> _checkForUpdate() async {
    // This banner is strictly for Android APK releases; Windows Desktop uses its native MagiqueBar.exe updater.
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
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
    final item = _availableUpdate;
    if (_dismissed || item == null) return const SizedBox.shrink();

    final sw = widget.isSwahili;
    final bg = widget.darkMode ? const Color(0xFF1E3A8A) : AppColors.primaryBlue.withValues(alpha: 0.1);
    final fg = widget.darkMode ? Colors.white : AppColors.primaryBlue;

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
              _downloading
                  ? (sw ? 'Inapakua toleo v${item.version}...' : 'Downloading update v${item.version}...')
                  : (sw
                      ? 'Toleo jipya lipo (${item.name} v${item.version} · ${item.formattedSize})'
                      : 'Update ready (${item.name} v${item.version} · ${item.formattedSize})'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg),
            ),
          ),
          TextButton(
            onPressed: _downloading ? null : () => _downloadAndInstall(item),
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
