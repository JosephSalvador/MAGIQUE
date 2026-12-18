import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:magique_core/magique_core.dart';
import 'package:magique_hardware/magique_hardware.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/shared/widgets/common_widgets.dart';

/// Enterprise direct APK distribution & QR download dialog (Toast POS / Odoo pattern).
/// Accessible both pre-login (for new terminal provisioning) and inside Portal sidebar.
class MobileDownloadsDialog extends StatefulWidget {
  final bool isSwahili;
  final AppReleasesCatalog? initialCatalog;
  final Future<AppReleasesCatalog> Function()? loadCatalog;

  const MobileDownloadsDialog({
    super.key,
    required this.isSwahili,
    this.initialCatalog,
    this.loadCatalog,
  });

  static Future<void> show(
    BuildContext context, {
    required bool isSwahili,
    AppReleasesCatalog? initialCatalog,
    Future<AppReleasesCatalog> Function()? loadCatalog,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => MobileDownloadsDialog(
        isSwahili: isSwahili,
        initialCatalog: initialCatalog,
        loadCatalog: loadCatalog,
      ),
    );
  }

  @override
  State<MobileDownloadsDialog> createState() => _MobileDownloadsDialogState();
}

class _MobileDownloadsDialogState extends State<MobileDownloadsDialog> {
  late AppReleasesCatalog _catalog;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _catalog = widget.initialCatalog ?? AppReleasesCatalog.fallbackForBaseUrl(ApiService.baseUrl);
    if (widget.initialCatalog == null) {
      _refresh();
    }
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    final loader = widget.loadCatalog ?? ApiService.fetchMobileAppReleases;
    final loaded = await loader();
    if (!mounted) return;
    setState(() {
      _catalog = loaded;
      _loading = false;
    });
  }

  Future<void> _copyLink(String url, String label) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    AppToast.success(
      context,
      widget.isSwahili ? 'Kiungo kimenakiliwa' : 'Link copied',
    );
  }

  Future<void> _triggerApkDownload(AppReleaseItem item) async {
    final launched = platformOpenExternalUrl(
      item.downloadUrl,
      downloadFileName: '${item.appId}.apk',
    );
    if (!launched) {
      await _copyLink(item.downloadUrl, item.name);
      return;
    }
    if (!mounted) return;
    AppToast.info(
      context,
      widget.isSwahili ? 'Inapakua ${item.name}' : 'Downloading ${item.name}',
    );
  }

  Future<void> _openWebPortal(AppReleaseItem item) async {
    final launched = platformOpenExternalUrl(item.webUrl);
    if (!launched) {
      await _copyLink(item.webUrl, '${item.name} Web');
    }
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;
    final width = MediaQuery.sizeOf(context).width;
    final isCompact = width < 720;

    return Dialog(
      backgroundColor: AppColors.cardSurface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      insetPadding: EdgeInsets.symmetric(horizontal: isCompact ? 14 : 28, vertical: 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960, maxHeight: 740),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(sw),
            const Divider(height: 1, color: AppColors.borderLight),
            Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.all(isCompact ? 16 : 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 4),
                    Text('iPhone / iPad', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 6),
                    Text(sw
                        ? 'Fungua app.magiquegroup.com kwenye Safari. Bonyeza Shiriki → Ongeza kwenye Skrini ya Mwanzo → Washa “Open as Web App” ikiwa ipo → Ongeza.'
                        : 'Open app.magiquegroup.com in Safari. Tap Share → Add to Home Screen → enable “Open as Web App” if shown → Add.'),
                    TextButton.icon(
                      onPressed: () => _copyLink('https://app.magiquegroup.com/', 'Magique'),
                      icon: const Icon(Icons.copy),
                      label: Text(sw ? 'Nakili kiungo cha iPhone' : 'Copy iPhone link'),
                    ),
                    for (final app in _catalog.apps)
                      if (app.appId == 'magique-pos' && app.available)
                        FilledButton.icon(
                          onPressed: () => _triggerApkDownload(app),
                          icon: const Icon(Icons.android),
                          label: Text(sw ? 'Pakua POS kwa Android' : 'Download Android POS'),
                        ),
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      onPressed: () async {
                        final opened = await platformOpenExternalUrl(
                          'https://api.magiquegroup.com/api/v1/desktop/pos/setup',
                        );
                        if (!opened && context.mounted) {
                          AppToast.error(context, sw ? 'Imeshindikana kufungua download' : 'Could not open download');
                        }
                      },
                      icon: const Icon(Icons.desktop_windows_rounded),
                      label: Text(sw ? 'Pakua Magique Bar POS kwa Windows' : 'Download Magique Bar POS for Windows'),
                    ),
                    const SizedBox(height: 18),
                    _buildSideloadGuide(sw),
                    const SizedBox(height: 18),
                    if (_loading)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 14),
                        child: LinearProgressIndicator(minHeight: 3),
                      ),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final cols = constraints.maxWidth >= 820
                            ? 3
                            : (constraints.maxWidth >= 520 ? 2 : 1);
                        const spacing = 14.0;
                        final cardWidth = (constraints.maxWidth - spacing * (cols - 1)) / cols;
                        return Wrap(
                          spacing: spacing,
                          runSpacing: spacing,
                          children: _catalog.apps
                              .map(
                                (app) => SizedBox(
                                  width: cardWidth,
                                  child: _AppReleaseCard(
                                    item: app,
                                    isSwahili: sw,
                                    onDownloadApk: () => _triggerApkDownload(app),
                                    onCopyLink: () => _copyLink(app.downloadUrl, app.name),
                                    onOpenWeb: app.webUrl.isNotEmpty
                                        ? () => _openWebPortal(app)
                                        : null,
                                  ),
                                ),
                              )
                              .toList(growable: false),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(bool sw) {
    final isStaging = _catalog.channel.toLowerCase() != 'prod';
    final channelColor = isStaging ? AppColors.warningAmber : AppColors.successGreen;

    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 18, 16, 16),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppColors.primaryBlue.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.android_rounded, color: AppColors.primaryBlue, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  sw ? 'Programu za Simu' : 'Mobile Apps',
                  style: const TextStyle(
                    fontSize: 17.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                    letterSpacing: -0.3,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: channelColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: channelColor.withValues(alpha: 0.35)),
                  ),
                  child: Text(
                    isStaging ? (sw ? 'MAJARIBIO' : 'TEST') : (sw ? 'RASMI' : 'LIVE'),
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: channelColor,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: sw ? 'Sasisha' : 'Refresh',
            onPressed: _loading ? null : _refresh,
            icon: const Icon(Icons.refresh_rounded, color: AppColors.textSecondary, size: 20),
          ),
          IconButton(
            tooltip: sw ? 'Funga' : 'Close',
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close_rounded, color: AppColors.textSecondary, size: 20),
          ),
        ],
      ),
    );
  }

  Widget _buildSideloadGuide(bool sw) {
    final steps = sw
        ? const [
            '1. Pakua APK',
            '2. Ruhusu Kuweka',
            '3. Ingia',
          ]
        : const [
            '1. Download APK',
            '2. Allow Install',
            '3. Sign In',
          ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.primaryBlue.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.primaryBlue.withValues(alpha: 0.16)),
      ),
      child: Wrap(
        spacing: 18,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.android_rounded, size: 16, color: AppColors.primaryBlue),
              const SizedBox(width: 6),
              Text(
                sw ? 'Hatua za Android' : 'Android Steps',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primaryBlue,
                ),
              ),
            ],
          ),
          ...steps.map(
            (step) => Text(
              step,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AppReleaseCard extends StatelessWidget {
  final AppReleaseItem item;
  final bool isSwahili;
  final VoidCallback onDownloadApk;
  final VoidCallback onCopyLink;
  final VoidCallback? onOpenWeb;

  const _AppReleaseCard({
    required this.item,
    required this.isSwahili,
    required this.onDownloadApk,
    required this.onCopyLink,
    this.onOpenWeb,
  });

  @override
  Widget build(BuildContext context) {
    final (icon, accent) = switch (item.appId) {
      'magique-pos' => (Icons.point_of_sale_rounded, const Color(0xFF0F766E)),
      'magique-ops' => (Icons.qr_code_scanner_rounded, AppColors.primaryBlue),
      _ => (Icons.business_center_rounded, const Color(0xFF6D28D9)),
    };

    final statusColor = item.available ? AppColors.successGreen : AppColors.warningAmber;
    final statusLabel = item.available
        ? '${item.formattedSize} · ${isSwahili ? 'Tayari' : 'Ready'}'
        : (isSwahili ? 'Inasubiri' : 'Pending');

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppColors.workspaceBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: accent, size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      'v${item.version}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: statusColor.withValues(alpha: 0.25)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  item.available ? Icons.check_circle_rounded : Icons.schedule_rounded,
                  size: 13,
                  color: statusColor,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    statusLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: statusColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: QrMatrixWidget(
                data: item.downloadUrl,
                size: 102,
                quietZonePadding: 4,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            isSwahili ? 'Skani QR' : 'Scan QR',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11, color: AppColors.textMuted, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: item.available ? onDownloadApk : null,
                  icon: const Icon(Icons.download_rounded, size: 16),
                  label: Text(
                    isSwahili ? 'Pakua APK' : 'Download APK',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                tooltip: isSwahili ? 'Nakili' : 'Copy',
                onPressed: item.available ? onCopyLink : null,
                icon: const Icon(Icons.copy_rounded, size: 17, color: AppColors.textSecondary),
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.cardSurface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: const BorderSide(color: AppColors.borderLight),
                  ),
                ),
              ),
              if (onOpenWeb != null) ...[
                const SizedBox(width: 6),
                IconButton(
                  tooltip: isSwahili ? 'Fungua' : 'Open Web',
                  onPressed: onOpenWeb,
                  icon: const Icon(Icons.open_in_new_rounded, size: 17, color: AppColors.primaryBlue),
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.cardSurface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                      side: const BorderSide(color: AppColors.borderLight),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
