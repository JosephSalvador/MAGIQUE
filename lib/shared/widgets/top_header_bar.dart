import 'package:flutter/material.dart';
import '../../core/localization/app_strings.dart';
import '../../core/models/app_models.dart';
import '../../core/state/app_state.dart';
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

  const TopHeaderBar({
    super.key,
    required this.state,
    this.onOpenDrawer,
    this.isSidebarCollapsed = false,
    this.onToggleSidebar,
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
    final isMobile = Responsive.isMobile(context);
    final s = AppStrings.of(state.currentLanguage);

    return Container(
      height: 56,
      padding: EdgeInsets.symmetric(horizontal: isMobile ? 8 : 16),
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
            ),
            const SizedBox(width: 4),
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
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 30,
                      height: 30,
                      padding: const EdgeInsets.all(4),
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
                          size: 18,
                        ),
                      ),
                    ),
                    if (!isMobile) ...[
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
                      const SizedBox(width: 6),
                  ],
                ),
              ),
            ),

          // Single Global Company Scope Selector (visible on Desktop, Tablet, AND Mobile)
          Flexible(
            child: _CompanyScopeDropdown(state: state),
          ),

          const Spacer(),

          // Quick Asset Search (Inline capsule on Desktop/Tablet, Icon trigger on Mobile)
          if (!isMobile)
            Container(
              width: 240,
              height: 34,
              margin: const EdgeInsets.only(right: 12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
              ),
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
            )
          else
            IconButton(
              icon: const Icon(Icons.search_rounded, color: Colors.white70, size: 20),
              tooltip: state.isSwahili ? 'Tafuta kifaa' : 'Quick search',
              onPressed: _showMobileSearchDialog,
              visualDensity: VisualDensity.compact,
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
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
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
              SizedBox(width: isMobile ? 4 : 10),

              // Live Actionable Notifications Popover
              _NotificationsButton(state: state),
              SizedBox(width: isMobile ? 4 : 10),

              // Account Avatar & Role Switcher
              _AccountMenu(state: state, strings: s, compact: true),
            ],
          ),
        ],
      ),
    );
  }
}

class _LiveAlertItem {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final AppModule targetModule;

  const _LiveAlertItem({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.targetModule,
  });
}

class _NotificationsButton extends StatelessWidget {
  final AppState state;

  const _NotificationsButton({required this.state});

  List<_LiveAlertItem> _collectAlerts() {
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

    final damagedAssets = state.assets.where((a) => a.damagePendingAssessment).length;
    if (damagedAssets > 0) {
      alerts.add(
        _LiveAlertItem(
          icon: Icons.build_circle_outlined,
          color: AppColors.dangerRed,
          title: isSw ? 'Vifaa $damagedAssets vinasubiri ukaguzi wa fundi' : '$damagedAssets damaged asset(s) awaiting fundi',
          subtitle: isSw ? 'Angalia foleni ya matengenezo kwenye Vifaa' : 'Inspect workshop repair queue',
          targetModule: AppModule.assetManagement,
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

  @override
  Widget build(BuildContext context) {
    final alerts = _collectAlerts();
    final isSw = state.isSwahili;

    return PopupMenuButton<AppModule>(
      tooltip: isSw ? 'Taarifa za Mfumo' : 'Operational Alerts',
      offset: const Offset(0, 46),
      onSelected: (module) {
        if (state.currentPersona.authorizedModules.contains(module)) {
          state.navigateToModule(module);
        }
      },
      itemBuilder: (ctx) {
        if (alerts.isEmpty) {
          return [
            PopupMenuItem<AppModule>(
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
          PopupMenuItem<AppModule>(
            enabled: false,
            child: Text(
              isSw ? 'TAARIFA ZA UENDESHAJI (${alerts.length})' : 'OPERATIONAL ALERTS (${alerts.length})',
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.9,
                color: AppColors.textMuted,
              ),
            ),
          ),
          const PopupMenuDivider(),
          ...alerts.map(
            (alert) => PopupMenuItem<AppModule>(
              value: alert.targetModule,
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
            Icon(Icons.notifications_none_rounded, color: Colors.white.withValues(alpha: 0.8), size: 20),
            if (alerts.isNotEmpty)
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
                    '${alerts.length}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                    ),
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

  @override
  Widget build(BuildContext context) {
    final persona = state.currentPersona;

    return PopupMenuButton<String>(
      tooltip: state.isSwahili ? 'Akaunti & majukumu' : 'Account & roles',
      offset: const Offset(0, 46),
      onSelected: (val) {
        if (val == '__LOGOUT__') {
          state.logout();
        } else {
          final role = UserRole.values.firstWhere((r) => r.name == val);
          state.switchRole(role);
        }
      },
      itemBuilder: (ctx) => [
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
                Text(
                  p.title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: isCurrent ? FontWeight.w800 : FontWeight.w500,
                    color: isCurrent ? AppColors.primaryBlue : AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          );
        }),
        const PopupMenuDivider(),
        PopupMenuItem<String>(
          value: '__LOGOUT__',
          child: Row(
            children: [
              const Icon(Icons.logout_rounded, size: 16, color: AppColors.textPrimary),
              const SizedBox(width: 10),
              Text(
                strings.signOutTooltip,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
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
  const _CompanyScopeDropdown({required this.state});

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(state.currentLanguage);
    final isMobile = Responsive.isMobile(context);
    final selectedUnit = state.selectedBusinessUnitId == null
        ? null
        : state.businessUnits.cast<BusinessUnit?>().firstWhere(
            (b) => b?.id == state.selectedBusinessUnitId,
            orElse: () => null,
          );

    final String displayText = selectedUnit == null
        ? (isMobile ? (state.isSwahili ? 'Zote' : 'All') : s.allCompaniesHolding)
        : (isMobile ? selectedUnit.code : selectedUnit.name);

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
          width: 520,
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

                state.registerBusinessUnit(
                  name: name,
                  code: code,
                  businessType: type,
                  officeLocation: loc,
                  tinNumber: tin.isEmpty ? null : tin,
                  vrnNumber: vrn.isEmpty ? null : vrn,
                );

                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      state.isSwahili
                          ? 'Kampuni ya "$name" imesajiliwa kikamilifu kwenye Magique Group!'
                          : 'Company "$name" registered successfully into Magique Group!',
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

