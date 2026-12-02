import 'package:flutter/material.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/theme/tokens/design_tokens.dart';

class _CommandEntry {
  final String id;
  final String title;
  final String subtitle;
  final String category;
  final IconData icon;
  final VoidCallback action;

  const _CommandEntry({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.category,
    required this.icon,
    required this.action,
  });
}

/// Linear/Stripe-grade `Ctrl+K` / `Cmd+K` Global Command Palette for rapid portal navigation
/// and instant lookup of assets, staff accounts, and business units.
class CommandPaletteDialog extends StatefulWidget {
  final AppState state;

  const CommandPaletteDialog({super.key, required this.state});

  static Future<void> show(BuildContext context, AppState state) {
    return showDialog<void>(
      context: context,
      barrierColor: const Color(0xFF0A1628).withValues(alpha: 0.48),
      builder: (ctx) => CommandPaletteDialog(state: state),
    );
  }

  @override
  State<CommandPaletteDialog> createState() => _CommandPaletteDialogState();
}

class _CommandPaletteDialogState extends State<CommandPaletteDialog> {
  final TextEditingController _queryCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _queryCtrl.dispose();
    super.dispose();
  }

  List<_CommandEntry> _buildEntries(BuildContext context) {
    final s = widget.state;
    final sw = s.isSwahili;
    final persona = s.currentPersona;
    final entries = <_CommandEntry>[];

    void addNav({
      required String id,
      required String title,
      required String subtitle,
      required IconData icon,
      required AppModule module,
      int subIndex = 0,
    }) {
      if (!persona.isGroupOwner && !persona.authorizedModules.contains(module)) {
        return;
      }
      entries.add(_CommandEntry(
        id: id,
        title: title,
        subtitle: subtitle,
        category: sw ? 'KURASA' : 'MODULES',
        icon: icon,
        action: () {
          s.navigateToModule(module);
          if (subIndex != 0) s.setSubScreen(subIndex);
        },
      ));
    }

    addNav(
      id: 'nav_hub',
      title: sw ? 'System Hub' : 'System Hub',
      subtitle: sw ? 'Muhtasari wa kampuni zote' : 'All business workspaces',
      icon: Icons.hub_outlined,
      module: AppModule.systemHub,
    );
    addNav(
      id: 'nav_exec',
      title: sw ? 'Executive Dashboard' : 'Executive Dashboard',
      subtitle: sw ? 'KPIs za mauzo, mali na deni' : 'Group revenue, valuation & KPIs',
      icon: Icons.analytics_outlined,
      module: AppModule.executiveDashboard,
    );
    addNav(
      id: 'nav_assets',
      title: sw ? 'Orodha ya Vifaa (Assets)' : 'Asset Registry',
      subtitle: sw ? 'Daftari la vifaa na barcode' : 'Inventory, QR stickers & dispatch',
      icon: Icons.inventory_2_outlined,
      module: AppModule.assetManagement,
    );
    addNav(
      id: 'nav_invoices',
      title: sw ? 'Ankara & Malipo (Invoices)' : 'Invoices & Billing',
      subtitle: sw ? 'Pipeline ya Ankara na wateja' : 'Commercial billing & AR ledger',
      icon: Icons.receipt_long_outlined,
      module: AppModule.invoiceManagement,
    );
    addNav(
      id: 'nav_invoice_new',
      title: sw ? 'Tengeneza Ankara Mpya' : 'Create New Invoice',
      subtitle: sw ? 'Fungua Stripe invoice composer' : 'Open Stripe invoice composer',
      icon: Icons.add_card_rounded,
      module: AppModule.invoiceManagement,
      subIndex: 6,
    );
    addNav(
      id: 'nav_bar',
      title: sw ? 'Usimamizi wa Bar (POS)' : 'Bar & Beverages POS',
      subtitle: sw ? 'Mauzo ya vinywaji, kaunta na shift' : 'Hospitality counters, BDS & shifts',
      icon: Icons.local_bar_outlined,
      module: AppModule.barInventory,
    );
    addNav(
      id: 'nav_users',
      title: sw ? 'Watumishi & Ruhusa (IAM)' : 'Users & Access Control',
      subtitle: sw ? 'Akaunti za wafanyakazi na usalama' : 'Roles, permissions & audit',
      icon: Icons.admin_panel_settings_outlined,
      module: AppModule.usersAccess,
    );
    addNav(
      id: 'nav_settings',
      title: sw ? 'Mipangilio ya Mfumo' : 'System Settings',
      subtitle: sw ? 'Vichapishi, kodi, na tawi' : 'Hardware printers, VAT & org config',
      icon: Icons.settings_outlined,
      module: AppModule.settings,
    );

    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return entries;

    final filtered = entries
        .where((e) =>
            e.title.toLowerCase().contains(q) ||
            e.subtitle.toLowerCase().contains(q))
        .toList();

    for (final a in s.visibleAssets) {
      if (a.name.toLowerCase().contains(q) ||
          a.displayTag.toLowerCase().contains(q) ||
          a.serialNumber.toLowerCase().contains(q)) {
        filtered.add(_CommandEntry(
          id: 'asset_${a.id}',
          title: '${a.displayTag} · ${a.name}',
          subtitle: '${a.category} · ${a.status}',
          category: sw ? 'VIFAA' : 'ASSETS',
          icon: Icons.qr_code_2_rounded,
          action: () => s.navigateToModule(AppModule.assetManagement),
        ));
        if (filtered.length >= 12) break;
      }
    }

    for (final bu in s.businessUnits) {
      if (bu.name.toLowerCase().contains(q)) {
        filtered.add(_CommandEntry(
          id: 'bu_${bu.id}',
          title: sw ? 'Chagua Tawi: ${bu.name}' : 'Switch Scope: ${bu.name}',
          subtitle: bu.officeLocation,
          category: sw ? 'MATAWI' : 'BRANCHES',
          icon: Icons.domain_rounded,
          action: () => s.selectBusinessUnit(bu.id),
        ));
      }
    }

    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.state.isSwahili;
    final results = _buildEntries(context);

    return Dialog(
      backgroundColor: AppColors.cardSurface,
      elevation: 16,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 48),
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.radiusXl,
        side: const BorderSide(color: AppColors.borderLight),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 460),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 10),
              child: Row(
                children: [
                  const Icon(Icons.search_rounded, size: 20, color: AppColors.primaryBlue),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _queryCtrl,
                      autofocus: true,
                      onChanged: (val) => setState(() => _query = val),
                      onSubmitted: (_) {
                        if (results.isNotEmpty) {
                          Navigator.of(context).pop();
                          results.first.action();
                        }
                      },
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                      decoration: InputDecoration(
                        isDense: true,
                        border: InputBorder.none,
                        hintText: sw
                            ? 'Andika ukurasa, stika ya kifaa (MQ-...), au tawi...'
                            : 'Jump to module, asset tag (MQ-...), or branch...',
                        hintStyle: const TextStyle(fontSize: 13.5, color: AppColors.textMuted),
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppColors.subtleSurface,
                      borderRadius: AppRadius.radiusSm,
                      border: Border.all(color: AppColors.borderLight),
                    ),
                    child: const Text(
                      'ESC',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: AppColors.borderLight),
            Flexible(
              child: results.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(28),
                      child: Center(
                        child: Text(
                          sw ? 'Hakuna matokeo yanayolingana.' : 'No matching commands or records.',
                          style: const TextStyle(fontSize: 13, color: AppColors.textMuted),
                        ),
                      ),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      itemCount: results.length,
                      separatorBuilder: (_, __) => const Divider(
                        height: 1,
                        indent: 52,
                        color: AppColors.borderLight,
                      ),
                      itemBuilder: (ctx, idx) {
                        final entry = results[idx];
                        return ListTile(
                          dense: true,
                          leading: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: AppColors.primaryBlueTint,
                              borderRadius: AppRadius.radiusMd,
                            ),
                            child: Icon(entry.icon, size: 17, color: AppColors.primaryBlue),
                          ),
                          title: Text(
                            entry.title,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          subtitle: Text(
                            entry.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                          ),
                          trailing: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.subtleSurface,
                              borderRadius: AppRadius.radiusPill,
                            ),
                            child: Text(
                              entry.category,
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                          onTap: () {
                            Navigator.of(context).pop();
                            entry.action();
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
