import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:magique_core/core/localization/app_strings.dart';
import 'package:magique_core/core/models/app_models.dart';
import 'package:magique_core/core/services/api_service.dart';
import 'package:magique_hardware/services/hardware_scanner_service.dart';
import 'package:magique_core/core/services/offline_sync_queue.dart';
import 'package:magique_core/core/state/app_state.dart';
import 'package:magique_ui/core/theme/app_theme.dart';
import 'package:magique_ui/core/utils/responsive.dart';
import 'package:magique_ui/shared/design_system/panels/panels.dart';
import 'package:magique_ui/shared/widgets/app_sidebar.dart';
import 'package:magique_ui/shared/widgets/top_header_bar.dart';
import '../../shared/widgets/command_palette_dialog.dart';
import '../../shared/widgets/mobile_downloads_dialog.dart';
import '../assets/asset_management_screen.dart';
import '../audit/audit_logs_screen.dart';
import '../bar/bar_inventory_screen.dart';
import '../executive/executive_dashboard_screen.dart';
import '../finance/finance_accounting_screen.dart';
import '../hub/system_hub_screen.dart';
import '../invoices/invoice_management_screen.dart';
import '../settings/settings_screen.dart';
import '../users/users_access_screen.dart';

class MainShell extends StatefulWidget {
  final AppState state;

  const MainShell({super.key, required this.state});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final MagiquePanelController _panelController = MagiquePanelController();
  bool _isSidebarCollapsed = false;
  bool _isPinSetupDialogOpen = false;

  @override
  void initState() {
    super.initState();
    widget.state.addListener(_checkPinSetupPrompt);
    widget.state.onRealtimeNotificationReceived = _onRealtimeNotification;
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkPinSetupPrompt());
  }

  @override
  void dispose() {
    if (widget.state.onRealtimeNotificationReceived == _onRealtimeNotification) {
      widget.state.onRealtimeNotificationReceived = null;
    }
    widget.state.removeListener(_checkPinSetupPrompt);
    _panelController.dispose();
    super.dispose();
  }

  void _onRealtimeNotification(AppNotification item) {
    if (!mounted) return;
    final bgColor = item.severity == NotificationSeverity.critical
        ? AppColors.dangerRed
        : (item.severity == NotificationSeverity.warning ? AppColors.warningAmber : AppColors.primaryBlue);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: bgColor,
        duration: const Duration(seconds: 5),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              item.title,
              style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.white, fontSize: 13),
            ),
            if (item.message.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                item.message,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 11.5),
              ),
            ],
          ],
        ),
        action: SnackBarAction(
          label: widget.state.isSwahili ? 'Fungua' : 'Open',
          textColor: Colors.white,
          onPressed: () => widget.state.openNotification(item),
        ),
      ),
    );
  }

  void _checkPinSetupPrompt() {
    if (!mounted || _isPinSetupDialogOpen) return;
    if (widget.state.isLoggedIn &&
        widget.state.requiresPasswordChange &&
        widget.state.currentPersona.accountStatus == AccountStatus.active &&
        ApiService.hasActiveSession) {
      _isPinSetupDialogOpen = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _showMandatoryPasswordChangeDialog();
      });
      return;
    }
    if (widget.state.isLoggedIn &&
        widget.state.requiresPinSetup &&
        widget.state.currentPersona.accountStatus == AccountStatus.active &&
        ApiService.hasActiveSession) {
      _isPinSetupDialogOpen = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _showMandatoryPinSetupDialog();
      });
    }
  }

  void _showMandatoryPasswordChangeDialog() {
    final sw = widget.state.isSwahili;
    final oldCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    bool isSaving = false;
    String? errorMsg;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => PopScope(
        canPop: false,
        child: StatefulBuilder(
          builder: (ctx, setDlgState) => AlertDialog(
            insetPadding: Responsive.dialogInsetPadding(ctx),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: [
                const Icon(Icons.lock_reset_rounded, color: AppColors.primaryBlue, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    sw ? 'Badilisha Nywila ya Mwanzo' : 'Change Initial Password',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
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
                    Text(
                      sw
                          ? 'Kwa usalama wako, badilisha nywila uliyopewa mara ya kwanza. Baada ya kuibadili, nywila ya mwanzo itafutwa kabisa.'
                          : 'For security, replace your initial generated password. Once changed, the initial password is permanently wiped.',
                      style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary, height: 1.35),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: oldCtrl,
                      obscureText: true,
                      decoration: InputDecoration(
                        labelText: sw ? 'Nywila ya Mwanzo' : 'Initial Password',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: newCtrl,
                      obscureText: true,
                      decoration: InputDecoration(
                        labelText: sw ? 'Nywila Mpya (herufi 6+)' : 'New Password (6+ chars)',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: confirmCtrl,
                      obscureText: true,
                      decoration: InputDecoration(
                        labelText: sw ? 'Thibitisha Nywila Mpya' : 'Confirm New Password',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        isDense: true,
                      ),
                    ),
                    if (errorMsg != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        errorMsg!,
                        style: const TextStyle(fontSize: 12, color: AppColors.dangerRed, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              ElevatedButton(
                onPressed: isSaving
                    ? null
                    : () async {
                        if (newCtrl.text.trim().length < 6) {
                          setDlgState(() => errorMsg = sw ? 'Nywila lazima iwe angalau herufi 6' : 'Password must be at least 6 characters');
                          return;
                        }
                        if (newCtrl.text != confirmCtrl.text) {
                          setDlgState(() => errorMsg = sw ? 'Nywila hazifanani' : 'Passwords do not match');
                          return;
                        }
                        setDlgState(() {
                          isSaving = true;
                          errorMsg = null;
                        });
                        final res = await ApiService.changePassword(
                          oldPassword: oldCtrl.text.trim(),
                          newPassword: newCtrl.text.trim(),
                        );
                        if (!ctx.mounted) return;
                        if (res['success'] == true) {
                          _isPinSetupDialogOpen = false;
                          widget.state.markPasswordChangeComplete();
                          Navigator.pop(ctx);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(sw ? 'Nywila imesasishwa' : 'Password updated'),
                                backgroundColor: AppColors.successGreen,
                              ),
                            );
                            _checkPinSetupPrompt();
                          }
                        } else {
                          setDlgState(() {
                            isSaving = false;
                            errorMsg = (res['error'] ?? (sw ? 'Imeshindikana' : 'Failed')).toString();
                          });
                        }
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryBlue,
                  foregroundColor: Colors.white,
                ),
                child: Text(isSaving ? '...' : (sw ? 'Hifadhi Nywila' : 'Save Password')),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showMandatoryPinSetupDialog() {
    final isFirstTime = !widget.state.hasPin;
    final sw = widget.state.isSwahili;
    final s = AppStrings.of(widget.state.currentLanguage);
    final oldPinCtrl = TextEditingController();
    final newPinCtrl = TextEditingController();
    final confirmPinCtrl = TextEditingController();
    bool isSaving = false;
    String? errorMsg;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => PopScope(
        canPop: false,
        child: StatefulBuilder(
          builder: (ctx, setDlgState) => AlertDialog(
            insetPadding: Responsive.dialogInsetPadding(ctx),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: [
                const Icon(Icons.pin_rounded, color: AppColors.primaryBlue, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    isFirstTime ? s.loginSetPinTitle : (sw ? 'Badilisha PIN' : 'Change PIN'),
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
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
                    Text(
                      s.loginSetPinSubtitle,
                      style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 14),
                    if (!isFirstTime) ...[
                      TextField(
                        controller: oldPinCtrl,
                        obscureText: true,
                        maxLength: 4,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        decoration: InputDecoration(
                          labelText: sw ? 'PIN ya Sasa *' : 'Current PIN *',
                          counterText: '',
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextField(
                      controller: newPinCtrl,
                      obscureText: true,
                      maxLength: 4,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: InputDecoration(
                        labelText: sw ? 'PIN Mpya *' : 'New PIN *',
                        counterText: '',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: confirmPinCtrl,
                      obscureText: true,
                      maxLength: 4,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: InputDecoration(
                        labelText: sw ? 'Rudia PIN *' : 'Repeat PIN *',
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
              ElevatedButton(
                onPressed: isSaving
                    ? null
                    : () async {
                        final oldPin = oldPinCtrl.text.trim();
                        final newPin = newPinCtrl.text.trim();
                        final confirmPin = confirmPinCtrl.text.trim();
                        final pinRegex = RegExp(r'^[0-9]{4}$');

                        if (!isFirstTime && !pinRegex.hasMatch(oldPin)) {
                          setDlgState(() => errorMsg = sw ? 'Weka tarakimu 4' : 'Enter 4 digits');
                          return;
                        }
                        if (!pinRegex.hasMatch(newPin)) {
                          setDlgState(() => errorMsg = sw ? 'Weka tarakimu 4' : 'Enter 4 digits');
                          return;
                        }
                        if (newPin != confirmPin) {
                          setDlgState(() => errorMsg = sw ? 'PIN hazifanani' : 'PINs do not match');
                          return;
                        }

                        setDlgState(() {
                          isSaving = true;
                          errorMsg = null;
                        });

                        final res = isFirstTime
                            ? await ApiService.setInitialPin(pin: newPin)
                            : await ApiService.changePin(
                                oldPin: oldPin,
                                newPin: newPin,
                              );
                        if (!ctx.mounted) return;

                        if (res['success'] == true) {
                          widget.state.markPinSetupComplete();
                          _isPinSetupDialogOpen = false;
                          Navigator.pop(ctx);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(sw ? 'PIN imehifadhiwa' : 'PIN saved'),
                                backgroundColor: AppColors.successGreen,
                              ),
                            );
                          }
                        } else {
                          setDlgState(() {
                            isSaving = false;
                            errorMsg = (res['error'] ?? (sw ? 'Imeshindikana' : 'Save failed')).toString();
                          });
                        }
                      },
                child: isSaving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : Text(s.saveLabel),
              ),
            ],
          ),
        ),
      ),
    ).whenComplete(() => _isPinSetupDialogOpen = false);
  }

  void _toggleSidebarCollapse() {
    setState(() => _isSidebarCollapsed = !_isSidebarCollapsed);
  }

  void _openCommandPalette() {
    CommandPaletteDialog.show(context, widget.state);
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = Responsive.isDesktop(context);

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyK, control: true): _openCommandPalette,
        const SingleActivator(LogicalKeyboardKey.keyK, meta: true): _openCommandPalette,
      },
      child: Focus(
        autofocus: true,
        child: ListenableBuilder(
          listenable: _panelController,
          builder: (context, _) {
            return MagiqueResponsiveShell(
              scaffoldKey: _scaffoldKey,
              controller: _panelController,
              isLeftCollapsed: _isSidebarCollapsed,
              onToggleLeftCollapse: _toggleSidebarCollapse,

              // PANEL 1: TOP PANEL
              topPanel: TopHeaderBar(
                state: widget.state,
                onOpenDrawer: isDesktop ? null : () => _scaffoldKey.currentState?.openDrawer(),
                isSidebarCollapsed: _isSidebarCollapsed,
                onToggleSidebar: isDesktop ? _toggleSidebarCollapse : null,
                onOpenCommandPalette: _openCommandPalette,
              ),

          // PANEL 2: LEFT PANEL
          leftPanel: AppSidebar(
            state: widget.state,
            isCollapsed: _isSidebarCollapsed,
            onToggleCollapse: _toggleSidebarCollapse,
            onCloseDrawer: isDesktop ? null : () => Navigator.of(context).pop(),
            onOpenMobileDownloads: () => MobileDownloadsDialog.show(
              context,
              isSwahili: widget.state.isSwahili,
            ),
          ),

          // PANEL 3: CENTER PANEL (Flexible Master Workspace)
          centerPanel: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                colors: Theme.of(context).brightness == Brightness.dark
                    ? [AppColors.darkCanvas, AppColors.darkSurface]
                    : [AppColors.workspaceGradientStart, AppColors.workspaceGradientEnd],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: ResponsiveContentContainer(
                key: ValueKey('${widget.state.activeModule.name}-${widget.state.subScreenIndex}'),
                child: _buildActiveModuleScreen(),
              ),
            ),
          ),

          // PANEL 5: BOTTOM PANEL (Live Hardware Telemetry & Persistent Status Bar)
          bottomPanel: ListenableBuilder(
            listenable: OfflineSyncQueue(),
            builder: (context, _) {
              return MagiqueBottomPanel(
                telemetry: PanelHardwareTelemetry(
                  isScannerConnected: HardwareScannerService.instance.isEnabled,
                  scannerName: 'HID Laser Scanner',
                  isPrinterConnected: true,
                  printerName: 'Thermal Printer',
                  isOnline: ApiService.hasActiveSession,
                  pendingOfflineSyncCount: OfflineSyncQueue().pendingCount,
                  isSseConnected: widget.state.isNotificationStreamConnected,
                ),
                selectedCount: _panelController.selectedItemCount,
                bulkActions: _panelController.activeBulkActions,
                onClearSelection: _panelController.clearBulkSelection,
                isSwahili: widget.state.isSwahili,
                hideOnMobileWhenNormal: true,
              );
            },
          ),

              // MOBILE BOTTOM NAVIGATION BAR
              mobileBottomNavBar: _buildMobileBottomBar(),
            );
          },
        ),
      ),
    );
  }

  Widget _buildMobileBottomBar() {
    final s = AppStrings.of(widget.state.currentLanguage);
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.borderLight, width: 1.2)),
        boxShadow: [
          BoxShadow(
            color: Color(0x0A000000),
            blurRadius: 10,
            offset: Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          child: Row(
            children: [
              Expanded(
                child: _MobileBarItem(
                  icon: Icons.home_rounded,
                  label: s.menuSystemHub,
                  isSelected: widget.state.activeModule == AppModule.systemHub,
                  onTap: () => widget.state.setActiveModule(AppModule.systemHub),
                ),
              ),
              Expanded(
                child: _MobileBarItem(
                  icon: Icons.inventory_2_outlined,
                  activeIcon: Icons.inventory_2_rounded,
                  label: s.menuAssetManagement,
                  isSelected: widget.state.activeModule == AppModule.assetManagement,
                  onTap: () => widget.state.setActiveModule(AppModule.assetManagement),
                ),
              ),
              Expanded(
                child: _MobileBarItem(
                  icon: Icons.receipt_long_outlined,
                  activeIcon: Icons.receipt_long_rounded,
                  label: s.menuInvoices,
                  isSelected: widget.state.activeModule == AppModule.invoiceManagement,
                  onTap: () => widget.state.setActiveModule(AppModule.invoiceManagement),
                ),
              ),
              Expanded(
                child: _MobileBarItem(
                  icon: Icons.local_bar_outlined,
                  activeIcon: Icons.local_bar_rounded,
                  label: s.menuBarStock,
                  isSelected: widget.state.activeModule == AppModule.barInventory,
                  onTap: () => widget.state.setActiveModule(AppModule.barInventory),
                ),
              ),
              Expanded(
                child: _MobileBarItem(
                  icon: Icons.menu_rounded,
                  label: widget.state.isSwahili ? 'Zaidi' : 'More',
                  isSelected: false,
                  onTap: () => _scaffoldKey.currentState?.openDrawer(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActiveModuleScreen() {
    switch (widget.state.activeModule) {
      case AppModule.systemHub:
        return SystemHubScreen(key: const ValueKey('Hub'), state: widget.state);
      case AppModule.executiveDashboard:
        return ExecutiveDashboardScreen(key: const ValueKey('Exec'), state: widget.state);
      case AppModule.assetManagement:
        return AssetManagementScreen(key: const ValueKey('Assets'), state: widget.state);
      case AppModule.barInventory:
        return Theme(data: AppTheme.lightTheme, child: ColoredBox(color: const Color(0xfff1f5f9),
            child: BarInventoryScreen(key: const ValueKey('Bar'), state: widget.state)));
      case AppModule.invoiceManagement:
        return InvoiceManagementScreen(key: const ValueKey('Invoices'), appState: widget.state);
      case AppModule.financeAccounting:
        return FinanceAccountingScreen(key: const ValueKey('Finance'), state: widget.state);
      case AppModule.auditLogs:
        return AuditLogsScreen(key: const ValueKey('Audit'), state: widget.state);
      case AppModule.usersAccess:
        return UsersAccessScreen(key: const ValueKey('Users'), state: widget.state);
      case AppModule.settings:
        return SettingsScreen(key: const ValueKey('Settings'), state: widget.state);
    }
  }
}

class _MobileBarItem extends StatelessWidget {
  final IconData icon;
  final IconData? activeIcon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _MobileBarItem({
    required this.icon,
    this.activeIcon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = isSelected ? AppColors.primaryBlue : AppColors.textMuted;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isSelected ? (activeIcon ?? icon) : icon,
              size: 22,
              color: color,
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
