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
    final state = widget.state;
    if (!state.currentPersona.authorizedModules.contains(AppModule.assetManagement)) {
      return;
    }
    final q = query.trim();
    if (q.isEmpty) return;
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
    if (!widget.state.currentPersona.authorizedModules.contains(AppModule.assetManagement)) {
      return;
    }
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
        final canLookupAssets = state.currentPersona.authorizedModules.contains(AppModule.assetManagement);
        final showInlineSearch = barWidth >= 860 && canLookupAssets;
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
                            'assets/images/magique-mark.png',
                            package: 'magique_ui',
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

              if (state.hasMultipleRoles) ...[
                PopupMenuButton<String>(
                  tooltip: state.isSwahili ? 'Badili Nafasi (Role)' : 'Switch Role',
                  onSelected: state.switchActiveRole,
                  itemBuilder: (_) => [
                    for (final r in state.assignedRoles)
                      PopupMenuItem<String>(
                        value: r,
                        child: Row(
                          children: [
                            Icon(
                              r.toLowerCase() == state.currentRole.name.toLowerCase()
                                  ? Icons.check_circle_rounded
                                  : Icons.swap_horiz_rounded,
                              size: 16,
                              color: r.toLowerCase() == state.currentRole.name.toLowerCase()
                                  ? AppColors.successGreen
                                  : AppColors.primaryBlue,
                            ),
                            const SizedBox(width: 8),
                            Text(AppState.formatRoleLabel(r)),
                          ],
                        ),
                      ),
                  ],
                  child: Container(
                    margin: const EdgeInsets.only(right: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.swap_horiz_rounded, size: 15, color: Colors.white),
                        const SizedBox(width: 5),
                        Text(
                          state.isSwahili ? 'Badili Role' : 'Switch Role',
                          style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                ),
              ],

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
              else if (canLookupAssets || widget.onOpenCommandPalette != null)
                IconButton(
                  icon: const Icon(Icons.search_rounded, color: Colors.white70, size: 20),
                  tooltip: canLookupAssets
                      ? (state.isSwahili ? 'Tafuta au fungua menyu (Ctrl+K)' : 'Quick lookup / Command Palette')
                      : (state.isSwahili ? 'Fungua Menyu (Ctrl+K)' : 'Command Palette'),
                  onPressed: widget.onOpenCommandPalette ?? (canLookupAssets ? _showMobileSearchDialog : null),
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
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: state.isDarkMode
                        ? (state.isSwahili ? 'Washa mwanga' : 'Switch to light mode')
                        : (state.isSwahili ? 'Washa giza' : 'Switch to dark mode'),
                    icon: Icon(
                      state.isDarkMode ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                      color: AppColors.goldLight,
                      size: 19,
                    ),
                    onPressed: state.toggleDarkMode,
                  ),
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
    final authorized = state.currentPersona.authorizedModules;

    if (authorized.contains(AppModule.usersAccess)) {
      final pendingStaff = state.employees.where((e) => e.status == 'PendingActivation').length;
      if (pendingStaff > 0) {
        alerts.add(
          _LiveAlertItem(
            icon: Icons.how_to_reg_rounded,
            color: AppColors.warningAmber,
            title: isSw ? 'Wafanyakazi $pendingStaff wanasubiri' : '$pendingStaff staff waiting',
            subtitle: isSw ? 'Fungua Wafanyakazi' : 'Open Users',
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
            title: isSw ? 'Akaunti $lockedStaff zimefungwa' : '$lockedStaff accounts locked',
            subtitle: isSw ? 'Fungua Wafanyakazi' : 'Open Users',
            targetModule: AppModule.usersAccess,
          ),
        );
      }
    }

    if (authorized.contains(AppModule.assetManagement)) {
      final pendingRequests = state.assetRequests.where((r) => r.status.toLowerCase() == 'pending').length;
      if (pendingRequests > 0) {
        alerts.add(
          _LiveAlertItem(
            icon: Icons.assignment_late_outlined,
            color: AppColors.warningAmber,
            title: isSw ? 'Maombi $pendingRequests ya vifaa' : '$pendingRequests asset requests',
            subtitle: isSw ? 'Kagua maombi' : 'Review requests',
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
            title: isSw ? 'Vifaa $damagedAssets matengenezoni' : '$damagedAssets in repair',
            subtitle: isSw ? 'Fungua Matengenezo' : 'Open Repairs',
            targetModule: AppModule.assetManagement,
            subScreenIndex: 4,
          ),
        );
      }
    }

    if (authorized.contains(AppModule.barInventory)) {
      final pendingGrns = state.grns.where((g) => g.status == 'Pending').length;
      if (pendingGrns > 0) {
        alerts.add(
          _LiveAlertItem(
            icon: Icons.receipt_long_outlined,
            color: AppColors.warningAmber,
            title: isSw ? 'Mizigo $pendingGrns ya baa' : '$pendingGrns bar deliveries',
            subtitle: isSw ? 'Fungua Baa' : 'Open Bar',
            targetModule: AppModule.barInventory,
          ),
        );
      }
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
    final authorized = state.currentPersona.authorizedModules;
    final liveItems = state.notifications
        .where((n) => n.targetModule == AppModule.systemHub || authorized.contains(n.targetModule))
        .toList();
    final fallbackAlerts = useLiveDb ? const <_LiveAlertItem>[] : _collectFallbackAlerts();
    final badgeCount = useLiveDb ? liveItems.where((n) => !n.isRead).length : fallbackAlerts.length;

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
    final isSw = state.isSwahili;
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
                child: Text(isSw ? 'Badilisha PIN' : 'Change PIN'),
              ),
            ],
          ),
          content: SizedBox(
            width: Responsive.dialogWidth(ctx, maxWidth: 360),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: oldPinCtrl,
                    obscureText: true,
                    maxLength: 4,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: isSw ? 'PIN ya Sasa' : 'Current PIN',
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
                      labelText: isSw ? 'PIN Mpya' : 'New PIN',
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
                      labelText: isSw ? 'Thibitisha PIN' : 'Confirm PIN',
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
              child: Text(isSw ? 'Ghairi' : 'Cancel'),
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
                        setDlgState(
                          () => errorMsg = isSw ? 'Weka tarakimu 4' : 'Enter 4 digits',
                        );
                        return;
                      }
                      if (newPin != confirmPin) {
                        setDlgState(
                          () => errorMsg = isSw ? 'PIN hazifanani' : 'PINs do not match',
                        );
                        return;
                      }
                      if (oldPin == newPin) {
                        setDlgState(
                          () => errorMsg = isSw ? 'Tumia PIN mpya' : 'Use a new PIN',
                        );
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
                            SnackBar(
                              content: Text(isSw ? 'PIN imebadilishwa' : 'PIN updated'),
                              backgroundColor: AppColors.successGreen,
                            ),
                          );
                        }
                      } else {
                        setDlgState(() {
                          isSaving = false;
                          errorMsg = (res['error'] ?? (isSw ? 'Imeshindikana' : 'Update failed')).toString();
                        });
                      }
                    },
              child: isSaving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : Text(isSw ? 'Hifadhi PIN' : 'Save PIN'),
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
    final canViewAll = state.currentPersona.canViewAllBusinessUnits;
    final visibleUnits = state.accessibleBusinessUnits;
    final activeUnitId = state.selectedBusinessUnitId;
    final selectedUnit = activeUnitId == null
        ? null
        : visibleUnits.cast<BusinessUnit?>().firstWhere(
            (b) => b?.id == activeUnitId,
            orElse: () => visibleUnits.isNotEmpty ? visibleUnits.first : null,
          );

    final String displayText = selectedUnit == null
        ? (useCompact ? (state.isSwahili ? 'Zote' : 'All') : s.allCompaniesHolding)
        : (useCompact ? selectedUnit.code : selectedUnit.name);
    final canRegisterCompany =
        state.currentPersona.isGroupOwner || state.hasCapability(UserCapability.registerNewCompany);

    // If staff is locked to a single company and cannot register companies, show a clean static badge (no switcher)
    final bool canSwitchCompanies = canViewAll || visibleUnits.length > 1 || canRegisterCompany;
    if (!canSwitchCompanies) {
      return Container(
        height: 28,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.business_rounded,
              color: AppColors.cyanAccent,
              size: 14,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                displayText,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      );
    }

    return PopupMenuButton<String>(
      tooltip: s.selectCompanyView,
      offset: const Offset(0, 46),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: const BorderSide(color: AppColors.borderLight),
      ),
      onSelected: (val) {
        if (val == '__REGISTER_NEW__') {
          if (canRegisterCompany) {
            showRegisterCompanyDialog(context, state);
          }
        } else if (val == '__HOLDING_ALL__' && canViewAll) {
          state.selectBusinessUnit(null);
        } else {
          state.selectBusinessUnit(val);
        }
      },
      itemBuilder: (ctx) => [
        if (canViewAll) ...[
          PopupMenuItem<String>(
            value: '__HOLDING_ALL__',
            child: Row(
              children: [
                Icon(
                  Icons.account_balance_outlined,
                  size: 18,
                  color: activeUnitId == null ? AppColors.primaryBlue : AppColors.textSecondary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    s.allCompaniesHolding,
                    style: TextStyle(
                      fontWeight: activeUnitId == null ? FontWeight.w800 : FontWeight.w600,
                      color: activeUnitId == null ? AppColors.primaryBlue : AppColors.textPrimary,
                      fontSize: 13,
                    ),
                  ),
                ),
                if (activeUnitId == null)
                  const Icon(Icons.check, size: 16, color: AppColors.primaryBlue),
              ],
            ),
          ),
          const PopupMenuDivider(),
        ],
        ...visibleUnits.map((bu) {
          final isCurrent = activeUnitId == bu.id;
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
        if (canRegisterCompany) ...[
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
  if (!state.currentPersona.isGroupOwner && !state.hasCapability(UserCapability.registerNewCompany)) {
    return;
  }
  final s = AppStrings.of(state.currentLanguage);
  final nameCtrl = TextEditingController();
  final codeCtrl = TextEditingController();
  final typeCtrl = TextEditingController();
  final locCtrl = TextEditingController();
  final tinCtrl = TextEditingController();
  final vrnCtrl = TextEditingController();
  final deptsCtrl = TextEditingController(text: 'Bar Dispensing, Floor Service, Kitchen, Main Store, Management, Finance & Billing');
  final mgrNameCtrl = TextEditingController();
  final mgrEmailCtrl = TextEditingController();
  final formKey = GlobalKey<FormState>();
  bool showMoreDetails = false;
  bool isCodeManuallyEdited = false;
  bool isSaving = false;
  String selectedCategory = 'HospitalityBar';
  bool enableBarModule = true;
  bool autoStarterBar = true;
  typeCtrl.text = 'Hospitality & Beverage';

  void applyCategoryPreset(String cat) {
    selectedCategory = cat;
    switch (cat) {
      case 'HospitalityBar':
        typeCtrl.text = 'Hospitality & Beverage';
        enableBarModule = true;
        deptsCtrl.text = 'Bar Dispensing, Floor Service, Kitchen, Main Store, Management, Finance & Billing';
        break;
      case 'MediaProduction':
        typeCtrl.text = 'Production & Creative';
        enableBarModule = false;
        deptsCtrl.text = 'Production & Media, Camera & Lighting, Equipment Store, Finance & Billing';
        break;
      case 'EventsSound':
        typeCtrl.text = 'Stage, Sound & Events';
        enableBarModule = false;
        deptsCtrl.text = 'Stage & Rigging, Sound & Lighting, Equipment Store, Operations, Finance & Billing';
        break;
      case 'Hybrid':
        typeCtrl.text = 'Hospitality & Events';
        enableBarModule = true;
        deptsCtrl.text = 'Bar Dispensing, Floor Service, Events & Equipment, Main Store, Finance & Billing';
        break;
      default:
        typeCtrl.text = 'Corporate & General Operations';
        enableBarModule = false;
        deptsCtrl.text = 'Operations, Finance & Billing, General Administration';
        break;
    }
  }

  void syncAutoCode() {
    if (isCodeManuallyEdited) return;
    final name = nameCtrl.text.trim();
    if (name.isEmpty) {
      codeCtrl.clear();
      return;
    }
    codeCtrl.text = state.generateCompanyCode(name, location: locCtrl.text);
  }

  showDialog(
    context: context,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primaryBlue.withValues(alpha: 0.1),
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
            width: Responsive.dialogWidth(ctx, maxWidth: 480),
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      state.isSwahili ? 'Aina ya Biashara / Kategoria' : 'Industry Category',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final entry in const [
                          ('HospitalityBar', 'Bar / Lounge'),
                          ('MediaProduction', 'Media / Studio'),
                          ('EventsSound', 'Events / Sound'),
                          ('Corporate', 'Corporate'),
                          ('Hybrid', 'Hybrid'),
                        ])
                          ChoiceChip(
                            label: Text(entry.$2, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
                            selected: selectedCategory == entry.$1,
                            onSelected: (_) => setDlgState(() => applyCategoryPreset(entry.$1)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: nameCtrl,
                      onChanged: (_) => syncAutoCode(),
                      decoration: InputDecoration(
                        labelText: s.fieldCompanyName,
                        hintText: s.hintCompanyName,
                        prefixIcon: const Icon(Icons.business_rounded, size: 18),
                      ),
                      validator: (val) => val == null || val.trim().isEmpty
                          ? (state.isSwahili ? 'Jina linahitajika' : 'Name required')
                          : null,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: codeCtrl,
                            textCapitalization: TextCapitalization.characters,
                            onChanged: (val) {
                              isCodeManuallyEdited = val.trim().isNotEmpty;
                            },
                            decoration: InputDecoration(
                              labelText: s.fieldCompanyCode,
                              hintText: s.hintCompanyCode,
                              prefixIcon: const Icon(Icons.tag_rounded, size: 18),
                              suffixIcon: IconButton(
                                tooltip: state.isSwahili
                                    ? 'Tengeneza kifupi'
                                    : 'Auto-generate code',
                                icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                                onPressed: () {
                                  isCodeManuallyEdited = false;
                                  syncAutoCode();
                                },
                              ),
                            ),
                            validator: (val) {
                              final normalized = val?.trim().toUpperCase() ?? '';
                              if (normalized.isEmpty) {
                                return state.isSwahili
                                    ? 'Kifupi kinahitajika'
                                    : 'Code required';
                              }
                              final exists = state.businessUnits.any(
                                (b) => b.code.trim().toUpperCase() == normalized,
                              );
                              if (exists) {
                                return state.isSwahili
                                    ? 'Kifupi hiki kipo tayari'
                                    : 'Code already exists';
                              }
                              return null;
                            },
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
                                ? (state.isSwahili ? 'Aina inahitajika' : 'Type required')
                                : null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: locCtrl,
                      onChanged: (_) => syncAutoCode(),
                      decoration: InputDecoration(
                        labelText: s.fieldOfficeLocation,
                        hintText: s.hintOfficeLocation,
                        prefixIcon: const Icon(Icons.location_on_outlined, size: 18),
                      ),
                      validator: (val) => val == null || val.trim().isEmpty
                          ? (state.isSwahili ? 'Mahali panahitajika' : 'Location required')
                          : null,
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.subtleSurface,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            state.isSwahili
                                ? 'Moduli za Msingi (Kila Kampuni): Fedha, Mali, Ankara, Wafanyakazi'
                                : 'Core Modules (Always Included): Finance, Assets, Invoices, Staff & Audit',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                          ),
                          SwitchListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              state.isSwahili ? 'Washa Moduli ya Bar & POS' : 'Enable Bar & Hospitality POS Module',
                              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                            ),
                            value: enableBarModule,
                            onChanged: (v) => setDlgState(() => enableBarModule = v),
                          ),
                          if (enableBarModule)
                            CheckboxListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              controlAffinity: ListTileControlAffinity.leading,
                              title: Text(
                                state.isSwahili
                                    ? 'Tengeneza Stoo Kuu na Kaunta ya Bar kiotomatiki'
                                    : 'Auto-create starter Main Store & Main Bar Counter',
                                style: const TextStyle(fontSize: 11.5),
                              ),
                              value: autoStarterBar,
                              onChanged: (v) => setDlgState(() => autoStarterBar = v ?? true),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextButton.icon(
                      onPressed: () => setDlgState(() => showMoreDetails = !showMoreDetails),
                      icon: Icon(
                        showMoreDetails ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                        size: 18,
                      ),
                      label: Text(
                        s.moreDetails,
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                      ),
                    ),
                    if (showMoreDetails) ...[
                      const SizedBox(height: 8),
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
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: deptsCtrl,
                        decoration: InputDecoration(
                          labelText: state.isSwahili ? 'Idara' : 'Departments',
                          hintText: state.isSwahili ? 'Operations, Finance, Bar' : 'Operations, Finance, Bar',
                          prefixIcon: const Icon(Icons.account_tree_outlined, size: 18),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        state.isSwahili ? 'Meneja wa Tawi / Bar (Hiari)' : 'Assign Venue / Company Manager (Optional)',
                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: mgrNameCtrl,
                              decoration: InputDecoration(
                                labelText: state.isSwahili ? 'Jina la Meneja' : 'Manager Full Name',
                                prefixIcon: const Icon(Icons.person_outline_rounded, size: 18),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: mgrEmailCtrl,
                              decoration: InputDecoration(
                                labelText: state.isSwahili ? 'Barua pepe ya Meneja' : 'Manager Email',
                                prefixIcon: const Icon(Icons.email_outlined, size: 18),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(s.cancelLabel),
            ),
            ElevatedButton.icon(
              onPressed: isSaving
                  ? null
                  : () async {
                      if (!(formKey.currentState?.validate() ?? false)) return;
                      setDlgState(() => isSaving = true);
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

                      final modules = <String>[
                        'FinanceAccounting',
                        'AssetManagement',
                        'InvoiceManagement',
                        'UsersAccess',
                        'AuditLogs',
                        'Settings',
                        if (enableBarModule) 'BarInventory',
                      ];

                      final res = await state.registerBusinessUnit(
                        name: name,
                        code: code,
                        businessType: type,
                        officeLocation: loc,
                        tinNumber: tin.isEmpty ? null : tin,
                        vrnNumber: vrn.isEmpty ? null : vrn,
                        category: selectedCategory,
                        enabledModules: modules,
                        departments: customDepts,
                        autoCreateStarterBarSetup: autoStarterBar,
                        managerFullName: mgrNameCtrl.text.trim().isEmpty ? null : mgrNameCtrl.text.trim(),
                        managerEmail: mgrEmailCtrl.text.trim().isEmpty ? null : mgrEmailCtrl.text.trim(),
                      );

                      if (!ctx.mounted) return;
                      if (res['success'] == true) {
                        Navigator.pop(ctx);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                state.isSwahili ? 'Kampuni "$name" imehifadhiwa' : '"$name" saved',
                              ),
                            ),
                          );
                        }
                      } else {
                        setDlgState(() => isSaving = false);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              backgroundColor: AppColors.dangerRed,
                              content: Text(res['error']?.toString() ?? 'Failed to save company'),
                            ),
                          );
                        }
                      }
                    },
              icon: isSaving
                  ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.check_rounded, size: 16),
              label: Text(isSaving ? '...' : s.btnSaveCompany),
            ),
          ],
        ),
      );
    },
  );
}

