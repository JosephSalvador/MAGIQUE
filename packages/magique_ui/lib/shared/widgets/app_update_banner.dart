import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:magique_core/magique_core.dart';
import '../../core/theme/app_theme.dart';

/// Non-intrusive banner shown inside companion Android apps (POS / Field Ops)
/// when `/api/v1/downloads/apps` publishes a newer APK build.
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

  @override
  void initState() {
    super.initState();
    _checkForUpdate();
  }

  Future<void> _checkForUpdate() async {
    final catalog = await ApiService.fetchMobileAppReleases();
    if (!mounted) return;
    final match = catalog.findApp(widget.appId);
    if (match != null && match.available && match.isNewerThan(AppVersion.version)) {
      setState(() => _availableUpdate = match);
    }
  }

  Future<void> _download(AppReleaseItem item) async {
    final launched = platformOpenExternalUrl(
      item.downloadUrl,
      downloadFileName: '${item.appId}.apk',
    );
    if (!launched) {
      await Clipboard.setData(ClipboardData(text: item.downloadUrl));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.isSwahili
                ? 'Kiungo kipya cha APK kimenakiliwa.'
                : 'New APK link copied to clipboard.',
          ),
        ),
      );
    }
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
          Icon(Icons.system_update_rounded, size: 17, color: fg),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              sw
                  ? 'Toleo jipya linapatikana (${item.name} v${item.version} · ${item.formattedSize})'
                  : 'App update available (${item.name} v${item.version} · ${item.formattedSize})',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg),
            ),
          ),
          TextButton(
            onPressed: () => _download(item),
            child: Text(
              sw ? 'Pakua APK' : 'Download',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: fg),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: () => setState(() => _dismissed = true),
            icon: Icon(Icons.close_rounded, size: 16, color: fg),
          ),
        ],
      ),
    );
  }
}
