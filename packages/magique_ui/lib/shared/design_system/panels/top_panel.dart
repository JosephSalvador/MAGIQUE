// Magique Enterprise 5-Panel Architecture: Panel 1 (Top Panel)
// Responsibility: Global Context, Tenant Switcher, Universal Search, Notifications & Identity

import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/responsive.dart';

class MagiqueTopPanel extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final String currentBusinessUnit;
  final List<String> businessUnits;
  final ValueChanged<String>? onBusinessUnitChanged;
  final VoidCallback? onSearchTap;
  final VoidCallback? onNotificationTap;
  final int unreadNotifications;
  final String userName;
  final String userRole;
  final bool hasVerifiedPin;
  final bool isSwahili;
  final VoidCallback? onLanguageToggle;
  final VoidCallback? onToggleSidebar;
  final VoidCallback? onOpenDrawer;
  final bool isSidebarCollapsed;
  final Widget? trailingActions;

  const MagiqueTopPanel({
    super.key,
    this.title = 'Magique Business OS',
    this.currentBusinessUnit = 'Magique Group Holding',
    this.businessUnits = const [
      'Magique Group Holding',
      'Magique Studios & Media',
      'Magique Events & Sound',
      'Magique Bar & Lounge',
    ],
    this.onBusinessUnitChanged,
    this.onSearchTap,
    this.onNotificationTap,
    this.unreadNotifications = 0,
    this.userName = 'Operator',
    this.userRole = 'System Administrator',
    this.hasVerifiedPin = true,
    this.isSwahili = false,
    this.onLanguageToggle,
    this.onToggleSidebar,
    this.onOpenDrawer,
    this.isSidebarCollapsed = false,
    this.trailingActions,
  });

  @override
  Size get preferredSize => const Size.fromHeight(60);

  @override
  Widget build(BuildContext context) {
    final isMobile = Responsive.isMobile(context);
    final isDesktop = Responsive.isDesktop(context);

    return Container(
      height: 60,
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 12 : 18,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(color: AppColors.borderLight, width: 1.2),
        ),
        boxShadow: [
          BoxShadow(
            color: Color(0x06000000),
            offset: Offset(0, 2),
            blurRadius: 8,
          ),
        ],
      ),
      child: Row(
        children: [
          // 1. Navigation / Menu Toggle Button
          if (isMobile)
            IconButton(
              icon: const Icon(Icons.menu_rounded, color: AppColors.textPrimary, size: 22),
              tooltip: isSwahili ? 'Menyu' : 'Menu',
              onPressed: onOpenDrawer,
            )
          else if (isDesktop)
            IconButton(
              icon: Icon(
                isSidebarCollapsed ? Icons.menu_open_rounded : Icons.menu_rounded,
                color: AppColors.textPrimary,
                size: 20,
              ),
              tooltip: isSidebarCollapsed
                  ? (isSwahili ? 'Panua Menyu' : 'Expand Menu')
                  : (isSwahili ? 'Kunja Menyu' : 'Collapse Menu'),
              onPressed: onToggleSidebar,
            ),

          const SizedBox(width: 6),

          // 2. Brand / Business Unit Selector
          _buildBusinessUnitSelector(context, isMobile),

          const SizedBox(width: 14),

          // 3. Center Universal Search Bar (`Ctrl + K`)
          Expanded(
            child: isMobile
                ? const SizedBox.shrink()
                : _buildUniversalSearchBar(context),
          ),

          const SizedBox(width: 14),

          // 4. Mobile Search Icon (if mobile)
          if (isMobile)
            IconButton(
              icon: const Icon(Icons.search_rounded, color: AppColors.textSecondary, size: 22),
              tooltip: isSwahili ? 'Tafuta' : 'Search',
              onPressed: onSearchTap,
            ),

          // 5. Language Switcher (EN / SW)
          if (onLanguageToggle != null && !isMobile) ...[
            InkWell(
              onTap: onLanguageToggle,
              borderRadius: BorderRadius.circular(6),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.subtleSurface,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Text(
                  isSwahili ? 'SW 🇹🇿' : 'EN 🇬🇧',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
          ],

          // 6. Real-Time Notification Bell
          _buildNotificationBell(),

          const SizedBox(width: 12),

          // 7. User Profile & Security Badge
          _buildUserIdentityBadge(isMobile),

          // 8. Custom Trailing Actions (if any)
          if (trailingActions != null) ...[
            const SizedBox(width: 8),
            trailingActions!,
          ],
        ],
      ),
    );
  }

  Widget _buildBusinessUnitSelector(BuildContext context, bool isMobile) {
    if (isMobile) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: AppColors.primaryBlue.withOpacity(0.08),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.domain_rounded, size: 18, color: AppColors.primaryBlue),
          ),
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 140),
            child: Text(
              currentBusinessUnit,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.subtleSurface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: PopupMenuButton<String>(
        initialValue: currentBusinessUnit,
        onSelected: onBusinessUnitChanged,
        tooltip: isSwahili ? 'Badilisha Kampuni' : 'Switch Business Unit',
        offset: const Offset(0, 36),
        itemBuilder: (ctx) => businessUnits
            .map(
              (bu) => PopupMenuItem<String>(
                value: bu,
                child: Row(
                  children: [
                    Icon(
                      bu == currentBusinessUnit ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                      size: 16,
                      color: bu == currentBusinessUnit ? AppColors.primaryBlue : AppColors.textMuted,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      bu,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: bu == currentBusinessUnit ? FontWeight.w700 : FontWeight.w500,
                        color: bu == currentBusinessUnit ? AppColors.primaryBlue : AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            )
            .toList(),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.domain_rounded, size: 16, color: AppColors.primaryBlue),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 190),
              child: Text(
                currentBusinessUnit,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 6),
            const Icon(Icons.arrow_drop_down_rounded, size: 18, color: AppColors.textSecondary),
          ],
        ),
      ),
    );
  }

  Widget _buildUniversalSearchBar(BuildContext context) {
    return InkWell(
      onTap: onSearchTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: AppColors.subtleSurface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.borderLight),
        ),
        child: Row(
          children: [
            const Icon(Icons.search_rounded, size: 16, color: AppColors.textMuted),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isSwahili
                    ? 'Tafuta nambari ya ankara, kadi ya vifaa (MQ-)...'
                    : 'Search assets (MQ-), invoices, clients, SKU...',
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: const Text(
                'Ctrl+K',
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.textMuted),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNotificationBell() {
    return InkWell(
      onTap: onNotificationTap,
      borderRadius: BorderRadius.circular(8),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: AppColors.subtleSurface,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.borderLight),
            ),
            child: const Icon(
              Icons.notifications_none_rounded,
              size: 19,
              color: AppColors.textPrimary,
            ),
          ),
          if (unreadNotifications > 0)
            Positioned(
              top: -3,
              right: -3,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                decoration: BoxDecoration(
                  color: AppColors.dangerRed,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
                constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                child: Text(
                  unreadNotifications > 9 ? '9+' : '$unreadNotifications',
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
    );
  }

  Widget _buildUserIdentityBadge(bool isMobile) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Stack(
          children: [
            CircleAvatar(
              radius: 16,
              backgroundColor: AppColors.primaryBlue.withOpacity(0.12),
              child: Text(
                userName.isNotEmpty ? userName[0].toUpperCase() : 'U',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                  color: AppColors.primaryBlue,
                ),
              ),
            ),
            if (hasVerifiedPin)
              Positioned(
                bottom: 0,
                right: 0,
                child: Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: AppColors.successGreen,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                ),
              ),
          ],
        ),
        if (!isMobile) ...[
          const SizedBox(width: 10),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                userName,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 12.5,
                  color: AppColors.textPrimary,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                userRole,
                style: const TextStyle(
                  fontWeight: FontWeight.w500,
                  fontSize: 10.5,
                  color: AppColors.textSecondary,
                  height: 1.1,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
