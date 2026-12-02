import 'package:flutter/material.dart';
import 'package:magique_core/core/localization/app_strings.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_core/core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/responsive.dart';

/// Global Top Bar across Desktop, Tablet, and Mobile:
/// - Tablet/Mobile: Drawer Menu button + compact Logo + Company Scope + Search + EN/SW + Alerts + Account
/// - Desktop: Sidebar Collapse toggle + Company Scope + Quick Asset Search + EN/SW + Live Alerts + Account
class TopHeaderBar extends StatefulWidget {
  final AppState state;
  final VoidCallback? onOpenDrawer;
  final bool isSidebarCollapsed;
  final VoidCallback? onToggleSidebar;
  final VoidCallback? onOpenCommandPalette;

  const TopHeaderBar({
    super.key,
    required this.state,
    this.onOpenDrawer,
    this.isSidebarCollapsed = false,
    this.onToggleSidebar,
    this.onOpenCommandPalette,
  });

  @override
  State<TopHeaderBar> createState() => _TopHeaderBarState();
}

class _TopHeaderBarState extends State<TopHeaderBar> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _runSearch(String query) {
    final q = query.trim();
    if (q.isEmpty) return;
    final state = widget.state;
    final matched = state.lookupAssetByScan(q);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          matched != null
              ? '${matched.displayTag} · ${matched.name} · ${matched.status}'
              : (state.isSwahili
                  ? 'Hakuna kifaa kinachofanana na "$q".'
                  : 'No asset matches "$q".'),
        ),
        duration: const Duration(seconds: 3),
      ),
    );
    if (matched != null) {
      state.navigateToModule(AppModule.assetManagement);
    }
  }

  void _showMobileSearchDialog() {
    final ctrl = TextEditingController(text: _searchController.text);
    final isSwahili = widget.state.isSwahili;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          isSwahili ? 'Tafuta Kifaa Haraka' : 'Quick Asset Lookup',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: InputDecoration(
            hintText: isSwahili ? 'Andika stika, serial, au jina...' : 'Enter tag, serial, or name...',
            prefixIcon: const Icon(Icons.search_rounded, size: 18),
          ),
          onSubmitted: (val) {
            Navigator.pop(ctx);
            _searchController.text = val;
            _runSearch(val);
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(isSwahili ? 'Ghairi' : 'Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final val = ctrl.text;
              Navigator.pop(ctx);
              _searchController.text = val;
              _runSearch(val);
            },
            child: Text(isSwahili ? 'Tafuta' : 'Search'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final s = AppStrings.of(state.currentLanguage);

    return LayoutBuilder(
      builder: (context, constraints) {
        final barWidth = constraints.maxWidth;
        final isMobile = barWidth < Responsive.mobileBreakpoint;
        final isVeryCompact = barWidth < 400;
        final showBrandText = barWidth >= 820;
        final showInlineSearch = barWidth >= 860;
        final compactScope = barWidth < 740;
        final searchWidth = barWidth >= 1120 ? 250.0 : 190.0;

        return Container(
          height: 56,
          padding: EdgeInsets.symmetric(horizontal: isVeryCompact ? 4 : (isMobile ? 8 : 16)),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [
                AppColors.sidebarBg,
                AppColors.heroGradientMid,
              ],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
            border: Border(bottom: BorderSide(color: AppColors.sidebarBorder)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Drawer Menu button for BOTH Mobile and Tablet (whenever sidebar is hidden)
              if (widget.onOpenDrawer != null) ...[
                IconButton(
                  icon: const Icon(Icons.menu_rounded, color: Colors.white, size: 22),
                  tooltip: state.isSwahili ? 'Fungua menyu' : 'Open menu',
                  onPressed: widget.onOpenDrawer,
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.all(isVeryCompact ? 4 : 6),
                  constraints: BoxConstraints(
                    minWidth: isVeryCompact ? 34 : 38,
                    minHeight: 36,
                  ),
                ),
                SizedBox(width: isVeryCompact ? 2 : 4),
              ] else if (widget.onToggleSidebar != null) ...[
                IconButton(
                  icon: Icon(
                    widget.isSidebarCollapsed ? Icons.menu_rounded : Icons.menu_open_rounded,
                    color: Colors.white70,
                    size: 20,
                  ),
                  tooltip: widget.isSidebarCollapsed
                      ? (state.isSwahili ? 'Panua menyu' : 'Expand sidebar')
                      : (state.isSwahili ? 'Kunja menyu' : 'Collapse sidebar'),
                  onPressed: widget.onToggleSidebar,
                  visualDensity: VisualDensity.compact,
                ),
                const SizedBox(width: 8),
              ],

              // Compact Logo when permanent desktop sidebar is hidden (Mobile/Tablet)
              if (widget.onOpenDrawer != null)
                InkWell(
                  onTap: () => state.navigateToModule(AppModule.systemHub),
                  borderRadius: BorderRadius.circular(6),
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: isVeryCompact ? 2 : 4, vertical: 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: isVeryCompact ? 26 : 30,
                          height: isVeryCompact ? 26 : 30,
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: Image.asset(
                            'assets/images/magical_logo.png',
                            fit: BoxFit.contain,
                            errorBuilder: (c, e, st) => const Icon(
                              Icons.hub_rounded,
                              color: AppColors.primaryBlue,
                              size: 16,
                            ),
                          ),
                        ),
                        if (showBrandText) ...[
                          const SizedBox(width: 10),
                          const Text(
                            'Magique OS',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            '/',
                            style: TextStyle(color: Colors.white30, fontSize: 15),
                          ),
                          const SizedBox(width: 8),
                        ] else
                          SizedBox(width: isVeryCompact ? 4 : 6),
                      ],
                    ),
                  ),
                ),

              // Single Global Company Scope Selector (visible on Desktop, Tablet, AND Mobile)
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: _CompanyScopeDropdown(state: state, compact: compactScope),
                ),
              ),

              // Quick Asset Search / Command Palette Trigger (Inline capsule on wide Desktop/Web)
              if (showInlineSearch)
                Container(
                  width: searchWidth,
                  height: 34,
                  margin: const EdgeInsets.only(right: 12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          onSubmitted: _runSearch,
                          style: const TextStyle(fontSize: 12.5, color: Colors.white),
                          decoration: InputDecoration(
                            isDense: true,
                            filled: false,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            contentPadding: const EdgeInsets.only(top: 8, bottom: 8),
                            prefixIcon: Icon(Icons.search_rounded, color: Colors.white.withValues(alpha: 0.55), size: 16),
                            hintText: state.isSwahili ? 'Tafuta stika au kifaa...' : 'Search tag or asset...',
                            hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.45), fontSize: 12.5),
                          ),
                        ),
                      ),
                      if (widget.onOpenCommandPalette != null)
                        InkWell(
                          onTap: widget.onOpenCommandPalette,
                          borderRadius: BorderRadius.circular(5),
                          child: Container(
                            margin: const EdgeInsets.only(right: 6),
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Text(
                              'Ctrl K',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                )
              else
                IconButton(
                  icon: const Icon(Icons.search_rounded, color: Colors.white70, size: 20),
                  tooltip: state.isSwahili ? 'Tafuta au fungua menyu (Ctrl+K)' : 'Quick lookup / Command Palette',
                  onPressed: widget.onOpenCommandPalette ?? _showMobileSearchDialog,
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.all(isVeryCompact ? 4 : 6),
                  constraints: BoxConstraints(
                    minWidth: isVeryCompact ? 32 : 36,
                    minHeight: 36,
                  ),
                ),

              // Utility Actions
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Language Toggle
                  InkWell(
                    onTap: state.toggleLanguage,
                    borderRadius: BorderRadius.circular(7),
                    child: Container(
                      padding: EdgeInsets.symmetric(horizontal: isVeryCompact ? 6 : 8, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.07),
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                      ),
                      child: Text(
                        state.currentLanguage == AppLanguage.english ? 'EN' : 'SW',
                        style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  SizedBox(width: isVeryCompact ? 2 : (isMobile ? 4 : 10)),

                  // Live Actionable Notifications Popover
                  _NotificationsButton(state: state),
                  SizedBox(width: isVeryCompact ? 2 : (isMobile ? 4 : 10)),

                  // Account Avatar & Role Switcher
                  _AccountMenu(state: state, strings: s, compact: true),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _LiveAlertItem {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final AppModule targetModule;
  final int subScreenIndex;

  const _LiveAlertItem({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.targetModule,
    this.subScreenIndex = 0,
  });
}

class _NotificationsButton extends StatelessWidget {
  final AppState state;

  const _NotificationsButton({required this.state});

  List<_LiveAlertItem> _collectFallbackAlerts() {
    final alerts = <_LiveAlertItem>[];
    final isSw = state.isSwahili;

    final pendingStaff = state.employees.where((e) => e.status == 'PendingActivation').length;
    if (pendingStaff > 0) {
      alerts.add(
        _LiveAlertItem(
          icon: Icons.how_to_reg_rounded,
          color: AppColors.warningAmber,
          title: isSw ? 'Wafanyakazi $pendingStaff wanasubiri idhini' : '$pendingStaff staff pending activation',
          subtitle: isSw ? 'Fungua Usimamizi wa Watumiaji kuwasha akaunti' : 'Review in Users & Access Control',
          targetModule: AppModule.usersAccess,
        ),
      );
    }

    final lockedStaff = state.employees.where((e) => e.status == 'Locked').length;
    if (lockedStaff > 0) {
      alerts.add(
        _LiveAlertItem(
          icon: Icons.lock_outline_rounded,
          color: AppColors.dangerRed,
          title: isSw ? 'Akaunti $lockedStaff zimefungwa kwa usalama' : '$lockedStaff account(s) security locked',
          subtitle: isSw ? 'Kagua jaribio la PIN na ufungue ikiwa salama' : 'Review failed PIN lockouts',
          targetModule: AppModule.usersAccess,
        ),
      );
    }

    final pendingRequests = state.assetRequests.where((r) => r.status.toLowerCase() == 'pending').length;
    if (pendingRequests > 0) {
      alerts.add(
        _LiveAlertItem(
          icon: Icons.assignment_late_outlined,
          color: AppColors.warningAmber,
          title: isSw ? 'Maombi $pendingRequests ya vifaa yanasubiri' : '$pendingRequests asset request(s) awaiting store review',
          subtitle: isSw ? 'Fungua Maombi ya Stoo kuidhinisha' : 'Review incoming requisitions queue',
          targetModule: AppModule.assetManagement,
          subScreenIndex: 1,
        ),
      );
    }

    final damagedAssets = state.assets.where((a) => a.damagePendingAssessment || a.isUnderRepair).length;
    if (damagedAssets > 0) {
      alerts.add(
        _LiveAlertItem(
          icon: Icons.build_circle_outlined,
          color: AppColors.dangerRed,
          title: isSw ? 'Vifaa $damagedAssets vinasubiri ukaguzi wa fundi' : '$damagedAssets damaged asset(s) awaiting fundi',
          subtitle: isSw ? 'Angalia foleni ya matengenezo kwenye Vifaa' : 'Inspect workshop repair queue',
          targetModule: AppModule.assetManagement,
          subScreenIndex: 4,
        ),
      );
    }

    final pendingGrns = state.grns.where((g) => g.status == 'Pending').length;
    if (pendingGrns > 0) {
      alerts.add(
        _LiveAlertItem(
          icon: Icons.receipt_long_outlined,
          color: AppColors.tealAccent,
          title: isSw ? 'Risiti za stoo $pendingGrns zinasubiri idhini' : '$pendingGrns Bar GRN receipt(s) pending approval',
          subtitle: isSw ? 'Fungua Stoo ya Baa kuthibitisha mzigo' : 'Authorize stock receipts in Bar module',
          targetModule: AppModule.barInventory,
        ),
      );
    }

    return alerts;
  }

  IconData _iconForNotification(AppNotification n) {
    switch (n.type) {
      case 'STAFF_REGISTERED':
        return Icons.how_to_reg_rounded;
      case 'ACCOUNT_LOCKED':
        return Icons.lock_outline_rounded;
      case 'ACCOUNT_ACTIVATED':
        return Icons.verified_user_rounded;
      case 'ASSET_DAMAGED':
      case 'MAINTENANCE_DUE':
        return Icons.build_circle_outlined;
      case 'BAR_LOW_STOCK':
        return Icons.local_bar_outlined;
      case 'INVOICE_OVERDUE':
        return Icons.receipt_long_outlined;
      default:
        return Icons.notifications_active_outlined;
    }
  }

  Color _colorForSeverity(NotificationSeverity severity) {
    switch (severity) {
      case NotificationSeverity.critical:
        return AppColors.dangerRed;
      case NotificationSeverity.warning:
        return AppColors.warningAmber;
      case NotificationSeverity.info:
        return AppColors.primaryBlue;
    }
  }

  String _relativeTime(DateTime createdAt, bool isSw) {
    final diff = DateTime.now().difference(createdAt.toLocal());
    if (diff.inSeconds < 60) return isSw ? 'Sasa hivi' : 'Just now';
    if (diff.inMinutes < 60) return isSw ? 'Dak ${diff.inMinutes} zilizopita' : '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return isSw ? 'Saa ${diff.inHours} zilizopita' : '${diff.inHours}h ago';
    return isSw ? 'Siku ${diff.inDays} zilizopita' : '${diff.inDays}d ago';
  }

  @override
  Widget build(BuildContext context) {
    final isSw = state.isSwahili;
    final useLiveDb = ApiService.hasActiveSession && state.hasLoadedNotificationsFromApi;
    final liveItems = state.notifications;
    final fallbackAlerts = useLiveDb ? const <_LiveAlertItem>[] : _collectFallbackAlerts();
    final badgeCount = useLiveDb ? state.unreadNotificationsCount : fallbackAlerts.length;

    return PopupMenuButton<String>(
      tooltip: isSw ? 'Taarifa za Mfumo' : 'Operational Alerts',
      offset: const Offset(0, 46),
      onSelected: (value) {
        if (value == '__MARK_ALL_READ__') {
          state.markAllNotificationsRead();
        } else if (value == '__REFRESH__') {
          state.syncNotificationsFromApi();
        } else if (value.startsWith('notif:')) {
          final id = value.substring(6);
          final found = liveItems.where((n) => n.id == id).firstOrNull;
          if (found != null) {
            state.openNotification(found);
          }
        } else if (value.startsWith('mod:')) {
          final parts = value.substring(4).split(':');
          final modName = parts[0];
          final subIndex = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
          final mod = AppModule.values.where((m) => m.name == modName).firstOrNull;
          if (mod != null && state.currentPersona.authorizedModules.contains(mod)) {
            state.navigateToModule(mod, subScreenIndex: subIndex);
          }
        }
      },
      itemBuilder: (ctx) {
        if (useLiveDb) {
          return [
            PopupMenuItem<String>(
              enabled: false,
              child: SizedBox(
                width: Responsive.dialogWidth(ctx, maxWidth: 310, horizontalInset: 64),
                child: Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Text(
                            isSw
                                ? 'TAARIFA (${state.unreadNotificationsCount})'
                                : 'NOTIFICATIONS (${state.unreadNotificationsCount} UNREAD)',
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.8,
                              color: AppColors.textMuted,
                            ),
                          ),
                          if (state.isNotificationStreamConnected) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                              decoration: BoxDecoration(
                                color: AppColors.successGreen.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text(
                                'LIVE',
                                style: TextStyle(
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.successGreen,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (state.unreadNotificationsCount > 0)
              PopupMenuItem<String>(
                value: '__MARK_ALL_READ__',
                height: 34,
                child: Row(
                  children: [
                    const Icon(Icons.done_all_rounded, size: 15, color: AppColors.primaryBlue),
                    const SizedBox(width: 8),
                    Text(
                      isSw ? 'Weka zote kuwa zimesomwa' : 'Mark all as read',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryBlue,
                      ),
                    ),
                  ],
                ),
              ),
            const PopupMenuDivider(),
            if (liveItems.isEmpty)
              PopupMenuItem<String>(
                enabled: false,
                child: Row(
                  children: [
                    const Icon(Icons.check_circle_outline_rounded, size: 18, color: AppColors.successGreen),
                    const SizedBox(width: 10),
                    Text(
                      isSw ? 'Hakuna taarifa zinazosubiri' : 'All caught up — no notifications yet',
                      style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              )
            else
              ...liveItems.take(8).map((n) {
                final color = _colorForSeverity(n.severity);
                return PopupMenuItem<String>(
                  value: 'notif:${n.id}',
                  child: SizedBox(
                    width: Responsive.dialogWidth(ctx, maxWidth: 310, horizontalInset: 64),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: n.isRead ? 0.06 : 0.14),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(_iconForNotification(n), size: 16, color: color),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      n.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: n.isRead ? FontWeight.w500 : FontWeight.w800,
                                        color: n.isRead ? AppColors.textSecondary : AppColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                  if (!n.isRead)
                                    Container(
                                      width: 7,
                                      height: 7,
                                      margin: const EdgeInsets.only(left: 6),
                                      decoration: const BoxDecoration(
                                        color: AppColors.primaryBlue,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                n.message,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _relativeTime(n.createdAt, isSw),
                                style: const TextStyle(fontSize: 10, color: AppColors.textMuted),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            const PopupMenuDivider(),
            PopupMenuItem<String>(
              value: '__REFRESH__',
              height: 34,
              child: Row(
                children: [
                  const Icon(Icons.refresh_rounded, size: 15, color: AppColors.textSecondary),
                  const SizedBox(width: 8),
                  Text(
                    isSw ? 'Onyesha upya kutoka kwenye hifadhidata' : 'Refresh from database',
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
          ];
        }

        // Fallback summary view when running offline / demo mode
        if (fallbackAlerts.isEmpty) {
          return [
            PopupMenuItem<String>(
              enabled: false,
              child: Row(
                children: [
                  const Icon(Icons.check_circle_outline_rounded, size: 18, color: AppColors.successGreen),
                  const SizedBox(width: 10),
                  Text(
                    isSw ? 'Hakuna taarifa zinazosubiri' : 'All caught up — no pending alerts',
                    style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
          ];
        }

        return [
          PopupMenuItem<String>(
            enabled: false,
            child: Text(
              isSw ? 'TAARIFA ZA UENDESHAJI (${fallbackAlerts.length})' : 'OPERATIONAL ALERTS (${fallbackAlerts.length})',
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.9,
                color: AppColors.textMuted,
              ),
            ),
          ),
          const PopupMenuDivider(),
          ...fallbackAlerts.map(
            (alert) => PopupMenuItem<String>(
              value: 'mod:${alert.targetModule.name}:${alert.subScreenIndex}',
              child: SizedBox(
                width: 280,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: alert.color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(alert.icon, size: 16, color: alert.color),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            alert.title,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            alert.subtitle,
                            style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ];
      },
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Icon(
              badgeCount > 0 ? Icons.notifications_active_rounded : Icons.notifications_none_rounded,
              color: Colors.white.withValues(alpha: 0.85),
              size: 20,
            ),
            if (badgeCount > 0)
              Positioned(
                top: -4,
                right: -5,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                  constraints: const BoxConstraints(minWidth: 15),
                  decoration: BoxDecoration(
                    color: AppColors.dangerRed,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: AppColors.sidebarBg, width: 1.2),
                  ),
                  child: Text(
                    badgeCount > 99 ? '99+' : '$badgeCount',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              )
            else if (state.isNotificationStreamConnected)
              Positioned(
                bottom: 0,
                right: -1,
                child: Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: AppColors.successGreen,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.sidebarBg, width: 1.2),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _AccountMenu extends StatelessWidget {
  final AppState state;
  final AppStrings strings;
  final bool compact;

  const _AccountMenu({required this.state, required this.strings, required this.compact});

  void _showChangePinDialog(BuildContext context) {
    final oldPinCtrl = TextEditingController();
    final newPinCtrl = TextEditingController();
    final confirmPinCtrl = TextEditingController();
    bool isSaving = false;
    String? errorMsg;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          insetPadding: Responsive.dialogInsetPadding(ctx),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              const Icon(Icons.pin_rounded, color: AppColors.primaryBlue, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(state.isSwahili ? 'Badilisha PIN ya Usalama' : 'Change Security PIN'),
              ),
            ],
          ),
          content: SizedBox(
            width: Responsive.dialogWidth(ctx, maxWidth: 380),
            child: SingleChildScrollView(
              child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  state.isSwahili
                      ? 'Weka PIN yako ya sasa kisha chagua PIN mpya ya tarakimu 4 isiyofuatana.'
                      : 'Enter your current 4-digit PIN and choose a strong new 4-digit PIN (avoid 1234, 0000, or repeating digits).',
                  style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: oldPinCtrl,
                  obscureText: true,
                  maxLength: 4,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: state.isSwahili ? 'PIN ya Sasa' : 'Current 4-Digit PIN',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: newPinCtrl,
                  obscureText: true,
                  maxLength: 4,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: state.isSwahili ? 'PIN Mpya' : 'New 4-Digit PIN',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: confirmPinCtrl,
                  obscureText: true,
                  maxLength: 4,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: state.isSwahili ? 'Thibitisha PIN Mpya' : 'Confirm New PIN',
                    counterText: '',
                  ),
                ),
                if (errorMsg != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    errorMsg!,
                    style: const TextStyle(
                      color: AppColors.dangerRed,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
          ),
          actions: [
            TextButton(
              onPressed: isSaving ? null : () => Navigator.pop(ctx),
              child: Text(state.isSwahili ? 'Ghairi' : 'Cancel'),
            ),
            ElevatedButton(
              onPressed: isSaving
                  ? null
                  : () async {
                      final oldPin = oldPinCtrl.text.trim();
                      final newPin = newPinCtrl.text.trim();
                      final confirmPin = confirmPinCtrl.text.trim();
                      final pinRegex = RegExp(r'^[0-9]{4}$');

                      if (!pinRegex.hasMatch(oldPin) || !pinRegex.hasMatch(newPin)) {
                        setDlgState(() => errorMsg = 'Both current and new PINs must be exactly 4 digits.');
                        return;
                      }
                      if (newPin != confirmPin) {
                        setDlgState(() => errorMsg = 'New PIN and confirmation do not match.');
                        return;
                      }
                      if (oldPin == newPin) {
                        setDlgState(() => errorMsg = 'New PIN must be different from your current PIN.');
                        return;
                      }

                      setDlgState(() {
                        isSaving = true;
                        errorMsg = null;
                      });

                      final res = await ApiService.changePin(oldPin: oldPin, newPin: newPin);
                      if (!ctx.mounted) return;

                      if (res['success'] == true) {
                        Navigator.pop(ctx);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Security PIN updated successfully.'),
                              backgroundColor: AppColors.successGreen,
                            ),
                          );
                        }
                      } else {
                        setDlgState(() {
                          isSaving = false;
                          errorMsg = (res['error'] ?? 'Failed to update Security PIN.').toString();
                        });
                      }
                    },
              child: isSaving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : Text(state.isSwahili ? 'Hifadhi PIN' : 'Update PIN'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final persona = state.currentPersona;

    return PopupMenuButton<String>(
      tooltip: state.isSwahili ? 'Akaunti & Usalama' : 'Account & Security',
      offset: const Offset(0, 46),
      onSelected: (val) {
        if (val == '__LOGOUT__') {
          state.logout();
        } else if (val == '__CHANGE_PIN__') {
          _showChangePinDialog(context);
        } else if (AppState.enableDemoMode) {
          final role = UserRole.values.firstWhere((r) => r.name == val);
          state.switchRole(role);
        }
      },
      itemBuilder: (ctx) => [
        PopupMenuItem<String>(
          enabled: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                persona.name,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${persona.title} · ${persona.department}',
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
        const PopupMenuDivider(),
        PopupMenuItem<String>(
          value: '__CHANGE_PIN__',
          child: Row(
            children: [
              const Icon(Icons.pin_outlined, size: 16, color: AppColors.primaryBlue),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  state.isSwahili ? 'Badilisha PIN ya Usalama' : 'Change Security PIN',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
        if (AppState.enableDemoMode) ...[
          const PopupMenuDivider(),
          PopupMenuItem<String>(
            enabled: false,
            child: Text(
              strings.switchDemoRole.toUpperCase(),
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.0,
                color: AppColors.textMuted,
              ),
            ),
          ),
          ...UserRole.values.map((role) {
            final p = state.personas[role]!;
            final isCurrent = role == state.currentRole;
            return PopupMenuItem<String>(
              value: role.name,
              child: Row(
                children: [
                  Icon(
                    isCurrent ? Icons.radio_button_checked : Icons.radio_button_off,
                    size: 16,
                    color: isCurrent ? AppColors.primaryBlue : AppColors.textMuted,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      p.title,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: isCurrent ? FontWeight.w800 : FontWeight.w500,
                        color: isCurrent ? AppColors.primaryBlue : AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
        const PopupMenuDivider(),
        PopupMenuItem<String>(
          value: '__LOGOUT__',
          child: Row(
            children: [
              const Icon(Icons.logout_rounded, size: 16, color: AppColors.textPrimary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  strings.signOutTooltip,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: CircleAvatar(
          radius: 15,
          backgroundColor: AppColors.primaryBlue,
          child: Text(
            persona.initials,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}

class _CompanyScopeDropdown extends StatelessWidget {
  final AppState state;
  final bool compact;
  const _CompanyScopeDropdown({required this.state, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(state.currentLanguage);
    final useCompact = compact || Responsive.isMobile(context);
    final selectedUnit = state.selectedBusinessUnitId == null
        ? null
        : state.businessUnits.cast<BusinessUnit?>().firstWhere(
            (b) => b?.id == state.selectedBusinessUnitId,
            orElse: () => null,
          );

    final String displayText = selectedUnit == null
        ? (useCompact ? (state.isSwahili ? 'Zote' : 'All') : s.allCompaniesHolding)
        : (useCompact ? selectedUnit.code : selectedUnit.name);

    return PopupMenuButton<String>(
      tooltip: s.selectCompanyView,
      offset: const Offset(0, 46),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: const BorderSide(color: AppColors.borderLight),
      ),
      onSelected: (val) {
        if (val == '__REGISTER_NEW__') {
          showRegisterCompanyDialog(context, state);
        } else if (val == '__HOLDING_ALL__') {
          state.selectBusinessUnit(null);
        } else {
          state.selectBusinessUnit(val);
        }
      },
      itemBuilder: (ctx) => [
        PopupMenuItem<String>(
          value: '__HOLDING_ALL__',
          child: Row(
            children: [
              Icon(
                Icons.account_balance_outlined,
                size: 18,
                color: state.selectedBusinessUnitId == null ? AppColors.primaryBlue : AppColors.textSecondary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  s.allCompaniesHolding,
                  style: TextStyle(
                    fontWeight: state.selectedBusinessUnitId == null ? FontWeight.w800 : FontWeight.w600,
                    color: state.selectedBusinessUnitId == null ? AppColors.primaryBlue : AppColors.textPrimary,
                    fontSize: 13,
                  ),
                ),
              ),
              if (state.selectedBusinessUnitId == null)
                const Icon(Icons.check, size: 16, color: AppColors.primaryBlue),
            ],
          ),
        ),
        const PopupMenuDivider(),
        ...state.businessUnits.map((bu) {
          final isCurrent = state.selectedBusinessUnitId == bu.id;
          return PopupMenuItem<String>(
            value: bu.id,
            child: Row(
              children: [
                Icon(
                  Icons.business_rounded,
                  size: 18,
                  color: isCurrent ? AppColors.primaryBlue : AppColors.textSecondary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        bu.name,
                        style: TextStyle(
                          fontWeight: isCurrent ? FontWeight.w800 : FontWeight.w600,
                          color: isCurrent ? AppColors.primaryBlue : AppColors.textPrimary,
                          fontSize: 12.5,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        '${bu.code} · ${bu.officeLocation}',
                        style: const TextStyle(fontSize: 10.5, color: AppColors.textMuted),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                if (isCurrent)
                  const Icon(Icons.check, size: 16, color: AppColors.primaryBlue),
              ],
            ),
          );
        }),
        const PopupMenuDivider(),
        PopupMenuItem<String>(
          value: '__REGISTER_NEW__',
          child: Row(
            children: [
              const Icon(Icons.add_circle_outline, size: 18, color: AppColors.primaryBlue),
              const SizedBox(width: 10),
              Text(
                s.btnRegisterNewCompany,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryBlue,
                  fontSize: 12.5,
                ),
              ),
            ],
          ),
        ),
      ],
      child: Container(
        height: 28,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withOpacity(0.1)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              selectedUnit == null ? Icons.account_balance_outlined : Icons.business_rounded,
              color: AppColors.cyanAccent,
              size: 14,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                displayText,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 2),
            const Icon(Icons.arrow_drop_down, color: Colors.white54, size: 16),
          ],
        ),
      ),
    );
  }
}

void showRegisterCompanyDialog(BuildContext context, AppState state) {
  final s = AppStrings.of(state.currentLanguage);
  final nameCtrl = TextEditingController();
  final codeCtrl = TextEditingController();
  final typeCtrl = TextEditingController();
  final locCtrl = TextEditingController();
  final tinCtrl = TextEditingController();
  final vrnCtrl = TextEditingController();
  final deptsCtrl = TextEditingController(text: 'Operations, Finance & Billing, General Store');
  final formKey = GlobalKey<FormState>();

  showDialog(
    context: context,
    builder: (ctx) {
      return AlertDialog(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.primaryBlue.withOpacity(0.1),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Icon(Icons.add_business_rounded, color: AppColors.primaryBlue, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                s.dialogNewCompanyTitle,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: Responsive.dialogWidth(ctx, maxWidth: 520),
          child: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.dialogNewCompanySubtitle,
                    style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 18),
                  TextFormField(
                    controller: nameCtrl,
                    decoration: InputDecoration(
                      labelText: s.fieldCompanyName,
                      hintText: s.hintCompanyName,
                      prefixIcon: const Icon(Icons.business_rounded, size: 18),
                    ),
                    validator: (val) => val == null || val.trim().isEmpty
                        ? (state.isSwahili ? 'Jina la kampuni linahitajika' : 'Company name is required')
                        : null,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: codeCtrl,
                          decoration: InputDecoration(
                            labelText: s.fieldCompanyCode,
                            hintText: s.hintCompanyCode,
                            prefixIcon: const Icon(Icons.tag_rounded, size: 18),
                          ),
                          validator: (val) => val == null || val.trim().isEmpty
                              ? (state.isSwahili ? 'Kifupi kinahitajika' : 'Code is required')
                              : null,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: typeCtrl,
                          decoration: InputDecoration(
                            labelText: s.fieldBusinessType,
                            hintText: s.hintBusinessType,
                            prefixIcon: const Icon(Icons.category_outlined, size: 18),
                          ),
                          validator: (val) => val == null || val.trim().isEmpty
                              ? (state.isSwahili ? 'Aina inahitajika' : 'Business type is required')
                              : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: locCtrl,
                    decoration: InputDecoration(
                      labelText: s.fieldOfficeLocation,
                      hintText: s.hintOfficeLocation,
                      prefixIcon: const Icon(Icons.location_on_outlined, size: 18),
                    ),
                    validator: (val) => val == null || val.trim().isEmpty
                        ? (state.isSwahili ? 'Mahali panahitajika' : 'Location is required')
                        : null,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: tinCtrl,
                          decoration: InputDecoration(
                            labelText: s.fieldTin,
                            hintText: '145-882-904',
                            prefixIcon: const Icon(Icons.receipt_long_outlined, size: 18),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: vrnCtrl,
                          decoration: InputDecoration(
                            labelText: s.fieldVrn,
                            hintText: '40-228196-A',
                            prefixIcon: const Icon(Icons.verified_outlined, size: 18),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Departments of this Subsidiary
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.subtleSurface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.borderLight),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.account_tree_outlined, size: 16, color: AppColors.primaryBlue),
                            const SizedBox(width: 6),
                            Text(
                              state.isSwahili ? 'Idara za Kampuni Hii (Departments):' : 'Departments of this Subsidiary:',
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: AppColors.textPrimary),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          state.isSwahili
                              ? 'Tenganisha kwa koma (k.m. Operations, Finance, Sound & Stage, Bar)'
                              : 'Separate by commas (e.g. Operations, Finance, Sound & Stage, Bar)',
                          style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: deptsCtrl,
                          decoration: InputDecoration(
                            hintText: state.isSwahili ? 'Idara ya 1, Idara ya 2, Idara ya 3...' : 'Department 1, Department 2, Department 3...',
                            isDense: true,
                            fillColor: Colors.white,
                            filled: true,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(state.isSwahili ? 'Ghairi' : 'Cancel'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                final name = nameCtrl.text.trim();
                final code = codeCtrl.text.trim();
                final type = typeCtrl.text.trim();
                final loc = locCtrl.text.trim();
                final tin = tinCtrl.text.trim();
                final vrn = vrnCtrl.text.trim();
                final rawDepts = deptsCtrl.text.trim();
                final customDepts = rawDepts.isNotEmpty
                    ? rawDepts.split(',').map((d) => d.trim()).where((d) => d.isNotEmpty).toList()
                    : <String>[];

                state.registerBusinessUnit(
                  name: name,
                  code: code,
                  businessType: type,
                  officeLocation: loc,
                  tinNumber: tin.isEmpty ? null : tin,
                  vrnNumber: vrn.isEmpty ? null : vrn,
                  departments: customDepts,
                );

                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      state.isSwahili
                          ? 'Kampuni ya "$name" na idara zake zimesajiliwa kikamilifu kwenye Magique Group!'
                          : 'Company "$name" and its departments registered successfully into Magique Group!',
                    ),
                  ),
                );
              }
            },
            icon: const Icon(Icons.check_rounded, size: 16),
            label: Text(s.btnSaveCompany),
          ),
        ],
      );
    },
  );
}

